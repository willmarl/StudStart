-- StudKit/Components/CompareRow
-- A "before -> after" stat row for upgrade and rebirth screens: icon + label on the left,
-- the current value, a chunky arrow and the new value on the right. The new value carries
-- the meaning colour (lime = better by default, "error" = worse). Rows are flat (no lip),
-- tinted with the window's hue instead of mid-grey (STYLE do/don't 7). Use several rows with
-- one fixed TextSize (siblings never get different sizes).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Inset = require(script.Parent.Parent.Primitives.Inset)

local e = React.createElement

-- A right-pointing arrow drawn from two slabs (fonts differ in arrow glyphs).
local function Arrow(props: any)
	local h = props.height
	local t = math.max(8, math.floor(h * 0.3)) -- bar thickness
	local barb = math.floor(h * 0.62)
	local width = math.floor(h * 1.25)
	local tip = width - math.floor(t * 0.35)
	local d = barb * 0.3536 -- (barb / 2) * cos 45
	local function bar(name: string, x: number, y: number, length: number, rotation: number, z: number)
		return e(Surface, {
			key = name,
			variant = props.variant,
			size = "xs",
			flat = true,
			studs = false,
			radius = math.floor(t / 2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, x, 0.5, y),
			Size = UDim2.fromOffset(length, t),
			Rotation = rotation,
			ZIndex = z,
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(width, h),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
	}, {
		Shaft = bar("Shaft", (tip - t * 0.4) / 2, 0, tip - t * 0.4, 0, 1),
		Upper = bar("Upper", tip - d, -d, barb, 45, 2),
		Lower = bar("Lower", tip - d, d, barb, -45, 3),
	})
end

--[[
	props:
	  label          "Strength per hit"
	  icon           Assets key / id / element (optional)
	  before, after  strings ("x2", "x3")
	  afterStyle     text style of the new value (default "lime"; "error" when it gets worse)
	  beforeStyle    default "white"
	  arrowVariant   default "success"
	  tone           window hue / role tinting the row (Toy); default neutral inset
	  TextSize       default 38 (md)
	  size           Vector2 (default 640 x 84)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function CompareRow(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or Vector2.new(640, 84)
	local textSize = props.TextSize or theme.textSize.md
	local iconSize = math.floor(size.Y * 0.7)
	local valueW = math.floor(size.X * 0.19)

	local right = e("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}),
		Before = e(StrokedText, {
			Text = props.before or "",
			TextSize = textSize,
			style = props.beforeStyle or "white",
			Size = UDim2.fromOffset(valueW, size.Y - 8),
			TextXAlignment = Enum.TextXAlignment.Right,
			LayoutOrder = 1,
		}),
		Arrow = e(
			Arrow,
			{ height = math.floor(textSize * 0.8), variant = props.arrowVariant or "success", LayoutOrder = 2 }
		),
		After = e(StrokedText, {
			Text = props.after or "",
			TextSize = textSize,
			style = props.afterStyle or "lime",
			Size = UDim2.fromOffset(valueW, size.Y - 8),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 3,
		}),
	})

	local leftX = 16
	local left: any = {}
	if props.icon then
		left.Icon = e(Icon, {
			image = props.icon,
			size = iconSize,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			ZIndex = 3,
		})
		leftX = 12 + iconSize + 10
	end
	left.Label = e(StrokedText, {
		Text = props.label or "",
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(leftX, 0),
		Size = UDim2.new(1, -(leftX + 2 * valueW + 90), 1, -4),
		ZIndex = 3, -- (no fit: sibling rows keep one label size; pick TextSize so labels fit)
	})
	left.Right = right

	return e(Inset, {
		tone = props.tone,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	}, left)
end

return CompareRow
