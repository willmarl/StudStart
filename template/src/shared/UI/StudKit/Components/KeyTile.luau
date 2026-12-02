-- StudKit/Components/KeyTile
-- A big square key action under a world panel (docs/MENUS.md 1.19, M5, 4.14): the keyboard key
-- in huge letters on the slab (E, R, Q), what it does on a label straddling the bottom edge
-- ("Open", "x3 Open", "Auto"). The key also activates it. On touch there is no keyboard, so the
-- letter hides and the label moves into the middle: the tile is the tap target.
-- `selected` (a toggle that is on, "Auto: ON") draws the white outline.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Badge = require(script.Parent.Badge)

local e = React.createElement

--[[
	props:
	  letter       the key shown ("E"). (Not `key`: React keeps `key` for itself and never
	               passes it to a component.)
	  keyCode      Enum.KeyCode that activates it (desktop)
	  label        what it does ("Open", "x3 Open", "Auto: ON")
	  icon         optional: on touch, shown above the label in place of the letter
	  variant      slab colour (default "info"); neighbouring tiles never share a hue
	  selected     white outline (a toggle that is on)
	  disabled     darkened (can't afford, opening)
	  tag          Badge props over the top-right corner ({ text = "BEST!" })
	  size         design px (default 119)
	  onActivated
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function KeyTile(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local touch = sc.touch == true
	local size = props.size or 119
	local keySize = math.floor(size * 0.63) -- 75 at 119
	local labelSize = math.floor(size * 0.27)
	return e(Pressable, {
		Size = UDim2.fromOffset(size, size),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		disabled = props.disabled,
		keyCode = if touch then nil else props.keyCode,
		onActivated = props.onActivated,
		onDisabledActivated = props.onDisabledActivated,
		render = function(state)
			local overlay: any = {}
			if not touch then
				overlay.Label = e(StrokedText, {
					Text = props.label or "",
					TextSize = labelSize,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.04)),
					Size = UDim2.new(1, math.floor(size * 0.7), 0, labelSize + 6),
					fit = true,
					ZIndex = 8,
				})
			end
			if props.tag then
				local tag = table.clone(props.tag)
				tag.Position = tag.Position or UDim2.new(1, -math.floor(size * 0.1), 0, 0)
				tag.TextSize = tag.TextSize or math.floor(size * 0.24)
				tag.ZIndex = 9
				overlay.Tag = e(Badge, tag)
			end
			local face: any = {}
			if touch then
				if props.icon then
					face.Icon = e(Icon, {
						image = props.icon,
						Size = UDim2.fromScale(0.56, 0.56),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.36),
						ZIndex = 2,
					})
				end
				face.Label = e(StrokedText, {
					Text = props.label or "",
					TextSize = math.floor(size * 0.3),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, if props.icon then 0.78 else 0.5),
					Size = UDim2.new(1, -8, 0, math.floor(size * 0.36)),
					fit = true,
					ZIndex = 3,
				})
			else
				face.Key = e(StrokedText, {
					Text = props.letter or "",
					TextSize = keySize,
					Position = UDim2.fromOffset(0, -math.floor(size * 0.05)),
					Size = UDim2.fromScale(1, 1),
					ZIndex = 3,
				})
			end
			return e(Surface, {
				variant = props.variant or "info",
				size = "lg",
				radius = if theme.preset.recipe == "glass" then 8 else math.floor(size * 0.17),
				disabled = props.disabled,
				pressed = state.pressed,
				selected = props.selected or (state.selected and not state.hovered),
				shine = "hover",
				shineTrigger = state.shineTick,
				Size = UDim2.fromScale(1, 1),
				overlay = overlay,
			}, face)
		end,
	})
end

return KeyTile
