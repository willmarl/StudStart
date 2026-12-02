-- StudKit/Components/ItemCell
-- The compact collection cell (docs/MENUS.md M3, 4.8): about 120 x 124, a white studded slab
-- (Toy) or a dark glass one, the name on the top edge, the art in the middle, the stat (icon +
-- number) at the bottom, and a green check on the top-right corner when it is equipped. The name
-- line fits between the corner badges (never under them), and drops below them when both top
-- corners are taken or the name is too long for the room between them.
-- Every cell in a grid fills the same slots (MENUS 1.8). A tap SELECTS (the detail panel acts);
-- the selected cell gets a thicker outline in the window's hue (white cards can't use the white
-- selection outline). States: normal, locked (lock + "Locked"), undiscovered (black silhouette +
-- "???"). `new` adds a dot badge, `tag` a tilted tag ("LIMITED"), `count` an "x3" pill.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Badge = require(script.Parent.Badge)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout) -- (the name's fit)

local e = React.createElement

local WHITE_SLAB = {
	outline = Color3.fromHex("#000000"),
	lip = Color3.fromHex("#000000"),
	rimTop = Color3.fromHex("#E2E2E2"),
	rimBottom = Color3.fromHex("#C4C4C4"),
	rimTransparency = 0,
	fill = ColorSequence.new(Color3.fromHex("#FFFFFF"), Color3.fromHex("#F1F1F1")),
	fillRotation = 90,
	textStroke = Color3.fromHex("#000000"),
	rainbow = false,
	disabled = false,
}
local GLASS_CELL = Color3.fromHex("#3B4150")

-- the check pops in (0 -> 1.15 -> 1, Back Out) whenever it appears
local function Pop(props: any)
	local ref = Motion.usePopIn(0.2, 0)
	return e("Frame", {
		AnchorPoint = props.AnchorPoint,
		Position = props.Position,
		Size = props.Size,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
	}, {
		Scale = e("UIScale", { ref = ref }),
		Item = props.item,
	})
end

--[[
	props:
	  name, image (key / id / element: a ModelView), rarity (optional: a rarity-coloured cell)
	  variant         colour override for the cell (default white Toy / dark Glass)
	  stat            { icon, text } bottom line ("x1.08" with a speed icon)
	  checked         equipped: the green check over the top-right corner
	  selected        the picked cell: a thicker outline in `selectedVariant`
	  selectedVariant the window's header hue (default "cyan"; Glass uses the white outline)
	  state           "normal" | "locked" | "undiscovered"
	  count           number -> an "x3" pill on the top-left corner (one cell per kind)
	  tag             "LIMITED" (a tilted tag across the left edge) | Badge props
	  new             a "!" dot on the top-left corner (just got it)
	  hideName        no name line (a detail panel already titles it): the art grows
	  size            Vector2 (default 120 x 124)
	  onActivated     select it
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function ItemCell(props: any)
	local theme = Provider.useTheme()
	local glass = theme.preset.recipe == "glass"
	local size: Vector2 = props.size or Vector2.new(120, 124)
	local state = props.state or "normal"
	local silhouette = state == "undiscovered"
	local locked = state == "locked"
	local nameSize = math.max(16, math.floor(size.Y * 0.16))
	local statSize = math.max(15, math.floor(size.Y * 0.155))
	-- the name's fit (one line, or two when one would shrink it under 85%), in the
	-- narrowest room the corner badges can leave it; two lines push the art down a little
	local cornerC = math.floor(math.min(size.X, size.Y) * 0.28)
	local nameRoom = size.X - 12 - (if props.checked then math.floor(cornerC * 0.7) + 2 else 0) - (if props.count or props.new then math.floor(cornerC * 0.75) + 5 else 0)
	local nameFit = MenuLayout.nameFit(if state == "undiscovered" then "???" else (props.name or ""), nameSize, nameRoom)
	local twoLines = not props.hideName and nameFit.lines == 2

	local slab
	if props.variant then
		slab = theme:slab(props.variant)
	elseif props.rarity then
		slab = theme:rarityInfo(props.rarity).slab
	elseif glass then
		slab = theme:slab(GLASS_CELL)
	else
		slab = WHITE_SLAB
	end
	local selColor = if glass
		then theme.preset.selectedOutline
		else (theme:slab(props.selectedVariant or "cyan").base)

	return e(Pressable, {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		hoverScale = theme.preset.cardHoverScale,
		pressScale = 0.95,
		onActivated = props.onActivated,
		render = function(press)
			local face: any = {}
			if props.image then
				face.Art = e(Icon, {
					image = props.image,
					-- (a two-line name takes the top: the art shrinks and moves down)
					Size = UDim2.fromScale(if props.hideName then 0.7 elseif twoLines then 0.44 else 0.56, if props.hideName then 0.7 elseif twoLines then 0.44 else 0.56),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(
						0.5,
						if props.hideName then (if props.stat or locked then 0.44 else 0.5)
							elseif twoLines then (if props.stat or locked then 0.58 else 0.62)
							elseif props.stat or locked then 0.52
							else 0.58
					),
					color = if silhouette
						then Color3.new(0, 0, 0)
						elseif locked then Color3.fromRGB(110, 110, 110)
						else nil,
					ZIndex = 2,
				})
			end
			if locked then
				face.Lock = e(Icon, {
					image = "lock",
					size = math.floor(size.X * 0.36),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.48),
					ZIndex = 3,
				})
			end
			local statText = if locked then "Locked" elseif silhouette then nil else (props.stat and props.stat.text)
			if statText then
				face.Stat = e("Frame", {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -3),
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, statSize + 6),
					BackgroundTransparency = 1,
					ZIndex = 4,
				}, {
					Layout = e("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 2),
					}),
					Icon = if props.stat and props.stat.icon and not locked
						then e(Icon, { image = props.stat.icon, size = math.floor(statSize * 1.35), LayoutOrder = 1 })
						else nil,
					Text = e(StrokedText, {
						Text = statText,
						TextSize = statSize,
						style = if locked then "grey" else "white",
						AutomaticSize = Enum.AutomaticSize.XY,
						LayoutOrder = 2,
					}),
				})
			end

			-- Corners first, then the name between them (game 4: the check sits ON the corner,
			-- outside the text). Only the check overhangs (by 30%, inside a grid gap); the left
			-- corner's count / new badges sit inside the cell, so neighbours' badges never meet.
			local overlay: any = {}
			local c = math.floor(math.min(size.X, size.Y) * 0.28) -- corner badge size
			local leftReserve, rightReserve = 6, 6
			if props.checked then
				overlay.Check = e(Pop, {
					AnchorPoint = Vector2.new(0.7, 0.3),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(c, c),
					ZIndex = 8,
					item = e(Icon, { image = "check", Size = UDim2.fromScale(1, 1), Rotation = 8 }),
				})
				rightReserve = math.floor(c * 0.7) + 2
			end
			local countText = if props.count and props.count > 1 then "x" .. tostring(props.count) else nil
			if countText then
				local ph = math.floor(c * 0.8)
				local pw = math.floor(#countText * math.floor(ph * 0.6) * 0.68 + ph * 0.6)
				overlay.Count = e(Badge, {
					kind = "pill",
					text = countText,
					variant = "dark",
					size = ph,
					notify = false,
					AnchorPoint = Vector2.new(0, 0),
					Position = UDim2.fromOffset(3, 3),
					ZIndex = 8,
				})
				leftReserve = pw + 5
			end
			if props.new then
				local d = math.floor(c * 0.75)
				overlay.New = e(Badge, {
					kind = "dot",
					text = "!",
					size = d,
					-- the top-left corner, or the left edge when a count holds the corner
					AnchorPoint = if countText then Vector2.new(0, 0.5) else Vector2.new(0, 0),
					Position = if countText then UDim2.new(0, 3, 0.42, 0) else UDim2.fromOffset(3, 3),
					ZIndex = 9,
				})
				if not countText then
					leftReserve = d + 5
				end
			end
			if props.tag then
				local tag = if type(props.tag) == "string" then { text = props.tag, style = "limited" } else table.clone(props.tag)
				tag.TextSize = tag.TextSize or math.floor(size.Y * 0.13)
				tag.rotation = tag.rotation or -12
				-- at the left edge, under the name and above the stat line (inside the cell: grids
				-- scroll, and a scroll clips anything past its edge)
				-- (a tag centres its text on its position, so it is placed by its half width)
				local half = math.floor(#tostring(tag.text or "") * tag.TextSize * 0.31)
				tag.AnchorPoint = tag.AnchorPoint or Vector2.new(0.5, 0.5)
				tag.Position = tag.Position or UDim2.new(0, half + 6, 0.64, 0)
				tag.ZIndex = 9
				overlay.Tag = e(Badge, tag)
			end
			if not props.hideName then
				-- both top corners taken, or a name too long for the room between them at full
				-- size: the name drops under the badges and gets the full width
				local text = if silhouette then "???" else (props.name or "")
				local between = size.X - leftReserve - rightReserve
				local both = (leftReserve > 6 and rightReserve > 6)
					or ((leftReserve > 6 or rightReserve > 6) and #text * nameSize * 0.5 > between)
				local left = if both then 6 else leftReserve
				local right = if both then 6 else rightReserve
				-- a name too long for one line at 85% wraps onto two (MenuLayout.nameFit: a two-word
				-- name shrunk onto one line read at 6 px on a phone); the art makes room under it
				local fit = nameFit -- (fitted to the narrowest room the corners can leave)
				overlay.Name = e(StrokedText, {
					Text = fit.text,
					TextSize = fit.size,
					Position = UDim2.fromOffset(left, if both then math.floor(c * 0.62) else 3),
					Size = UDim2.new(1, -(left + right), 0, math.ceil(fit.lines * fit.size * MenuLayout.LINE_HEIGHT) + 4),
					fit = true,
					ZIndex = 7,
				})
			end

			local selected = props.selected or (press.selected and not press.hovered)
			local card = theme.preset.card
			return e(Surface, {
				slab = slab,
				size = "sm",
				lip = 3,
				outline = if selected then card.outline + 3 else nil,
				rim = 2,
				radius = if glass then card.radius else 14,
				pressed = press.pressed,
				outlineColor = if selected then selColor elseif glass then card.outlineNeutral else nil,
				studs = theme.preset.studs.tile,
				studTransparency = if slab == WHITE_SLAB then theme.preset.studs.onWhite else nil,
				shine = "hover",
				shineTrigger = press.shineTick,
				Size = UDim2.fromScale(1, 1),
				overlay = overlay,
			}, face)
		end,
	})
end

return ItemCell
