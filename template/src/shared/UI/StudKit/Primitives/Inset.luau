-- StudKit/Primitives/Inset
-- A sunken sub-panel inside a window body (stat box, side panel, list container).
--   Toy:   flat grey #A6A6A6 slab, black outline, light rim, thicker bottom (game 4 Pets panel)
--   Glass: another 50% black over the body + white-50% ring, near-black outline, radius 10
-- `tone` = a hue/role tints the Toy inset instead of grey (light tint of the window colour).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Color = require(script.Parent.Parent.Core.Color)
local Theme = require(script.Parent.Parent.Core.Theme)
local Surface = require(script.Parent.Surface)
local Panel = require(script.Parent.Panel)

local e = React.createElement

local function Inset(props: any)
	local theme = Provider.useTheme()
	local w = theme.preset.window
	if theme.preset.recipe == "glass" then
		return e(Panel, {
			Size = props.Size,
			Position = props.Position,
			AnchorPoint = props.AnchorPoint,
			LayoutOrder = props.LayoutOrder,
			ZIndex = props.ZIndex,
			color = w.inset,
			transparency = w.insetTransparency or 0.5,
			outline = w.bodyOutline,
			outlineWidth = 5,
			ring = Color3.new(1, 1, 1),
			ringTransparency = 0.5,
			ringWidth = 3,
			radius = 10,
		}, props.children)
	end
	local fill = w.inset
	if props.tone then
		local base = Theme.baseOf(theme, props.tone)
		if base then
			fill = Color.mix(base, Color3.new(1, 1, 1), 0.55)
		end
	end
	return e(Surface, {
		slab = {
			outline = w.bodyOutline,
			lip = w.bodyOutline,
			rimTop = Color.mix(fill, Color3.new(1, 1, 1), 0.35),
			rimBottom = Color.mix(fill, Color3.new(1, 1, 1), 0.35),
			rimTransparency = 0,
			fill = ColorSequence.new(fill),
			fillRotation = 90,
		},
		size = "md",
		lip = 3,
		rim = 2,
		radius = 20,
		studTransparency = 0.92,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	}, props.children)
end

return Inset
