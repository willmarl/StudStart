-- StudKit/Components/CloseButton
-- Square pink-red slab with a white X (dark stroke). Never a dark X on red: that reads disabled.
-- Lives inside a window header on the right, or floats just outside the top-right corner of
-- the thing it closes (spin wheels, egg odds). Hover = +5% scale, no colour change.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Sound = require(script.Parent.Parent.Core.Sound)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

--[[ props: onActivated, size (Vector2, default preset window.close), Position, AnchorPoint, ZIndex, LayoutOrder ]]
local function CloseButton(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or theme.preset.window.close
	local scale = Provider.useScale()
	if scale.touch then
		-- 48 pt minimum on touch
		local minDesign = theme.layout.touch.closeMin / scale.scale
		size = Vector2.new(math.max(size.X, minDesign), math.max(size.Y, minDesign))
	end
	local glyph = math.floor(size.Y * 0.62)
	return e(Pressable, {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		hoverScale = 1.05,
		sound = false,
		onActivated = function()
			Sound.play("close")
			if props.onActivated then
				props.onActivated()
			end
		end,
		render = function(state)
			return e(Surface, {
				variant = "close",
				size = "sm",
				radius = if theme.preset.recipe == "glass" then 8 else 14,
				pressed = state.pressed,
				shine = "hover",
				shineTrigger = state.shineTick,
				studs = math.floor(size.Y / 4),
				Size = UDim2.fromScale(1, 1),
			}, {
				X = e(StrokedText, {
					Text = "X",
					TextSize = glyph,
					strokeColor = Color3.fromHex(if theme.preset.recipe == "glass" then "#0F1133" else "#3A0707"),
					ZIndex = 3,
				}),
			})
		end,
	})
end

return CloseButton
