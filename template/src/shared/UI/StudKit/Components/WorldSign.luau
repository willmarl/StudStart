-- StudKit/Components/WorldSign
-- A landmark sign: a big flat panel in one colour with a studded face, a glowing bevelled frame
-- (Neon bars that bloom), a dark plate behind, an icon on the left and chunky white text with a
-- navy stroke and a drop (docs/STYLE.md 10.2). For areas you walk to (a shop, a training
-- ground, a mine, an events stage): it reads from across the map. Items on the floor in front
-- of it get floating text (Components/WorldText), not more signs.
--
-- A plain builder (no React): the server builds it, it replicates. Parts are made with
-- Instance.new; posts or a wall to hang it on are the game's.
--
--   local board = WorldSign.new({
--       parent = folder, name = "ShopSign",
--       cframe = CFrame.lookAt(centre, centre + Vector3.new(0, 0, 1)), -- the face looks along +Z
--       size = Vector2.new(30, 8), title = "Scythe Shop", icon = "trophy", variant = "gold",
--   })
--   WorldSign.set(board, { title = "Scythe Shop", sub = "Sale!" })

local World = require(script.Parent.Parent.Core.World)
local Theme = require(script.Parent.Parent.Core.Theme)
local Color = require(script.Parent.Parent.Core.Color)
local Icons = require(script.Parent.Parent.Core.Icons)
local Assets = require(script.Parent.Parent.Core.Assets)

local WorldSign = {}

local WHITE = Color3.new(1, 1, 1)

--[[
	The sign's colours from one base (the same derivation as a Toy slab):
	  face      the vertical top -> mid -> bottom gradient
	  glow      the frame's Neon bars: the top stop lifted toward white
	  plate     the dark plate behind (the slab's tinted outline)
	  rim       the face's pale inner rim
]]
function WorldSign.palette(variant: any, theme: any?): any
	local t = World.theme(theme)
	local base = Theme.baseOf(t, variant) or t.hues.gold
	local slab = Color.deriveToy(base)
	return {
		base = base,
		face = { slab.top, slab.mid, slab.bottom },
		glow = Color.mix(slab.top, WHITE, 0.3),
		plate = slab.outline,
		rim = slab.rim,
	}
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function quiet(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function iconId(icon: string?): string?
	if icon == nil or icon == "" then
		return nil
	end
	return (Icons :: any)[icon] or icon
end

--[[
	A line's TextSize, worked out here (not TextScaled: in a SurfaceGui built before it is
	parented, TextScaled can settle at its minimum and stay there; and TextSize stops at 100,
	which is why the panel's PixelsPerStud is picked so a title row is ~110 px). `rowPx` and
	`colPx` are the row's height and the column's width in gui px; a wrapping line may use two
	rows of text.
]]
function WorldSign.fit(text: string, rowPx: number, colPx: number, wrap: boolean): number
	local w1 = math.max(World.textWidth(text, 1), 0.5) -- (studs at 1 stud tall = px at 1 px)
	local best = 0
	for n = 1, (if wrap then 2 else 1) do
		local size = math.min(100, rowPx / n * 0.9, colPx * n / w1 * 0.92)
		best = math.max(best, size)
	end
	return math.max(1, math.floor(best))
end

local function textLine(parent: Instance, name: string, order: number, share: number, text: string, theme: any, wrap: boolean, px: number, colPx: number)
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, share)
	row.Visible = text ~= ""
	row:SetAttribute("RowPx", px)
	row:SetAttribute("ColPx", colPx)
	row:SetAttribute("Wrap", wrap)
	local size = WorldSign.fit(text, px, colPx, wrap)
	local drop = math.max(2, math.floor(size * 0.06 + 0.5))
	for _, which in { "Drop", "Text" } do
		local t = Instance.new("TextLabel")
		t.Name = which
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Position = if which == "Drop" then UDim2.fromOffset(0, drop) else UDim2.new()
		t.Text = text
		t.TextSize = size
		t.TextWrapped = wrap
		t.FontFace = World.font(theme)
		t.TextColor3 = if which == "Drop" then World.navy else WHITE
		t.ZIndex = if which == "Drop" then 4 else 5
		local s = Instance.new("UIStroke")
		s.Color = World.navy
		s.Thickness = math.max(2, size * 0.085) -- (SurfaceGui px: they scale with the sign)
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = t
		t.Parent = row
	end
	row.Parent = parent
	return row
end

--[[
	WorldSign.new(props) -> the board (a Part; its SurfaceGui "Face" is on its Front). props:
	  parent, name (default "Sign": the board; the rest are name.."Plate" / name.."Glow")
	  cframe     the board's centre; its LookVector is the way the face looks (Front = -Z)
	  size       Vector2 studs (width, height); depth (default 0.6)
	  title      the big line; sub (a second, smaller line), note (a third, smallest)
	  icon       an Icons key or image id on the left; icons = "both" mirrors it on the right
	  variant    the colour: a role / hue / rarity / Color3 (default "gold")
	  frame      the glow frame's width in studs (default 7% of the height, 0.35..0.9)
	  glow       Neon frame (default true; false = the frame in plain plastic)
	  light      a SurfaceLight on the face (default false: bloom on the Neon is the glow)
	  studs      the stud texture on the face (default true)
	  ppu        SurfaceGui PixelsPerStud (default: ~150 / height, so a title row is ~110 px:
	             TextSize stops at 100); maxDistance (default 0 = always drawn)
]]
function WorldSign.new(props: any): Part
	local theme = World.theme(props.theme)
	local name = props.name or "Sign"
	local size: Vector2 = props.size or Vector2.new(24, 6)
	local w, h = size.X, size.Y
	local depth = props.depth or 0.6
	local cf: CFrame = props.cframe or CFrame.new()
	local pal = WorldSign.palette(props.variant or "gold", theme)
	local g = props.frame or math.clamp(h * 0.07, 0.35, 0.9)
	local inset = g * 0.45 -- the frame's bars cover this much of the face's edge
	local out = g - inset -- and stand this far past it
	local parent = props.parent

	-- the board (the face): its own colour shows only past the gui's MaxDistance
	local board = part(parent, name, Vector3.new(w, h, depth), cf, pal.face[2], Enum.Material.SmoothPlastic)
	board:SetAttribute("WorldSign", true)
	-- the dark plate behind, bigger than the frame (no two faces in one plane: it sits 0.15
	-- further out than the bars and 0.05 into the board's back)
	local plateOut = out + 0.15
	local plate = part(parent, name .. "Plate", Vector3.new(w + 2 * plateOut, h + 2 * plateOut, 0.3), cf * CFrame.new(0, 0, depth / 2 + 0.1), pal.plate, Enum.Material.Plastic)
	plate.CanCollide = board.CanCollide
	-- the glow frame: four bars over the face's edges, sunk 0.1 into the board, 0.2 proud of it
	local material = if props.glow == false then Enum.Material.SmoothPlastic else Enum.Material.Neon
	local zf = -depth / 2 - 0.05
	local long = w + 2 * out
	local tall = h - 2 * inset
	for _, bar in {
		{ "GlowTop", Vector3.new(long, g, 0.3), CFrame.new(0, h / 2 + out - g / 2, zf) },
		{ "GlowBottom", Vector3.new(long, g, 0.3), CFrame.new(0, -(h / 2 + out - g / 2), zf) },
		-- (the side bars 0.06 shallower: their fronts never share the long bars' plane)
		{ "GlowLeft", Vector3.new(g, tall, 0.24), CFrame.new(-(w / 2 + out - g / 2), 0, zf + 0.03) },
		{ "GlowRight", Vector3.new(g, tall, 0.24), CFrame.new(w / 2 + out - g / 2, 0, zf + 0.03) },
	} do
		local p = part(parent, name .. bar[1], bar[2], cf * bar[3], pal.glow, material)
		quiet(p)
	end
	if props.light then
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Front
		light.Color = pal.glow
		light.Range = math.clamp(h * 1.6, 8, 18)
		light.Brightness = 0.8
		light.Angle = 120
		light.Shadows = false
		light.Parent = board
	end

	-- the face: gradient, studs, inner rim, then the icon and the text
	local ppu = props.ppu or math.clamp(150 / h, 6, 60)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = ppu
	gui.LightInfluence = 0
	gui.MaxDistance = props.maxDistance or 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	local W, H = w * ppu, h * ppu
	local face = Instance.new("Frame")
	face.Name = "Panel"
	face.Size = UDim2.fromScale(1, 1)
	face.BackgroundColor3 = WHITE
	face.BorderSizePixel = 0
	local fill = Instance.new("UIGradient")
	fill.Name = "Fill"
	fill.Rotation = 90
	fill.Color = Color.sequenceOf(pal.face)
	fill.Parent = face
	face.Parent = gui
	if props.studs ~= false then
		local studs = Instance.new("ImageLabel")
		studs.Name = "Studs"
		studs.Size = UDim2.fromScale(1, 1)
		studs.BackgroundTransparency = 1
		studs.Image = Assets.studToy
		studs.ScaleType = Enum.ScaleType.Tile
		studs.TileSize = UDim2.fromOffset(ppu, ppu) -- (one stud a stud, like the bricks round it)
		studs.ImageTransparency = 0.82
		studs.ZIndex = 2
		studs.Parent = gui
	end
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	-- (a Border stroke draws outside its frame: inset it by its own width, so it lies just inside
	-- the glow bars instead of under them)
	local rimPx = math.max(2, g * 0.35 * ppu)
	rim.Size = UDim2.new(1, -2 * (inset * ppu + rimPx), 1, -2 * (inset * ppu + rimPx))
	rim.BackgroundTransparency = 1
	rim.ZIndex = 3
	local rimStroke = Instance.new("UIStroke")
	rimStroke.Color = pal.rim
	rimStroke.Thickness = rimPx
	rimStroke.Transparency = 0.25
	rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rimStroke.Parent = rim
	rim.Parent = gui

	local pad = inset * ppu + rimPx + H * 0.06
	local innerH = H - 2 * pad
	local id = iconId(props.icon)
	local both = props.icons == "both"
	local iconSize = math.min(innerH * 0.92, W * 0.18) -- (a narrow sign keeps room for its words)
	local textLeft = pad + (if id then iconSize + H * 0.06 else 0)
	local textRight = pad + (if id and both then iconSize + H * 0.06 else 0)
	for _, side in (if id then (if both then { "IconLeft", "IconRight" } else { "IconLeft" }) else {}) do
		local icon = Instance.new("ImageLabel")
		icon.Name = side
		icon.BackgroundTransparency = 1
		icon.Image = id :: string
		icon.ScaleType = Enum.ScaleType.Fit
		icon.AnchorPoint = Vector2.new(if side == "IconLeft" then 0 else 1, 0.5)
		icon.Position = if side == "IconLeft" then UDim2.new(0, pad, 0.5, 0) else UDim2.new(1, -pad, 0.5, 0)
		icon.Size = UDim2.fromOffset(iconSize, iconSize)
		icon.Rotation = if side == "IconLeft" then -8 else 8
		icon.ZIndex = 5
		icon.Parent = gui
	end
	local column = Instance.new("Frame")
	column.Name = "Text"
	column.BackgroundTransparency = 1
	column.Position = UDim2.fromOffset(textLeft, pad)
	column.Size = UDim2.fromOffset(W - textLeft - textRight, innerH)
	column.ZIndex = 4
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = column
	-- shares of the column: one line fills 70%; a sub / note take room under it
	local sub, note = props.sub or "", props.note or ""
	local titleShare = if note ~= "" then 0.48 elseif sub ~= "" then 0.56 else 0.72
	local colPx = W - textLeft - textRight
	local subShare = if note ~= "" then 0.28 else 0.36
	textLine(column, "Title", 1, titleShare, props.title or "", theme, false, innerH * titleShare, colPx)
	textLine(column, "Sub", 2, subShare, sub, theme, true, innerH * subShare, colPx)
	textLine(column, "Note", 3, 0.2, note, theme, true, innerH * 0.2, colPx)
	column.Parent = gui
	gui.Parent = board
	return board
end

-- WorldSign.set(board, { title?, sub?, note? }): change the text in place ("" hides a line).
function WorldSign.set(board: Instance, patch: any)
	local gui = board:FindFirstChild("Face")
	local column = gui and gui:FindFirstChild("Text")
	if not column then
		return
	end
	for key, name in { title = "Title", sub = "Sub", note = "Note" } do
		local value = patch[key]
		local row = column:FindFirstChild(name)
		if value ~= nil and row then
			local size = WorldSign.fit(value, row:GetAttribute("RowPx") or 40, row:GetAttribute("ColPx") or 400, row:GetAttribute("Wrap") == true)
			for _, which in { "Text", "Drop" } do
				local t = row:FindFirstChild(which) :: TextLabel?
				if t then
					t.Text = value
					t.TextSize = size
					local stroke = t:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Thickness = math.max(2, size * 0.085)
					end
				end
			end
			row.Visible = value ~= ""
		end
	end
end

return WorldSign
