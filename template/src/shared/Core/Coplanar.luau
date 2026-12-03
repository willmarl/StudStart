--[[
	Finds z-fighting: two parts with a face in the same plane, facing the same
	way, overlapping. The renderer can't tell which face is in front, so the
	overlap flickers as the camera moves. The fix is always geometric: inset one
	part, push it out a little (at least Coplanar.MinOffset), or make one end short
	of the other's face (vault "Juice and Feel": No z-fighting).

	Pure (from HarvestHex via SpiritDrift and DinoDig). A feature that builds things in the
	world runs it over its builder in a Lune check (freerewards' checks: the chest station)
	and, in Studio, over what its server built (Coplanar.scan(folder) in its smoke). The
	hard rule: flat surfaces are never coplanar (docs/SPEC.md).
	Works on any rotation: faces are compared as rectangles in their shared plane
	(2D separating axes).

	  Coplanar.find(boxes, opts?) -> { { a, b, area } }
	    boxes: { { cframe = CFrame, size = Vector3, name = string?, color = Color3?,
	               material = EnumItem?, transparency = number? } }
	    opts.floorY: a face looking down that lies on or under this height is never
	    seen (it rests on the ground), so it is left out
	  Coplanar.fromParts(parts) -> boxes (block Parts and SpawnLocations that draw: not fully
	    transparent; wedges, MeshParts, unions and balls are skipped, their faces
	    aren't their boxes)
	  Coplanar.scan(root, opts?) -> the conflicts under an Instance, as text lines

	Same-coloured, same-material faces in one plane only flicker when the
	material has a texture (Plastic wears the Studs MaterialVariant here), so those
	count too; two identical SmoothPlastic / Neon faces don't (no visible
	difference).
]]

local Coplanar = {}

Coplanar.Tolerance = 0.02 -- studs: faces closer than this to one plane count as coplanar
Coplanar.MinArea = 0.01 -- square studs of overlap worth reporting
Coplanar.MinOffset = 0.05 -- studs: what a fix should leave between two parallel faces

export type Box = {
	cframe: CFrame,
	size: Vector3,
	name: string?,
	color: Color3?,
	material: any?,
	transparency: number?,
}
export type Conflict = { a: Box, b: Box, area: number }

type Face = { box: Box, n: Vector3, d: number, c: Vector3, u: Vector3, v: Vector3, hu: number, hv: number }

local function faces(box: Box): { Face }
	local cf, s = box.cframe, box.size / 2
	local out = {}
	-- each axis pair: the normal along one axis, the rectangle spanned by the other two
	local list = {
		{ cf.RightVector, s.X, cf.UpVector, s.Y, cf.LookVector, s.Z },
		{ cf.UpVector, s.Y, cf.RightVector, s.X, cf.LookVector, s.Z },
		{ cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y },
	}
	for _, a in list do
		for _, sign in { 1, -1 } do
			local n = a[1] * sign
			local c = cf.Position + n * a[2]
			table.insert(out, { box = box, n = n, d = n:Dot(c), c = c, u = a[3], v = a[5], hu = a[4], hv = a[6] })
		end
	end
	return out
end

-- Overlap of two rectangles in one plane: the SAT on their four edge axes, then the
-- overlap area (exact when their edges are parallel, the case that matters here; a
-- conservative estimate otherwise). Also returns points to probe for "buried": the overlap's
-- middle and its four corners (a hair inside), on f's own axes.
local function overlap(f: Face, g: Face): (number, { Vector3 })
	local rel = g.c - f.c
	local function project(axis: Vector3): (number, number)
		-- half-extents of each rectangle on `axis`, and the centres' distance on it
		local rf = math.abs(f.u:Dot(axis)) * f.hu + math.abs(f.v:Dot(axis)) * f.hv
		local rg = math.abs(g.u:Dot(axis)) * g.hu + math.abs(g.v:Dot(axis)) * g.hv
		local dist = math.abs(rel:Dot(axis))
		return rf + rg - dist, math.min(2 * rf, 2 * rg)
	end
	local widths = {}
	for _, axis in { f.u, f.v, g.u, g.v } do
		local depth, most = project(axis)
		if depth <= 1e-4 then
			return 0, { f.c }
		end
		table.insert(widths, math.min(depth, most))
	end
	-- the overlap's middle and half-extents (on f's own axes)
	local mid = f.c
	local half = {}
	for _, ax in { { f.u, f.hu }, { f.v, f.hv } } do
		local axis, h = ax[1], ax[2]
		local gc = rel:Dot(axis)
		local gh = math.abs(g.u:Dot(axis)) * g.hu + math.abs(g.v:Dot(axis)) * g.hv
		local lo, hi = math.max(-h, gc - gh), math.min(h, gc + gh)
		mid += axis * ((lo + hi) / 2)
		table.insert(half, math.max(0, (hi - lo) / 2 - 0.05))
	end
	local probes = { mid }
	for _, su in { -1, 1 } do
		for _, sv in { -1, 1 } do
			table.insert(probes, mid + f.u * (su * half[1]) + f.v * (sv * half[2]))
		end
	end
	return widths[1] * widths[2], probes
end

-- Is `point` inside `box` (shrunk by a hair, so touching doesn't count)?
local function inside(box: Box, point: Vector3): boolean
	local p = box.cframe:PointToObjectSpace(point)
	local h = box.size / 2 - Vector3.new(0.001, 0.001, 0.001)
	return math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z
end

local TEXTURED = { Plastic = true, Wood = true, WoodPlanks = true, Concrete = true, Brick = true, Slate = true, Granite = true, Grass = true, Sand = true, Metal = true, DiamondPlate = true, CorrodedMetal = true, Cobblestone = true, Fabric = true, Pebble = true, Marble = true, Ice = true, Rock = true, Basalt = true, Ground = true, Mud = true, Asphalt = true, Pavement = true, Limestone = true, Salt = true, Sandstone = true, Snow = true, Glacier = true, CrackedLava = true, LeafyGrass = true, Cardboard = true, Carpet = true, ClayRoofTiles = true, RoofShingles = true, Leather = true, Plaster = true, Rubber = true }

local function looksSame(a: Box, b: Box): boolean
	if a.color == nil or b.color == nil or a.material == nil or b.material == nil then
		return false
	end
	if a.material ~= b.material or (a.color :: Color3) ~= (b.color :: Color3) then
		return false
	end
	return not TEXTURED[(a.material :: any).Name]
end

-- Every pair of boxes with coplanar, same-facing, overlapping faces.
function Coplanar.find(boxes: { Box }, opts: { tolerance: number?, minArea: number?, floorY: number? }?): { Conflict }
	local tol = (opts and opts.tolerance) or Coplanar.Tolerance
	local minArea = (opts and opts.minArea) or Coplanar.MinArea
	local floorY = opts and opts.floorY
	-- bucket faces by (rounded normal, rounded plane offset); neighbours in d are checked too
	local buckets: { [string]: { Face } } = {}
	local function nkey(n: Vector3): string
		return string.format("%d,%d,%d", math.round(n.X * 1000), math.round(n.Y * 1000), math.round(n.Z * 1000))
	end
	local cell = math.max(tol * 4, 0.1)
	local all = {}
	for _, box in boxes do
		if (box.transparency or 0) >= 0.99 then
			continue
		end
		for _, f in faces(box) do
			-- (a face looking down at or under the floor rests on the ground: never seen)
			if floorY and f.n.Y < -0.999 and f.c.Y <= floorY + tol then
				continue
			end
			local k = nkey(f.n) .. "|" .. math.floor(f.d / cell)
			buckets[k] = buckets[k] or {}
			table.insert(buckets[k], f)
			table.insert(all, f)
		end
	end
	local seen: { [string]: Conflict } = {}
	local ids: { [Box]: number } = {}
	for i, box in boxes do
		ids[box] = i
	end
	-- (a spatial grid of the boxes, so a probe only tests the boxes around it: the map has thousands)
	local GRID = 64
	local grid: { [string]: { Box } } = {}
	for _, box in boxes do
		local cf, h = box.cframe, box.size / 2
		local ex = math.abs(cf.RightVector.X) * h.X + math.abs(cf.UpVector.X) * h.Y + math.abs(cf.LookVector.X) * h.Z
		local ey = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
		local ez = math.abs(cf.RightVector.Z) * h.X + math.abs(cf.UpVector.Z) * h.Y + math.abs(cf.LookVector.Z) * h.Z
		local p = cf.Position
		for gx = math.floor((p.X - ex) / GRID), math.floor((p.X + ex) / GRID) do
			for gy = math.floor((p.Y - ey) / GRID), math.floor((p.Y + ey) / GRID) do
				for gz = math.floor((p.Z - ez) / GRID), math.floor((p.Z + ez) / GRID) do
					local k = gx .. "," .. gy .. "," .. gz
					local list = grid[k]
					if not list then
						list = {}
						grid[k] = list
					end
					table.insert(list, box)
				end
			end
		end
	end
	local function near(pt: Vector3): { Box }
		return grid[math.floor(pt.X / GRID) .. "," .. math.floor(pt.Y / GRID) .. "," .. math.floor(pt.Z / GRID)] or {}
	end
	local out = {}
	for _, f in all do
		local base = nkey(f.n) .. "|"
		local slot = math.floor(f.d / cell)
		for ds = -1, 1 do
			for _, g in buckets[base .. (slot + ds)] or {} do
				local ia, ib = ids[f.box], ids[g.box]
				-- (in one plane: each face's centre on the other's plane, measured locally; comparing
				-- plane offsets d fails for near-parallel planes far from the origin)
				if ia >= ib or f.n:Dot(g.n) < 0.999 or math.abs(f.n:Dot(g.c - f.c)) > tol or math.abs(g.n:Dot(f.c - g.c)) > tol then
					continue
				end
				if looksSame(f.box, g.box) then
					continue
				end
				local area, probes = overlap(f, g)
				-- (near-parallel faces, e.g. two pitched road slabs: they only fight where they are
				-- within tol of each other INSIDE the overlap; clear of it on one side there, no fight)
				if area >= minArea and f.n:Dot(g.n) < 0.999999 then
					local lo, hi = math.huge, -math.huge
					for _, at in probes do
						local dd = g.n:Dot(at - g.c)
						lo, hi = math.min(lo, dd), math.max(hi, dd)
					end
					if lo > tol or hi < -tol then
						continue
					end
				end
				-- buried: just outside the shared face is inside other parts (at the overlap's
				-- middle and all four corners), so nobody sees it. A part covering only the middle
				-- (a spawn pad on a wider ring) leaves the border showing, so that still counts.
				local hidden = false
				if area >= minArea then
					hidden = true
					for _, at in probes do
						local probe = at + f.n * 0.05
						local covered = false
						for _, other in near(probe) do
							if other ~= f.box and other ~= g.box and (other.transparency or 0) < 0.99 and inside(other, probe) then
								covered = true
								break
							end
						end
						if not covered then
							hidden = false
							break
						end
					end
				end
				if area >= minArea and not hidden then
					local key = ia .. ":" .. ib
					local hit = seen[key]
					if hit then
						hit.area = math.max(hit.area, area)
					else
						hit = { a = f.box, b = g.box, area = area }
						seen[key] = hit
						table.insert(out, hit)
					end
				end
			end
		end
	end
	return out
end

-- Boxes for the BaseParts in a list (only what draws as its box).
function Coplanar.fromParts(parts: { Instance }): { Box }
	local out = {}
	for _, p in parts do
		-- only plain block Parts (and SpawnLocations, which are Parts) draw as their box
		-- (wedges, meshes, unions, balls don't)
		if (p.ClassName ~= "Part" and p.ClassName ~= "SpawnLocation") or (p :: Part).Shape ~= Enum.PartType.Block then
			continue
		end
		local part = p :: BasePart
		if part.Transparency >= 0.99 then
			continue
		end
		if part:FindFirstChildWhichIsA("SpecialMesh") then
			continue
		end
		table.insert(out, {
			cframe = part.CFrame,
			size = part.Size,
			name = part:GetFullName(),
			color = part.Color,
			material = part.Material,
			transparency = part.Transparency,
		})
	end
	return out
end

-- The conflicts under `root`, one line each (worst first).
function Coplanar.scan(root: Instance, opts: any?): { string }
	local hits = Coplanar.find(Coplanar.fromParts(root:GetDescendants()), opts)
	table.sort(hits, function(x, y)
		return x.area > y.area
	end)
	local lines = {}
	for _, h in hits do
		table.insert(lines, string.format("%.2f st2  %s  <>  %s", h.area, h.a.name or "?", h.b.name or "?"))
	end
	return lines
end

return Coplanar
