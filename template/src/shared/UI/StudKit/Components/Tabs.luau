-- StudKit/Components/Tabs
-- Coloured tab slabs. Each tab keeps its own colour identity; the selected one gets a WHITE
-- outline and grows 8% (growing downward from its top edge in a horizontal bar), the others
-- sit slightly darker. Horizontal (top bar / segmented) or vertical (outside a window's left).
-- `placement` (docs/MENUS.md 4.18):
--   "header"   a compact segmented control sized for a window header (Mailbox, Leaderboards):
--              pass it in Window `headerContent`
--   "outside"  vertical tabs hanging off a window's LEFT edge (game 3's Index): pass it in Window
--              `overlay`; it anchors its right edge just outside the window, under the header

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Theme = require(script.Parent.Parent.Core.Theme)
local Color = require(script.Parent.Parent.Core.Color)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

local function Tab(props: any)
	local theme = Provider.useTheme()
	local scaleRef = React.useRef(nil)
	local selected = props.selected
	local base = Theme.baseOf(theme, props.item.variant or "info") or theme.baseColors.info
	local h, s, v = Color.toHSV(base)
	local variant = if selected then base else Color.fromHSV(h, s * 0.85, v * 0.82)

	React.useEffect(function()
		Motion.tween(scaleRef.current, Motion.info.hoverIn, { Scale = if selected then 1.08 else 1 })
	end, { selected })

	local size: Vector2 = props.size
	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		ZIndex = if selected then 2 else 1,
	}, {
		Grow = e("Frame", {
			-- top-anchored so the selected tab grows downward (horizontal bars)
			AnchorPoint = if props.vertical then Vector2.new(0.5, 0.5) else Vector2.new(0.5, 0),
			Position = if props.vertical then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(0.5, 0),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			Scale = e("UIScale", { ref = scaleRef }),
			Button = e(Pressable, {
				Size = UDim2.fromScale(1, 1),
				hoverScale = 1.04,
				sound = false,
				onActivated = function()
					Sound.play("click")
					props.onSelect(props.item.id)
				end,
				render = function(state)
					return e(Surface, {
						variant = variant,
						size = "md",
						selected = selected,
						pressed = state.pressed,
						shine = "hover",
						shineTrigger = state.shineTick,
						Size = UDim2.fromScale(1, 1),
					}, {
						Row = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, {
							Layout = e("UIListLayout", {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							}),
							Icon = if props.item.icon
								then e(
									Icon,
									{ image = props.item.icon, size = math.floor(size.Y * 0.62), LayoutOrder = 1 }
								)
								else nil,
							Label = e(StrokedText, {
								Text = props.item.label,
								TextSize = math.floor(size.Y * 0.42),
								AutomaticSize = Enum.AutomaticSize.XY,
								LayoutOrder = 2,
							}),
						}),
					})
				end,
			}),
		}),
	})
end

--[[
	props:
	  items      { { id, label, variant?, icon? } ... }
	  selected   id
	  onSelect(id)
	  vertical   stack vertically (default horizontal)
	  placement  nil | "header" (170 x 60, gap 8) | "outside" (vertical, 220 x 84, outside the
	             window's left edge)
	  tabSize    Vector2 (default 230 x 86 horizontal, 264 x 96 vertical); header tabs on a narrow
	             (phone) window take MenuLayout.headerTabs(...): they fit between the title and
	             the close button, at least the tap floor tall (MenuLayout.minTap)
	  gap        design px (default 12)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Tabs(props: any)
	local theme = Provider.useTheme()
	local placement = props.placement
	local vertical = props.vertical == true or placement == "outside"
	local size = props.tabSize
		or (if placement == "header"
			then Vector2.new(170, 60)
			elseif placement == "outside" then Vector2.new(220, 84)
			elseif vertical then Vector2.new(264, 96)
			else Vector2.new(230, 86))
	local gap = props.gap or (if placement == "header" then 8 else 12)
	local position, anchor = props.Position, props.AnchorPoint
	if placement == "outside" then
		anchor = anchor or Vector2.new(1, 0)
		position = position or UDim2.fromOffset(-10, theme.preset.window.header.height + 24)
	end
	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
			HorizontalAlignment = if placement == "outside" then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center,
		}),
	}
	for i, item in props.items or {} do
		children["Tab" .. i] = e(Tab, {
			item = item,
			size = size,
			vertical = vertical,
			selected = item.id == props.selected,
			onSelect = props.onSelect or function() end,
			LayoutOrder = i,
		})
	end
	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Position = position,
		AnchorPoint = anchor,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return Tabs
