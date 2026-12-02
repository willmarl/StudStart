-- StudKit/Components/CurrencyCounter
-- Icon + big gradient number (no background panel) + optional small green "+" that opens the
-- currency shop. The number rolls up to new values (0.5 s Quad Out) with a 1.12x pulse.
-- game 4's proportions (docs/parity.md): the icon is the row height, the number's TextSize ~0.68
-- of it, and the "+" sits on the icon's bottom-right corner (`plusBeside = true`: after the number).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Format = require(script.Parent.Parent.Core.Format)
local Motion = require(script.Parent.Parent.Core.Motion)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)

local e = React.createElement

--[[
	props:
	  value        number
	  icon         Assets key / id (default "coin")
	  style        text style: "gold" (default), "cash", "white", ...
	  prefix       e.g. "$"
	  format       "short" (default) | "commas" | function(number) -> string (the game's own)
	  height       row height (default layout.counter.height = 66)
	  onPlus       shows the "+" button when set
	  plusBeside   put the "+" after the number instead of on the icon's corner
	  wholeTap     the whole counter (plus hitPad design px round it, default 16) taps onPlus:
	               a phone's tap target (MenuLayout.MIN_TAP_PX), not the small "+" alone
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function CurrencyCounter(props: any)
	local theme = Provider.useTheme()
	local h = props.height or theme.layout.counter.height
	local value, pulse = Motion.useRollUp(props.value or 0)
	local fmt = if type(props.format) == "function"
		then props.format
		elseif props.format == "commas" then Format.commas
		else Format.short
	local prefix = props.prefix or ""
	local plusSize = math.floor(h * (if props.plusBeside then 0.6 else 0.46))
	local function plus()
		return e(Pressable, {
			Size = UDim2.fromOffset(plusSize, plusSize),
			LayoutOrder = 3,
			AnchorPoint = if props.plusBeside then nil else Vector2.new(0.5, 0.5),
			Position = if props.plusBeside then nil else UDim2.fromScale(0.86, 0.84),
			ZIndex = 3,
			onActivated = props.onPlus,
			render = function(state)
				return e(Surface, {
					variant = "success",
					size = "xs",
					radius = if theme.preset.recipe == "glass" then 4 else math.floor(plusSize * 0.3),
					pressed = state.pressed,
					studs = false,
					Size = UDim2.fromScale(1, 1),
				}, {
					Plus = e(StrokedText, { Text = "+", TextSize = math.floor(plusSize * 0.85), strokeWidth = 2, drop = 1 }),
				})
			end,
		})
	end

	local row = e("Frame", {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, h),
		Position = if props.wholeTap then nil else props.Position,
		AnchorPoint = if props.wholeTap then nil else props.AnchorPoint,
		LayoutOrder = if props.wholeTap then nil else props.LayoutOrder,
		ZIndex = if props.wholeTap then nil else props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.floor(h * 0.12)),
		}),
		Icon = e("Frame", { Size = UDim2.fromOffset(h, h), BackgroundTransparency = 1, LayoutOrder = 1 }, {
			Icon = e(Icon, { image = props.icon or "coin", size = h }),
			Plus = if props.onPlus and not props.plusBeside then plus() else nil,
		}),
		Number = e(StrokedText, {
			Text = value:map(function(v)
				return prefix .. fmt(math.floor(v + 0.5))
			end),
			TextSize = math.floor(h * 0.68),
			style = props.style or "gold",
			AutomaticSize = Enum.AutomaticSize.XY,
			LayoutOrder = 2,
			scale = pulse,
		}),
		Plus = if props.onPlus and props.plusBeside then plus() else nil,
	})
	if not (props.wholeTap and props.onPlus) then
		return row
	end
	-- `wholeTap`: the whole counter, padded to `hitPad` design px round it, is one tap target
	-- for onPlus (the "+" alone draws about 15 x 15 screen px on a small phone)
	local pad = props.hitPad or 16
	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Row = row,
		Hit = e(Pressable, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 2 * pad, 1, 2 * pad),
			hoverScale = 1,
			pressScale = 1,
			ZIndex = 6,
			onActivated = props.onPlus,
		}),
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(CurrencyCounter)
