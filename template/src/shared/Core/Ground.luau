--[[
	Finds models that don't touch what holds them: a model whose lowest point is under its floor
	(SINKING: a crate half in the plot, a pet's feet in the grass) or over it (FLOATING: a lamp a
	stud over the table, a piece hovering over its rug). The owner sees both at once in play, and
	no other check catches them (vault "Testing": Before every owner playtest, the ground-contact
	scan).

	Pure (no services; Lune checks and Studio smoke scripts both run it), like Shared/Core/Coplanar,
	its neighbour: a feature that places things in the world runs it over its builder in a Lune
	check and, in Studio, over what its server built (Ground.scan(folder, { floorY }) in its
	smoke); freerewards does.

	  Ground.find(items, opts?) -> { Hit }   Hit = { item, kind, gap, floor }
	    items: { { name = string, boxes = { Box }, skip = boolean? } }  one per placed model
	      Box = { cframe = CFrame, size = Vector3, ball = boolean?, transparency = number? }
	    opts.floorY      a flat floor everywhere (the baseplate's top: World.floorY)
	    opts.supports    { Box } what models may stand on (plots, plinths, tables, a road)
	    opts.tolerance   studs either way that still count as touching (Ground.Tolerance, 0.1)
	    kind: "sinking" (gap < 0: the lowest point is under the floor) | "floating" (gap > 0)
	          | "unsupported" (no floor and no support under its feet)
	  Ground.fromModels(list) -> items   Models / BaseParts (each one item); a part that doesn't
	    draw (Transparency >= 0.99: hitboxes, anchors, label holders) never counts as the lowest
	    point; a model with the attribute GroundSkip = true floats on purpose (a hovering coin,
	    a hanging lamp, a flying pet) and is left out
	  Ground.boxesOf(list) -> { Box }    the drawing parts of Instances (for opts.supports)
	  Ground.scan(root | list, opts?) -> { string }   one line per hit, the worst first. root's
	    children are the models (a folder of placed things); opts.supports may be Instances too

	Which floor: each candidate surface under the model's feet (the floor, and the top of every
	support whose footprint overlaps the feet's), the one nearest the lowest point. So a crate 0.4
	into its plot is "sinking 0.40 into Plot", and a lamp 1 stud over a table that stands on the
	floor is "floating 1.00 over Table", not 4 over the floor. A support's top is its box's top
	(a turned or sloped support: its highest corner).
	The feet: the drawing parts whose bottom is within Ground.Feet of the lowest point.
	Fix: move the model (never the floor) so its lowest point is on the floor: World.floorY +
	half its height for a part, or pivot by the bottom of its bounding box.
]]

local Ground = {}

Ground.Tolerance = 0.1 -- studs either way that still count as touching
Ground.Feet = 0.5 -- studs over the lowest point: the parts it stands on
Ground.SKIP = "GroundSkip" -- attribute: this model floats (or sinks) on purpose

export type Box = { cframe: CFrame, size: Vector3, ball: boolean?, transparency: number?, name: string? }
export type Item = { name: string, boxes: { Box }, skip: boolean? }
export type Hit = { item: Item, kind: string, gap: number, floor: string }

-- A box's world extents (turned boxes included): lo, hi as plain numbers.
local function extents(b: Box): (number, number, number, number, number, number)
	local cf = b.cframe
	local p = cf.Position
	if b.ball then
		-- a ball part is a sphere of the smallest side, turned or not
		local r = math.min(b.size.X, b.size.Y, b.size.Z) / 2
		return p.X - r, p.Y - r, p.Z - r, p.X + r, p.Y + r, p.Z + r
	end
	local h = b.size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z
	local ey = math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z
	local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	return p.X - ex, p.Y - ey, p.Z - ez, p.X + ex, p.Y + ey, p.Z + ez
end
Ground.extents = extents

local function draws(b: Box): boolean
	return (b.transparency or 0) < 0.99
end

-- The model's lowest point and its feet's footprint (x0, z0, x1, z1), or nil (nothing draws).
local function feetOf(item: Item): (number?, number, number, number, number)
	local low = math.huge
	local ext = {}
	for _, b in item.boxes do
		if draws(b) then
			local x0, y0, z0, x1, _, z1 = extents(b)
			table.insert(ext, { x0, y0, z0, x1, z1 })
			low = math.min(low, y0)
		end
	end
	if low == math.huge then
		return nil, 0, 0, 0, 0
	end
	local fx0, fz0, fx1, fz1 = math.huge, math.huge, -math.huge, -math.huge
	for _, e in ext do
		if e[2] <= low + Ground.Feet then
			fx0, fz0 = math.min(fx0, e[1]), math.min(fz0, e[3])
			fx1, fz1 = math.max(fx1, e[4]), math.max(fz1, e[5])
		end
	end
	return low, fx0, fz0, fx1, fz1
end

function Ground.find(items: { Item }, opts: { floorY: number?, supports: { Box }?, tolerance: number? }?): { Hit }
	local tol = (opts and opts.tolerance) or Ground.Tolerance
	local floorY = opts and opts.floorY
	local tops = {}
	for _, s in (opts and opts.supports) or {} do
		if draws(s) then
			local x0, _, z0, x1, y1, z1 = extents(s)
			table.insert(tops, { x0 = x0, z0 = z0, x1 = x1, z1 = z1, y = y1, name = s.name or "support" })
		end
	end
	local out = {}
	for _, item in items do
		if item.skip then
			continue
		end
		local low, fx0, fz0, fx1, fz1 = feetOf(item)
		if low == nil then
			continue
		end
		local best, bestName = nil, nil
		local function consider(y: number, name: string)
			if best == nil or math.abs(y - low) < math.abs(best - low) then
				best, bestName = y, name
			end
		end
		if floorY then
			consider(floorY, "the floor")
		end
		for _, t in tops do
			-- (the support is under the feet: their footprints overlap by more than a hair)
			if t.x0 < fx1 - 1e-3 and fx0 < t.x1 - 1e-3 and t.z0 < fz1 - 1e-3 and fz0 < t.z1 - 1e-3 then
				consider(t.y, t.name)
			end
		end
		if best == nil then
			table.insert(out, { item = item, kind = "unsupported", gap = math.huge, floor = "nothing" })
			continue
		end
		local gap = low - best
		if gap < -tol then
			table.insert(out, { item = item, kind = "sinking", gap = gap, floor = bestName :: string })
		elseif gap > tol then
			table.insert(out, { item = item, kind = "floating", gap = gap, floor = bestName :: string })
		end
	end
	return out
end

local function isBall(p: Instance): boolean
	return p.ClassName == "Part" and (p :: Part).Shape == Enum.PartType.Ball
end

-- The drawing boxes of Instances (each a BasePart, or anything holding BaseParts).
function Ground.boxesOf(list: { any }): { Box }
	local out = {}
	local function add(p: Instance)
		if p:IsA("BasePart") then
			local part = p :: BasePart
			table.insert(out, {
				cframe = part.CFrame,
				size = part.Size,
				ball = isBall(part),
				transparency = part.Transparency,
				name = part:GetFullName(),
			})
		end
	end
	for _, x in list do
		if typeof(x) == "table" then
			table.insert(out, x) -- (already a Box)
			continue
		end
		add(x)
		for _, d in x:GetDescendants() do
			add(d)
		end
	end
	return out
end

-- One item per Model / BasePart in the list.
function Ground.fromModels(list: { Instance }): { Item }
	local out = {}
	for _, m in list do
		if not (m:IsA("Model") or m:IsA("BasePart")) then
			continue
		end
		table.insert(out, {
			name = m:GetFullName(),
			boxes = Ground.boxesOf({ m }),
			skip = m:GetAttribute(Ground.SKIP) == true,
		})
	end
	return out
end

-- The hits for root's children (or a list of models), one line each, the worst first.
function Ground.scan(root: any, opts: any?): { string }
	local list = if typeof(root) == "Instance" then root:GetChildren() else root
	local o = table.clone(opts or {})
	if o.supports then
		o.supports = Ground.boxesOf(o.supports)
	end
	local hits = Ground.find(Ground.fromModels(list), o)
	table.sort(hits, function(a, b)
		return math.abs(a.gap) > math.abs(b.gap)
	end)
	local lines = {}
	for _, h in hits do
		if h.kind == "unsupported" then
			table.insert(lines, `{h.item.name} has nothing under it`)
		else
			table.insert(lines, string.format("%s %s %.2f %s %s", h.item.name, h.kind, math.abs(h.gap), if h.kind == "sinking" then "into" else "over", h.floor))
		end
	end
	return lines
end

return Ground
