-- StudKit/Components/StatChip
-- A status chip: icon + big white number + an optional small green "+" (MENUS 1.2, 1.3, 4.2).
-- The 1-3 numbers that describe the player's state for a menu ("3/3" pets out, "4/50" stored)
-- sit in the window header as chips (Window `chips`), and the same chip works under hero cards
-- and in the HUD. The "+" opens whatever raises the cap; `warn` (the cap is reached) turns the
-- number to the warning style and pulses the "+". `plusTag` hangs a price over the "+".
-- (Components/HeaderChip is the same component under the name the window docs use.)

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local PriceChip = require(script.Parent.PriceChip)
local Tooltip = require(script.Parent.Tooltip)

local e = React.createElement

--[[
	props:
	  icon        Assets / Icons key, id or element (the unit: a paw means pets)
	  text        "3/3", "x2.1", "37/75"
	  style       number text style (default "white"; "warning" when warn)
	  onPlus()    shows the green "+" right after the number
	  plusTag     { price = 99, currency? } a lime price over the "+"
	  warn        the cap is reached: warning-style number, the "+" pulses
	  tooltip     a title shown on hover (what the number means), tooltipText its line
	  size        chip height in design px (default 70: header chips; icon = height, number 0.62x)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function StatChip(props: any)
	local theme = Provider.useTheme()
	local h = props.size or 70
	local warn = props.warn == true
	local hovered, setHovered = React.useState(false)
	-- the row's width in design px (measured: the number decides it), for the hover button
	local rowW, setRowW = React.useBinding(h)
	local pulse = Motion.usePulse(0.9, 1.12, warn and props.onPlus ~= nil)
	local textSize = math.floor(h * 0.62)
	local plusSize = math.floor(h * 0.54)
	local glass = theme.preset.recipe == "glass"

	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.floor(h * 0.1)),
		}),
		Icon = if props.icon
			then e("Frame", { Size = UDim2.fromOffset(h, h), BackgroundTransparency = 1, LayoutOrder = 1 }, {
				Icon = e(Icon, {
					image = props.icon,
					size = math.floor(h * 1.05),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				}),
			})
			else nil,
		Number = e(StrokedText, {
			Text = props.text or "",
			TextSize = textSize,
			style = if warn then "warning" else (props.style or "white"),
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 2,
		}),
	}
	if props.onPlus then
		children.Plus = e("Frame", {
			Size = UDim2.fromOffset(plusSize, plusSize),
			BackgroundTransparency = 1,
			LayoutOrder = 3,
		}, {
			Scale = e("UIScale", { Scale = pulse }),
			Button = e(Pressable, {
				Size = UDim2.fromScale(1, 1),
				hoverScale = 1.12,
				onActivated = props.onPlus,
				render = function(state)
					return e(Surface, {
						variant = "success",
						size = "xs",
						radius = if glass then 4 else math.floor(plusSize * 0.28),
						pressed = state.pressed,
						shine = "hover",
						shineTrigger = state.shineTick,
						studs = false,
						Size = UDim2.fromScale(1, 1),
					}, {
						Plus = e(StrokedText, { Text = "+", TextSize = math.floor(plusSize * 0.9), strokeWidth = 2, drop = 1 }),
					})
				end,
			}),
			Tag = if props.plusTag
				then e(PriceChip, {
					amount = props.plusTag.price,
					currency = props.plusTag.currency,
					style = "lime",
					TextSize = math.floor(h * 0.34),
					-- (over the "+", poking out of the top: the close button sits to its right)
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 0, 6),
					Rotation = 8,
					ZIndex = 8,
				})
				else nil,
		})
	end

	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Row = e("Frame", {
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, h),
			BackgroundTransparency = 1,
			[React.Change.AbsoluteSize] = if props.tooltip
				then function(rbx: Frame)
					local s = rbx.AbsoluteSize
					if s.Y > 0 then
						-- (screen px -> design px by the known height: right under any UIScale)
						setRowW(math.floor(s.X / s.Y * h + 0.5))
					end
				end
				else nil,
		}, children),
		-- The hover area and its tooltip. Hover never changes the chip's layout: nothing resizes.
		-- The button is OFFSET-sized from the measured row: a scale-sized child of this
		-- AutomaticSize chip latches whatever width the chip once had (a tooltip parented here
		-- used to widen it and every chip in the header shifted, for good). The tooltip hangs off
		-- the button and is drawn in the Provider's top layer, over the window body.
		Hover = if props.tooltip
			then e("TextButton", {
				Text = "",
				BackgroundTransparency = 1,
				Size = rowW:map(function(w: number)
					return UDim2.fromOffset(math.max(0, w - (if props.onPlus then plusSize + 8 else 0)), h)
				end),
				ZIndex = 2,
				[React.Event.MouseEnter] = function()
					setHovered(true)
				end,
				[React.Event.MouseLeave] = function()
					setHovered(false)
				end,
			}, {
				Tip = if hovered
					then e(Tooltip, {
						title = props.tooltip,
						titleStyle = "white",
						text = props.tooltipText,
						width = 300,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 1, 10),
						ZIndex = 30,
					})
					else nil,
			})
			else nil,
	})
end

return StatChip
