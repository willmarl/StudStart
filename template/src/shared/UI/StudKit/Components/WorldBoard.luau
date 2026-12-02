-- StudKit/Components/WorldBoard
-- A ranked list on a wall-mounted post (docs/STYLE.md 11, "Leaderboards"): a dark navy panel,
-- a huge title in the board's own colour, then one fat rounded bar per rank. Ranks 1, 2 and 3
-- are gold, silver and bronze bars, the rest one calm light colour. Each bar reads, left to
-- right: "#N", a round avatar (or a neutral placeholder), the name in heavy white text, and on
-- the right the value in the board's colour with its icon just before it. An optional footer
-- line ("Your rank: #12") sits under the rows; each client writes its own copy.
--
-- More rows than fit (rows = 50, visible = 10): the bars sit in a ScrollingFrame ("Rows") with a
-- slim scroll bar on the right, sized so `visible` bars show at once; the list scrolls only as
-- far as the filled rows (at least `visible`). Players scroll it with the mouse wheel or a drag.
--
-- A plain builder (no React). Sizes are in studs (SizingMode PixelsPerStud), so the text scales
-- with the post. Two ways to mount it:
--   * on the part (the default): the server can build it there, it replicates, and the server
--     refills it in place. Fine for a fixed list; it can't be scrolled.
--   * `into = PlayerGui` (a client): the SurfaceGui lives in the player's GUI with Adornee = the
--     part. Roblox only sends mouse wheel and touch input to SurfaceGuis in PlayerGui, so a
--     scrolling board (visible < rows) must be mounted this way, once per client. The part
--     needs CanQuery on and nothing in front of it.
--
--   local gui = WorldBoard.build(post, {
--       title = "Top Score", color = Color3.fromHex("#FFC21A"),
--       icon = Icons.trophy, valueStyle = "gold", rows = 10, footer = "Your rank: -",
--   })                                    -- (rows = 50, visible = 10: a scrolling top 50)
--   WorldBoard.fill(gui, {
--       { name = "Ann", value = "5.2M", avatar = WorldBoard.headshot(userId) }, -- a real player
--       { name = "Bo", value = "40K" },                                      -- avatar nil: placeholder
--   })
--   WorldBoard.setFooter(gui, "Your rank: #12") -- (on a client: its own line)

local World = require(script.Parent.Parent.Core.World)
local Color = require(script.Parent.Parent.Core.Color)
local Assets = require(script.Parent.Parent.Core.Assets)

local WorldBoard = {}

WorldBoard.Rows = 10
WorldBoard.PixelsPerStud = 50

-- The podium (ranks 1-3) and the calm colour of every other rank (docs/STYLE.md 11.1).
WorldBoard.podium = {
	Color3.fromHex("#FFC21A"), -- 1st: gold
	Color3.fromHex("#D9E0EA"), -- 2nd: silver
	Color3.fromHex("#FF8A3D"), -- 3rd: bronze
}
WorldBoard.rest = Color3.fromHex("#7FDBFF") -- 4th and below: light cyan

-- (in studs: they scale with the post)
local PAD = 0.28 -- inside the post's edge
local TITLE = 2.6 -- the title band
local TITLE_GAP = 0.24
local FOOTER = 1.28 -- the footer band
local FOOTER_GAP = 0.2
local ROW_GAP = 0.12 -- between two bars

local WHITE = Color3.new(1, 1, 1)
local PANEL_TOP = Color3.fromHex("#24326A")
local PANEL_BOTTOM = Color3.fromHex("#141B3C")
local PANEL_EDGE = Color3.fromHex("#0B1028")
local SEAT = Color3.fromHex("#E4EAF5") -- the avatar's round seat
local SILHOUETTE = Color3.fromHex("#93A3C0") -- the placeholder person

export type Band = { y: number, h: number }
export type Column = { x: number, w: number }
export type Look = {
	width: number,
	height: number,
	pad: number,
	inner: number, -- a bar's width
	title: Band,
	rows: { Band }, -- (scrolling: y is on the list's canvas)
	list: Band?, -- scrolling only: the ScrollingFrame's band (on the panel)
	scroll: { bar: number, pad: number, canvas: number, slot: number }?, -- scrolling only
	footer: Band?,
	textSize: number, -- the bars' text
	titleSize: number, -- the largest the title may be (it shrinks to fit its width)
	cols: { rank: Column, avatar: Column, name: Column, value: Column, icon: Column, inset: number },
}

--[[
	WorldBoard.layout(size, opts?) -> Look, pure: the bands of a post `size` studs (X wide, Y
	tall) in SurfaceGui px. opts: rows (default WorldBoard.Rows), visible (bars shown at once;
	fewer than rows = a scrolling list), footer (any truthy value adds the footer band), ppu
	(default WorldBoard.PixelsPerStud). The columns are inside a bar; the value's icon has no
	fixed x (it sits just left of the value text: WorldBoard.fill).
]]
function WorldBoard.layout(size: Vector2, opts: any?): Look
	local o = opts or {}
	local ppu = o.ppu or WorldBoard.PixelsPerStud
	local n = o.rows or WorldBoard.Rows
	local visible = math.min(o.visible or n, n)
	local scrolls = visible < n
	local width, height = size.X * ppu, size.Y * ppu
	local pad = math.floor(PAD * ppu + 0.5)
	local titleH = math.floor(TITLE * ppu + 0.5)
	local top = pad + titleH + math.floor(TITLE_GAP * ppu + 0.5)
	local footerH = math.floor(FOOTER * ppu + 0.5)
	local bottom = height - pad - (if o.footer then footerH + math.floor(FOOTER_GAP * ppu + 0.5) else 0)
	local gap = math.floor(ROW_GAP * ppu + 0.5)
	local slot = (bottom - top + gap) / visible
	local rowH = slot - gap
	-- (scrolling: a slim bar on the right, and room round the bars so their outlines aren't clipped)
	local bar = if scrolls then math.max(6, math.floor(0.16 * ppu + 0.5)) else 0
	local sp = if scrolls then math.max(3, math.floor(rowH * 0.07)) + 2 else 0
	local rows = {}
	for i = 1, n do
		rows[i] = { y = (if scrolls then sp else top) + (i - 1) * slot, h = rowH }
	end
	local inner = width - 2 * pad - (if scrolls then bar + 2 * sp + 4 else 0)
	local textSize = math.clamp(math.floor(rowH * 0.66), 1, 100)
	local inset = math.floor(rowH * 0.16)
	local rankW = math.ceil(math.max(rowH * 1.2, World.textWidth("#" .. n, textSize) * 1.08))
	local avatarD = math.floor(rowH * 0.84)
	local avatarX = inset + rankW + 4
	local nameX = avatarX + avatarD + 12
	local valueW = math.floor(inner * 0.27)
	local iconW = math.floor(rowH * 0.74)
	return {
		width = width,
		height = height,
		pad = pad,
		inner = inner,
		title = { y = pad, h = titleH },
		rows = rows,
		list = if scrolls then { y = top - sp, h = bottom - top + 2 * sp } else nil,
		scroll = if scrolls then { bar = bar, pad = sp, canvas = n * slot - gap + 2 * sp, slot = slot } else nil,
		footer = if o.footer then { y = height - pad - footerH, h = footerH } else nil,
		textSize = textSize,
		titleSize = math.clamp(math.floor(titleH * 0.74), 1, 100),
		cols = {
			inset = inset,
			rank = { x = inset, w = rankW },
			avatar = { x = avatarX, w = avatarD },
			-- (the name's widest: up to the icon of the widest value; fill gives it what a
			-- shorter value leaves)
			name = { x = nameX, w = inner - inset - valueW - 6 - iconW - 10 - nameX },
			value = { x = inner - inset - valueW, w = valueW },
			icon = { x = inner - inset - valueW - 6 - iconW, w = iconW },
		},
	}
end

-- The bar colour of rank `rank` (opts.podium / opts.rest override the kit's).
function WorldBoard.rowColor(rank: number, opts: any?): Color3
	local o = opts or {}
	local podium = o.podium or WorldBoard.podium
	return podium[rank] or o.rest or WorldBoard.rest
end

--[[
	A real player's round headshot, with no yielding (an rbxthumb content id), or nil: a
	userId that is not a real account's (nil, 0 or negative: made-up rows, previews) gets the
	neutral placeholder, never a stranger's face.
]]
function WorldBoard.headshot(userId: number?): string?
	if type(userId) ~= "number" or userId <= 0 or userId % 1 ~= 0 then
		return nil
	end
	return `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
end

-- The TextSize that fits `text` into `w` px, at most `size`, never under 70% of it.
function WorldBoard.fit(text: string, size: number, w: number): number
	local em = math.max(World.textWidth(text, 1), 0.5)
	return math.floor(math.clamp(w / em * 0.96, size * 0.7, size))
end

local function isImage(icon: string?): boolean
	return icon ~= nil and (string.sub(icon, 1, 3) == "rbx" or string.sub(icon, 1, 4) == "http")
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(class)
	for key, value in props do
		(i :: any)[key] = value
	end
	i.Parent = parent
	return i
end

local function corner(parent: Instance, radius: UDim)
	new("UICorner", { CornerRadius = radius }, parent)
end

local function outline(parent: Instance, thickness: number, color: Color3, name: string?)
	return new("UIStroke", {
		Name = name or "UIStroke",
		Thickness = thickness,
		Color = color,
		LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

-- Heavy text with a contextual stroke (0.1 x its size, at least 2 px).
local function text(parent: Instance, name: string, theme: any, size: number, props: { [string]: any }): TextLabel
	local label = new("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		FontFace = World.font(theme),
		TextSize = size,
		TextColor3 = WHITE,
		Text = "",
	}, parent)
	for key, value in props do
		(label :: any)[key] = value
	end
	new("UIStroke", {
		Thickness = math.max(2, size * 0.1),
		Color = World.navy,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, label)
	return label
end

local function paint(label: TextLabel, fill: World.Fill)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = fill.stroke
	end
	if #fill.stops <= 1 then
		label.TextColor3 = fill.stops[1] or WHITE
		return
	end
	label.TextColor3 = WHITE
	new("UIGradient", { Rotation = fill.rotation, Color = Color.sequenceOf(fill.stops) }, label)
end

-- An icon slot: an image (an asset / rbxasset / rbxthumb id) or a text glyph (the Robux glyph
-- World.robux), the glyph stroked like the text.
local function iconSlot(parent: Instance, name: string, icon: string?, theme: any, size: number, props: { [string]: any }): GuiObject
	local slot
	if isImage(icon) then
		slot = new("ImageLabel", { Name = name, BackgroundTransparency = 1, Image = icon, ScaleType = Enum.ScaleType.Fit }, parent)
	else
		slot = text(parent, name, theme, size, { Text = icon or "" })
	end
	for key, value in props do
		(slot :: any)[key] = value
	end
	return slot
end

-- A bar's gradient and outline for `color`; `empty` = a rank no one holds yet (dimmed).
local function paintBar(row: Frame, color: Color3, empty: boolean)
	local slab = Color.deriveToy(color)
	local gradient = row:FindFirstChildOfClass("UIGradient") or new("UIGradient", { Rotation = 90 }, row)
	gradient.Color = Color.sequenceOf({ slab.top, slab.mid, slab.bottom })
	row.BackgroundTransparency = if empty then 0.6 else 0
	local edge = row:FindFirstChild("Edge") :: UIStroke?
	if edge then
		edge.Color = slab.outline
		edge.Transparency = if empty then 0.55 else 0
	end
end

--[[
	WorldBoard.build(part, props) -> the SurfaceGui (on the part's Front). props:
	  title        the board's name ("Top Score")
	  color        the title's colour: a Color3 or a role / hue / rarity name (World.fill)
	  icon         the value's icon: an image id, or a text glyph (World.robux); it also sits
	               left of the title
	  valueStyle   the value text's fill (any World.fill style; default: `color`)
	  rows         bars (default WorldBoard.Rows)
	  visible      bars shown at once (default: all); fewer than rows = a scrolling list
	  footer       the footer line's first text ("Your rank: -"); nil = no footer
	  podium, rest the bar colours (default WorldBoard.podium / WorldBoard.rest)
	  namePrefix   put before every name ("@" only for usernames; default none)
	  name         the SurfaceGui's name (default "Board")
	  ppu          PixelsPerStud (default WorldBoard.PixelsPerStud)
	  maxDistance  (default 0 = always drawn); face (default Front); theme
	  into         mount in this container (a client's PlayerGui) with Adornee = part, instead
	               of on the part: needed for a scrolling board to take input
	Children: "Panel", "TitleIcon", "TitleDrop", "Title", "Row1".."RowN" (each: "Rank", "Avatar"
	{ "Headshot", "Placeholder" }, "PlayerName", "ValueIcon", "Value"), and with a footer
	"FooterBand" and "Footer". Scrolling, the rows are in the ScrollingFrame "Rows" instead:
	find one with WorldBoard.row(gui, i).
]]
function WorldBoard.build(part: BasePart, props: any): SurfaceGui
	local theme = World.theme(props.theme)
	local n = props.rows or WorldBoard.Rows
	local ppu = props.ppu or WorldBoard.PixelsPerStud
	local look = WorldBoard.layout(Vector2.new(part.Size.X, part.Size.Y), { rows = n, visible = props.visible, footer = props.footer, ppu = ppu })
	local titleFill = World.fill(props.color, theme)
	local valueFill = World.fill(props.valueStyle or props.color, theme)
	local base = titleFill.stops[#titleFill.stops]
	local gui = new("SurfaceGui", {
		Name = props.name or "Board",
		Face = props.face or Enum.NormalId.Front,
		LightInfluence = 0,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = ppu,
		MaxDistance = props.maxDistance or 0,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		Active = true, -- (it takes the wheel / drag over it, so the camera doesn't zoom)
	})
	gui:SetAttribute("Rows", n)
	gui:SetAttribute("TextSize", look.textSize)
	gui:SetAttribute("NameX", look.cols.name.x)
	gui:SetAttribute("ValueW", look.cols.value.w)
	gui:SetAttribute("IconW", look.cols.icon.w)
	gui:SetAttribute("Inset", look.cols.inset)
	gui:SetAttribute("Inner", look.inner)
	gui:SetAttribute("NamePrefix", props.namePrefix or "")
	gui:SetAttribute("BoardTitle", props.title or "")
	gui:SetAttribute("Visible", if look.scroll then props.visible else n)

	-- the panel: dark navy, faint studs, a chunky dark edge (inset by its own width)
	local edgePx = math.max(4, math.floor(ppu * 0.12))
	local panel = new("ImageLabel", {
		Name = "Panel",
		Position = UDim2.fromOffset(edgePx, edgePx),
		Size = UDim2.new(1, -2 * edgePx, 1, -2 * edgePx),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Image = Assets.studToy,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(ppu / 2, ppu / 2),
		ImageTransparency = 0.92,
	}, gui)
	new("UIGradient", { Rotation = 90, Color = Color.sequenceOf({ PANEL_TOP, PANEL_BOTTOM }) }, panel)
	corner(panel, UDim.new(0, math.floor(ppu * 0.36)))
	outline(panel, edgePx, PANEL_EDGE)

	-- the title: the board's colour, a heavy tinted stroke and a navy drop; its icon on the left
	local iconD = math.floor(look.title.h * 0.8)
	local titleX = look.pad + iconD + 14
	local titleW = look.inner - iconD - 14 - 10
	local titleText = props.title or ""
	local titleSize = WorldBoard.fit(titleText, look.titleSize, titleW)
	-- (centre the icon + title as one group)
	local groupW = iconD + 14 + math.min(titleW, World.textWidth(titleText, titleSize))
	local shift = math.max(0, (look.inner - groupW) / 2 - 4)
	local titleIcon = iconSlot(gui, "TitleIcon", props.icon, theme, math.floor(iconD * 0.9), {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(look.pad + shift, look.title.y + look.title.h / 2),
		Size = UDim2.fromOffset(iconD, iconD),
		Rotation = -8,
		ZIndex = 4,
	})
	if titleIcon:IsA("TextLabel") then
		paint(titleIcon, valueFill) -- (a text glyph: the value's own fill)
	end
	local drop = math.max(2, math.floor(titleSize * 0.07 + 0.5))
	for _, which in { "TitleDrop", "Title" } do
		local label = text(gui, which, theme, titleSize, {
			Position = UDim2.fromOffset(titleX + shift, look.title.y + (if which == "TitleDrop" then drop else 0)),
			Size = UDim2.fromOffset(titleW, look.title.h),
			Text = titleText,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = if which == "TitleDrop" then 3 else 4,
		})
		local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
		stroke.Thickness = math.max(3, titleSize * 0.12)
		if which == "Title" then
			paint(label, titleFill)
		else
			label.TextColor3 = World.navy
			stroke.Color = World.navy
		end
	end

	-- the bars (scrolling: on a ScrollingFrame's canvas, a slim bar on the right)
	local size = look.textSize
	local cols = look.cols
	local holder: Instance = gui
	local rowX = look.pad
	if look.list and look.scroll then
		local s = look.scroll
		holder = new("ScrollingFrame", {
			Name = "Rows",
			Position = UDim2.fromOffset(look.pad, look.list.y),
			Size = UDim2.fromOffset(look.width - 2 * look.pad, look.list.h),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			CanvasSize = UDim2.fromOffset(0, s.canvas),
			ScrollBarThickness = s.bar,
			ScrollBarImageColor3 = WHITE,
			ScrollBarImageTransparency = 0.25,
			VerticalScrollBarInset = Enum.ScrollBarInset.None,
			ElasticBehavior = Enum.ElasticBehavior.Never,
			ZIndex = 2,
		}, gui)
		holder:SetAttribute("Slot", s.slot)
		holder:SetAttribute("Pad", s.pad)
		holder:SetAttribute("RowH", look.rows[1].h)
		rowX = s.pad
	end
	for i, r in look.rows do
		local row = new("Frame", {
			Name = "Row" .. i,
			Position = UDim2.fromOffset(rowX, r.y),
			Size = UDim2.fromOffset(look.inner, r.h),
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, holder)
		row:SetAttribute("Rank", i)
		corner(row, UDim.new(0, math.floor(r.h * 0.3)))
		outline(row, math.max(3, math.floor(r.h * 0.07)), PANEL_EDGE, "Edge")
		paintBar(row, WorldBoard.rowColor(i, props), true)
		row:SetAttribute("BarColor", WorldBoard.rowColor(i, props))
		text(row, "Rank", theme, size, {
			Position = UDim2.fromOffset(cols.rank.x, 0),
			Size = UDim2.fromOffset(cols.rank.w, r.h),
			Text = "#" .. i,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 3,
		})
		-- the avatar: a round seat, the headshot clipped round, or the placeholder person
		local seat = new("Frame", {
			Name = "Avatar",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, cols.avatar.x, 0.5, 0),
			Size = UDim2.fromOffset(cols.avatar.w, cols.avatar.w),
			BackgroundColor3 = SEAT,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 3,
		}, row)
		corner(seat, UDim.new(0.5, 0))
		outline(seat, math.max(2, math.floor(r.h * 0.05)), World.navy)
		local shot = new("ImageLabel", {
			Name = "Headshot",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = "",
			Visible = false,
			ZIndex = 4,
		}, seat)
		corner(shot, UDim.new(0.5, 0))
		local placeholder = new("Frame", { Name = "Placeholder", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 }, seat)
		local head = new("Frame", {
			Name = "Head",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.38),
			Size = UDim2.fromScale(0.4, 0.4),
			BackgroundColor3 = SILHOUETTE,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, placeholder)
		corner(head, UDim.new(0.5, 0))
		local body = new("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.62),
			Size = UDim2.fromScale(0.66, 0.5),
			BackgroundColor3 = SILHOUETTE,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, placeholder)
		corner(body, UDim.new(0.45, 0))
		text(row, "PlayerName", theme, size, {
			Position = UDim2.fromOffset(cols.name.x, 0),
			Size = UDim2.fromOffset(cols.name.w, r.h),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		})
		iconSlot(row, "ValueIcon", props.icon, theme, size, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, cols.icon.x, 0.5, 0),
			Size = UDim2.fromOffset(cols.icon.w, cols.icon.w),
			Visible = false,
			ZIndex = 3,
		})
		local value = text(row, "Value", theme, size, {
			Position = UDim2.fromOffset(cols.value.x, 0),
			Size = UDim2.fromOffset(cols.value.w, r.h),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		})
		paint(value, valueFill)
		local glyph = row:FindFirstChild("ValueIcon")
		if glyph and glyph:IsA("TextLabel") then
			paint(glyph, valueFill) -- (a text glyph: the value's own fill)
		end
	end

	-- the footer: a dark band in the board's colour, the line in a pale tint of it
	if look.footer then
		local band = new("Frame", {
			Name = "FooterBand",
			Position = UDim2.fromOffset(look.pad, look.footer.y),
			Size = UDim2.fromOffset(look.inner, look.footer.h),
			BackgroundColor3 = Color.mix(base, PANEL_BOTTOM, 0.72),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, gui)
		corner(band, UDim.new(0, math.floor(look.footer.h * 0.3)))
		outline(band, math.max(3, math.floor(look.footer.h * 0.06)), base)
		text(gui, "Footer", theme, math.floor(look.footer.h * 0.62), {
			Position = UDim2.fromOffset(look.pad + 12, look.footer.y),
			Size = UDim2.fromOffset(look.inner - 24, look.footer.h),
			Text = if type(props.footer) == "string" then props.footer else "",
			TextColor3 = Color.mix(base, WHITE, 0.6),
			ZIndex = 3,
		})
	end

	if props.into then
		gui.Adornee = part
		gui.Parent = props.into
	else
		gui.Parent = part
	end
	return gui
end

-- Row `i` of a board ("Row" .. i), on the board or in its scrolling list; nil past its rows.
function WorldBoard.row(gui: Instance, i: number): Frame?
	local holder = gui:FindFirstChild("Rows") or gui
	local row = holder:FindFirstChild("Row" .. i)
	return if row and row:IsA("Frame") then row else nil
end

--[[
	WorldBoard.fill(gui, list): the bars show `list` in order (at most the gui's Rows); the
	ranks past it stay as dimmed empty bars. An entry: { name, value, avatar? }; avatar is an
	image id (WorldBoard.headshot) or nil for the neutral placeholder. A scrolling board shows
	max(visible, #list) bars and scrolls only that far (no long run of empty bars).
]]
function WorldBoard.fill(gui: Instance, list: { any })
	local n = gui:GetAttribute("Rows") or WorldBoard.Rows
	local size = gui:GetAttribute("TextSize") or 40
	local inner = gui:GetAttribute("Inner") or 600
	local inset = gui:GetAttribute("Inset") or 10
	local nameX = gui:GetAttribute("NameX") or 150
	local valueW = gui:GetAttribute("ValueW") or 160
	local iconW = gui:GetAttribute("IconW") or 40
	local prefix = gui:GetAttribute("NamePrefix") or ""
	local scroller = gui:FindFirstChild("Rows")
	local shown = n
	if scroller and scroller:IsA("ScrollingFrame") then
		shown = math.clamp(#list, gui:GetAttribute("Visible") or n, n)
		local slot = scroller:GetAttribute("Slot") or 0
		local rowH = scroller:GetAttribute("RowH") or slot
		local pad = scroller:GetAttribute("Pad") or 0
		scroller.CanvasSize = UDim2.fromOffset(0, (shown - 1) * slot + rowH + 2 * pad)
	end
	for i = 1, n do
		local row = WorldBoard.row(gui, i)
		if not row then
			continue
		end
		row.Visible = i <= shown
		local entry = list[i]
		local barColor = row:GetAttribute("BarColor")
		if typeof(barColor) == "Color3" then
			paintBar(row :: Frame, barColor, entry == nil)
		end
		local rank = row:FindFirstChild("Rank") :: TextLabel?
		local name = row:FindFirstChild("PlayerName") :: TextLabel?
		local value = row:FindFirstChild("Value") :: TextLabel?
		local icon = row:FindFirstChild("ValueIcon") :: GuiObject?
		local seat = row:FindFirstChild("Avatar") :: Frame?
		if rank then
			local fade = if entry then 0 else 0.5
			rank.TextTransparency = fade
			local edge = rank:FindFirstChildOfClass("UIStroke")
			if edge then
				edge.Transparency = fade
			end
		end
		-- the value right-aligned, its icon just before it, the name up to the icon
		local valueText = if entry then tostring(entry.value or "") else ""
		local valueSize = WorldBoard.fit(valueText, size, valueW)
		local valuePx = math.min(valueW, World.textWidth(valueText, valueSize))
		local iconX = inner - inset - valuePx - 6 - iconW
		if value then
			value.Text = valueText
			value.TextSize = valueSize
		end
		if icon then
			icon.Visible = entry ~= nil
			icon.Position = UDim2.new(0, iconX, 0.5, 0)
		end
		if name then
			local nameText = if entry then prefix .. tostring(entry.name or "") else ""
			local nameW = math.max(0, iconX - 10 - nameX)
			name.Text = nameText
			name.Size = UDim2.new(0, nameW, 1, 0)
			name.TextSize = WorldBoard.fit(nameText, size, nameW)
		end
		if seat then
			seat.Visible = entry ~= nil
			local shot = seat:FindFirstChild("Headshot") :: ImageLabel?
			local placeholder = seat:FindFirstChild("Placeholder") :: Frame?
			local avatar = if entry and type(entry.avatar) == "string" and entry.avatar ~= "" then entry.avatar else nil
			if shot then
				shot.Image = avatar or ""
				shot.Visible = avatar ~= nil
			end
			if placeholder then
				placeholder.Visible = avatar == nil
			end
		end
	end
end

-- WorldBoard.setFooter(gui, text): the footer line (a no-op on a board without one).
function WorldBoard.setFooter(gui: Instance, line: string)
	local label = gui:FindFirstChild("Footer")
	if label and label:IsA("TextLabel") then
		label.Text = line
	end
end

-- The board's title as built.
function WorldBoard.title(gui: Instance): string
	local title = gui:FindFirstChild("Title")
	return if title and title:IsA("TextLabel") then title.Text else ""
end

return WorldBoard
