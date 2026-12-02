-- StudKit/Components/EmptyState
-- A designed empty state (docs/MENUS.md 1.13): an icon, one line and the action that fills it
-- ("No pets yet" + "Find crates"). Never a blank body. Centred in whatever it is given; Window
-- `empty = {...}` renders one in place of the body, and grids use it when they have no items.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Button = require(script.Parent.Button)

local e = React.createElement

--[[
	props:
	  icon        Assets / Icons key, id or element (shown big, gently bobbing)
	  text        the one line ("No pets yet"), at most 7 words
	  action      { text, variant? (default "cta"), onActivated, icon? } the way to fill it
	  iconSize    default 150
	  Size (default fills the parent), Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function EmptyState(props: any)
	local theme = Provider.useTheme()
	local iconSize = props.iconSize or 150
	local bob = Motion.useLoop(2.4, true, 0)
	local action = props.action
	return e("Frame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Stack = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(),
			BackgroundTransparency = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, theme.space.lg),
			}),
			Art = if props.icon
				then e("Frame", { Size = UDim2.fromOffset(iconSize, iconSize), BackgroundTransparency = 1, LayoutOrder = 1 }, {
					Icon = e(Icon, {
						image = props.icon,
						size = iconSize,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = bob:map(function(t)
							return UDim2.new(0.5, 0, 0.5, math.floor(6 * math.sin(t * math.pi * 2)))
						end),
						Rotation = -6,
					}),
				})
				else nil,
			Line = e(StrokedText, {
				Text = props.text or "",
				TextSize = theme.textSize.lg,
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			}),
			Action = if action
				then e(Button, {
					text = action.text,
					icon = action.icon,
					variant = action.variant or "cta",
					size = "lg",
					onActivated = action.onActivated,
					LayoutOrder = 3,
				})
				else nil,
		}),
	})
end

return EmptyState
