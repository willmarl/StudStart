-- StudKit/Components/Toggle
-- On/off switch built from the slab recipe: a flat track (green when on, grey when off) and a
-- white pressable knob that slides across (0.14 s Back Out). The state word sits on the free
-- side of the track. Optional label to the left.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

--[[
	props:
	  on, onChange(newValue)
	  label        text to the left (optional)
	  onText, offText   default "ON" / "OFF"
	  size         Vector2 track size (default 150 x 64)
	  disabled
	  keyCode      a hotkey that flips it (Enum.KeyCode)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Toggle(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or Vector2.new(150, 64)
	local on = props.on == true
	local knobRef = React.useRef(nil)
	local knobW = math.floor(size.X * 0.46)
	local pad = 6
	local labelWidth = if props.label then 260 else 0

	React.useEffect(function()
		Motion.tween(knobRef.current, Motion.info.release, {
			Position = if on then UDim2.new(1, -pad, 0.5, 0) else UDim2.new(0, pad, 0.5, 0),
			AnchorPoint = if on then Vector2.new(1, 0.5) else Vector2.new(0, 0.5),
		})
	end, { on })

	return e("Frame", {
		Size = UDim2.fromOffset(size.X + labelWidth, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Label = if props.label
			then e(StrokedText, {
				Text = props.label,
				TextSize = math.floor(size.Y * 0.5),
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.new(0, labelWidth - 12, 1, 0),
			})
			else nil,
		Switch = e(Pressable, {
			Size = UDim2.fromOffset(size.X, size.Y),
			Position = UDim2.fromOffset(labelWidth, 0),
			hoverScale = 1.04,
			disabled = props.disabled,
			keyCode = props.keyCode, -- (a hotkey flips it, like any pressable)
			sound = false,
			onActivated = function()
				Sound.play("toggle")
				if props.onChange then
					props.onChange(not on)
				end
			end,
			render = function(state)
				return e(Surface, {
					variant = if on then "success" else "neutral",
					size = "sm",
					flat = true,
					disabled = props.disabled,
					radius = if theme.preset.recipe == "glass" then 6 else math.floor(size.Y * 0.3),
					Size = UDim2.fromScale(1, 1),
				}, {
					Word = e(StrokedText, {
						Text = if on then (props.onText or "ON") else (props.offText or "OFF"),
						TextSize = math.floor(size.Y * 0.42),
						AnchorPoint = Vector2.new(if on then 0 else 1, 0.5),
						Position = if on then UDim2.new(0, 12, 0.5, 0) else UDim2.new(1, -12, 0.5, 0),
						AutomaticSize = Enum.AutomaticSize.XY,
						ZIndex = 3,
					}),
					Knob = e("Frame", {
						ref = knobRef,
						AnchorPoint = if on then Vector2.new(1, 0.5) else Vector2.new(0, 0.5),
						Position = if on then UDim2.new(1, -pad, 0.5, 0) else UDim2.new(0, pad, 0.5, 0),
						Size = UDim2.new(0, knobW, 1, 2),
						BackgroundTransparency = 1,
						ZIndex = 4,
					}, {
						Slab = e(Surface, {
							variant = Color3.fromHex("#F4F4F4"),
							size = "sm",
							pressed = state.pressed,
							radius = if theme.preset.recipe == "glass" then 5 else math.floor(size.Y * 0.26),
							Size = UDim2.fromScale(1, 1),
						}),
					}),
				})
			end,
		}),
	})
end

return Toggle
