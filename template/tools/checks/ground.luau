--!nocheck
--[[
	Shared/Core/Ground's unit tests (the ground-contact scan, vault "Testing": Before every owner
	playtest): sinking, floating and touching against the floor and against supports, the nearest
	surface wins, turned parts and balls, what doesn't draw, GroundSkip, the tolerance, and the
	Instance side (fromModels / scan) on real Lune parts. A feature runs it over what it builds
	(freerewards: the station).
]]
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local okG, Ground = pcall(function()
		return Loader.require(shared.Core.Ground)
	end)
	local G = "ground: "
	check(G .. "Shared/Core/Ground is in the game (older games: copy it from StudStart's template/src/shared/Core)", okG and Ground ~= nil)
	if not (okG and Ground) then
		return
	end

	-- a box whose bottom is at y (size s, centred over x, z)
	local function box(x: number, bottom: number, z: number, s: any?): any
		local size = s or Vector3.new(2, 2, 2)
		return { cframe = CFrame.new(x, bottom + size.Y / 2, z), size = size }
	end
	local function item(name: string, boxes: { any }, skip: boolean?): any
		return { name = name, boxes = boxes, skip = skip }
	end
	local function kinds(hits: { any }): string
		local t = {}
		for _, h in hits do
			table.insert(t, `{h.item.name}={h.kind}:{string.format("%.2f", h.gap)}@{h.floor}`)
		end
		return table.concat(t, ", ")
	end

	-- the floor
	local hits = Ground.find({
		item("on", { box(0, 0, 0) }),
		item("hair", { box(5, 0.05, 0) }),
		item("hairUnder", { box(10, -0.08, 0) }),
		item("sunk", { box(15, -0.5, 0) }),
		item("float", { box(20, 1, 0) }),
	}, { floorY = 0 })
	check(G .. "on the floor (and within 0.1 either way) passes; 0.5 under sinks; 1 over floats", #hits == 2 and hits[1].item.name == "sunk" and hits[1].kind == "sinking" and math.abs(hits[1].gap + 0.5) < 1e-6 and hits[2].item.name == "float" and hits[2].kind == "floating" and math.abs(hits[2].gap - 1) < 1e-6, kinds(hits))
	check(G .. "the tolerance is an option", #Ground.find({ item("float", { box(0, 1, 0) }) }, { floorY = 0, tolerance = 1.5 }) == 0)
	check(G .. "a raised floor (floorY 10)", #Ground.find({ item("a", { box(0, 10, 0) }) }, { floorY = 10 }) == 0 and Ground.find({ item("a", { box(0, 0, 0) }) }, { floorY = 10 })[1].kind == "sinking")

	-- the lowest point of a model of several parts (a body up high on legs that touch)
	local legs = item("table", { box(0, 0, 0, Vector3.new(0.5, 3, 0.5)), box(0, 3, 0, Vector3.new(4, 0.5, 4)) })
	check(G .. "a model counts its lowest part (legs on the floor)", #Ground.find({ legs }, { floorY = 0 }) == 0)

	-- supports: the nearest surface under the feet wins
	local plot = { cframe = CFrame.new(0, 0.5, 0), size = Vector3.new(20, 1, 20), name = "Plot" }
	local tbl = { cframe = CFrame.new(30, 1.5, 0), size = Vector3.new(4, 3, 4), name = "Table" }
	hits = Ground.find({
		item("onPlot", { box(2, 1, 2) }),
		item("inPlot", { box(-2, 0.6, -2) }),
		item("overTable", { box(30, 4, 0, Vector3.new(1, 1, 1)) }),
		item("onTable", { box(30.5, 3, 0.5, Vector3.new(1, 1, 1)) }),
		item("besideTable", { box(40, 0, 0) }),
	}, { floorY = 0, supports = { plot, tbl } })
	check(G .. "on a support passes; 0.4 into the plot sinks into Plot; 1 over the table floats over Table (not 4 over the floor)", #hits == 2 and hits[1].item.name == "inPlot" and hits[1].floor == "Plot" and hits[1].kind == "sinking" and hits[2].item.name == "overTable" and hits[2].floor == "Table" and math.abs(hits[2].gap - 1) < 1e-6, kinds(hits))
	check(G .. "a support not under the feet doesn't count (beside the table: the floor)", #Ground.find({ item("b", { box(40, 0, 0) }) }, { supports = { tbl } }) == 1 and Ground.find({ item("b", { box(40, 0, 0) }) }, { supports = { tbl } })[1].kind == "unsupported")
	check(G .. "no floor and no support: unsupported", #Ground.find({ item("x", { box(0, 0, 0) }) }) == 1)
	-- the feet: a wide body high up overhangs a support it doesn't stand on
	local overhang = item("lamp", { box(50, 0, 0, Vector3.new(0.5, 5, 0.5)), box(52, 5, 0, Vector3.new(6, 0.5, 2)) })
	local shelf = { cframe = CFrame.new(54, 2, 0), size = Vector3.new(2, 4, 2), name = "Shelf" }
	check(G .. "only the feet's footprint picks supports (an arm over a shelf doesn't)", #Ground.find({ overhang }, { floorY = 0, supports = { shelf } }) == 0)
	-- (the post floats 1 over the floor; its arm hangs over a shelf whose top is the post's bottom:
	-- still floating, the shelf isn't under its feet)
	local raised = item("lamp", { box(50, 1, 0, Vector3.new(0.5, 5, 0.5)), box(52, 6, 0, Vector3.new(6, 0.5, 2)) })
	local ledge = { cframe = CFrame.new(54, 0.5, 0), size = Vector3.new(2, 1, 2), name = "Ledge" }
	local r = Ground.find({ raised }, { floorY = 0, supports = { ledge } })
	check(G .. "a post floating 1 over the floor floats, though its arm is over a ledge at its height", #r == 1 and r[1].kind == "floating" and r[1].floor == "the floor", kinds(r))

	-- turned parts and balls
	local turned = { cframe = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), size = Vector3.new(2, 2, 2) }
	local half = math.sqrt(2)
	turned.cframe = CFrame.new(0, half, 0) * CFrame.Angles(0, 0, math.rad(45))
	check(G .. "a part turned 45 degrees stands on its edge", #Ground.find({ item("diamond", { turned }) }, { floorY = 0 }) == 0)
	turned.cframe = CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(45))
	check(G .. "the same part with its centre 1 up sinks its edge (0.41)", (Ground.find({ item("diamond", { turned }) }, { floorY = 0 })[1] or {}).kind == "sinking")
	local ball = { cframe = CFrame.new(0, 1, 0), size = Vector3.new(2, 4, 2), ball = true }
	check(G .. "a ball part is a sphere of its smallest side (radius 1 at y 1 touches)", #Ground.find({ item("ball", { ball }) }, { floorY = 0 }) == 0)

	-- what doesn't draw, and floating on purpose
	local hitbox = { cframe = CFrame.new(0, -2, 0), size = Vector3.new(4, 4, 4), transparency = 1 }
	check(G .. "an invisible part (a hitbox) is never the lowest point", #Ground.find({ item("withHitbox", { hitbox, box(0, 0, 0) }) }, { floorY = 0 }) == 0)
	check(G .. "an invisible support holds nothing", (Ground.find({ item("x", { box(0, 5, 0) }) }, { supports = { { cframe = CFrame.new(0, 4.5, 0), size = Vector3.new(4, 1, 4), transparency = 1 } } })[1] or {}).kind == "unsupported")
	check(G .. "a model with skip (GroundSkip) is left out", #Ground.find({ item("coin", { box(0, 3, 0) }, true) }, { floorY = 0 }) == 0)
	check(G .. "a model with nothing that draws is left out", #Ground.find({ item("empty", { hitbox }) }, { floorY = 0 }) == 0)

	-- the Instance side, on real parts
	local folder = Instance.new("Folder")
	folder.Name = "Placed"
	local function part(name: string, parent: any, size: any, pos: any): any
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = CFrame.new(pos)
		p.Parent = parent
		return p
	end
	local crate = Instance.new("Model")
	crate.Name = "Crate"
	part("Body", crate, Vector3.new(3, 3, 3), Vector3.new(0, 1.5, 0))
	part("Lid", crate, Vector3.new(3.2, 0.4, 3.2), Vector3.new(0, 3.2, 0))
	crate.Parent = folder
	local sunk = Instance.new("Model")
	sunk.Name = "Sunk"
	part("Body", sunk, Vector3.new(2, 2, 2), Vector3.new(10, 0.7, 0))
	sunk.Parent = folder
	local coin = Instance.new("Model")
	coin.Name = "Coin"
	part("Disc", coin, Vector3.new(1, 0.2, 1), Vector3.new(20, 3, 0))
	coin:SetAttribute("GroundSkip", true)
	coin.Parent = folder
	part("Rock", folder, Vector3.new(2, 2, 2), Vector3.new(30, 1.6, 0))
	local label = Instance.new("Folder")
	label.Name = "NotAModel"
	label.Parent = folder
	local lines = Ground.scan(folder, { floorY = 0 })
	check(G .. "scan(folder): each child is a model; the worst first; GroundSkip and non-models left out", #lines == 2 and string.find(lines[1], "Rock floating 0.60 over the floor", 1, true) ~= nil and string.find(lines[2], "Sunk sinking 0.30 into the floor", 1, true) ~= nil, table.concat(lines, "; "))
	local plinth = part("Plinth", nil, Vector3.new(6, 1.1, 6), Vector3.new(30, 0, 0))
	lines = Ground.scan({ folder.Rock }, { floorY = 0, supports = { plinth } })
	check(G .. "scan(list, { supports = { parts } }): the rock floats 0.05 over its plinth: within the tolerance", #lines == 0, table.concat(lines, "; "))
	folder:Destroy()
end
