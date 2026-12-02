-- StudKit/Components/WorldPad
-- A floor pad you step or drive onto to claim something (wins, a reward, a teleport): a slab in
-- one colour with a checker of lighter tiles over its studs, a pale inner rim, and a dark
-- studded rim round it, a little lower (docs/STYLE.md 10.5). Its text floats over it
-- (Components/WorldText), never printed on the floor.
--
-- A plain builder (no React): the server builds it. The pad Part keeps the size and CFrame you
-- give it, so triggers and touch checks built against it are unchanged.
--
--   local pad = WorldPad.new({ parent = folder, name = "ReturnPad1", cframe = cf,
--       size = Vector3.new(24, 0.4, 10), variant = "orange" })

local World = require(script.Parent.Parent.Core.World)
local Theme = require(script.Parent.Parent.Core.Theme)
local Color = require(script.Parent.Parent.Core.Color)

local WorldPad = {}

WorldPad.rimColor = Color3.fromHex("#2B2F3A")

--[[
	WorldPad.new(props) -> the pad (a Part; the rim is name.."Rim"). props:
	  parent, name (default "Pad"), cframe (the pad's centre), size (Vector3 studs)
	  variant     its colour: a role / hue / rarity / Color3 (default "gold")
	  rim         the dark rim's width in studs (default 0.9; 0 = none), rimColor
	  tile        the checker's square in studs (default: a third of the short side)
	  material    the pad's (default Plastic: the game's stud texture shows through the tiles)
	  maxDistance the checker's draw distance (default 220)
]]
function WorldPad.new(props: any): Part
	local t = World.theme(props.theme)
	local size: Vector3 = props.size or Vector3.new(10, 0.4, 10)
	local cf: CFrame = props.cframe or CFrame.new()
	local base = Theme.baseOf(t, props.variant or "gold") or t.hues.gold
	local pad = Instance.new("Part")
	pad.Name = props.name or "Pad"
	pad.Anchored = true
	pad.Size = size
	pad.CFrame = cf
	pad.Color = base
	pad.Material = props.material or Enum.Material.Plastic
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	local rimW = props.rim or 0.9
	if rimW > 0 then
		-- (0.1 lower than the pad, top and bottom: none of its faces shares a plane with the pad's)
		local rim = Instance.new("Part")
		rim.Name = pad.Name .. "Rim"
		rim.Anchored = true
		rim.Size = Vector3.new(size.X + 2 * rimW, size.Y, size.Z + 2 * rimW)
		rim.CFrame = cf * CFrame.new(0, -0.1, 0)
		rim.Color = props.rimColor or WorldPad.rimColor
		rim.Material = Enum.Material.Plastic
		rim.TopSurface = Enum.SurfaceType.Smooth
		rim.BottomSurface = Enum.SurfaceType.Smooth
		rim.CanTouch = false
		rim.Parent = props.parent
	end

	-- the checker: lighter tiles over the pad's own colour (its studs show through)
	-- (a Top face's canvas runs its width along the part's Z and its height along its X: count the
	-- columns along Z and the rows along X, or a long pad gets long thin stripes, not squares)
	local tile = props.tile or math.min(size.X, size.Z) / 3
	local cols = math.max(1, math.floor(size.Z / tile + 0.5))
	local rows = math.max(1, math.floor(size.X / tile + 0.5))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Checker"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence = 1
	gui.MaxDistance = props.maxDistance or 220
	gui.ResetOnSpawn = false
	local light = Color.mix(base, Color3.new(1, 1, 1), 0.55)
	for c = 0, cols - 1 do
		for r = 0, rows - 1 do
			if (c + r) % 2 == 0 then
				local f = Instance.new("Frame")
				f.Name = "Tile"
				f.BorderSizePixel = 0
				f.BackgroundColor3 = light
				f.BackgroundTransparency = 0.6
				f.Position = UDim2.fromScale(c / cols, r / rows)
				f.Size = UDim2.fromScale(1 / cols, 1 / rows)
				f.Parent = gui
			end
		end
	end
	-- a pale inner rim, like a slab's
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.AnchorPoint = Vector2.new(0.5, 0.5)
	edge.Position = UDim2.fromScale(0.5, 0.5)
	edge.Size = UDim2.new(1, -6, 1, -6) -- (a Border stroke draws outside its frame: keep it on the pad)
	edge.BackgroundTransparency = 1
	edge.ZIndex = 2
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color.deriveToy(base).rim
	stroke.Thickness = 3
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = edge
	edge.Parent = gui
	gui.Parent = pad
	pad.Parent = props.parent
	return pad
end

return WorldPad
