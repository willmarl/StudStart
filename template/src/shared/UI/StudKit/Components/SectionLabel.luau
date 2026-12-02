-- StudKit/Components/SectionLabel
-- A section title inside a window body (docs/MENUS.md 1.15): centred white stroked text at the
-- section size (xl, 51) with the standard gap above it. No divider lines, no gold, no left
-- alignment. Shrinks to fit (never under 70%) so a long label never overflows.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

--[[
	props:
	  text
	  TextSize   default theme.textSize.xl (51)
	  style      default "white"
	  gap        space above the label (default theme.space.sm = 12; 0 for the first section)
	  width      design px (default: the parent's width)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function SectionLabel(props: any)
	local theme = Provider.useTheme()
	local size = props.TextSize or theme.textSize.xl
	local gap = props.gap or theme.space.sm
	return e("Frame", {
		Size = if props.width then UDim2.fromOffset(props.width, size + 8 + gap) else UDim2.new(1, 0, 0, size + 8 + gap),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Label = e(StrokedText, {
			Text = props.text or "",
			TextSize = size,
			style = props.style or "white",
			Position = UDim2.fromOffset(0, gap),
			Size = UDim2.new(1, 0, 0, size + 8),
			fit = true,
		}),
	})
end

return SectionLabel
