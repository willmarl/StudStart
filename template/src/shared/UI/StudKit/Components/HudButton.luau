-- StudKit/Components/HudButton
-- Square nav-grid / tool button (game 4's left grid, measured in docs/parity.md): a big icon
-- (~80% of the button) over the upper face that may poke a little out of the TOP edge (never the
-- sides or the bottom: the icon area clips there, so 3D renders don't spill), a heavy label
-- (~29% of the button, 3 px stroke) on top of the icon at the bottom of the face (Toy: inside,
-- the descenders touching the bottom edge; Glass: just inside too), optional notification badge
-- on the top-right corner and keybind hint top-left. Colour = category; neighbours must never
-- share a hue. Use variant "dark" for neutral tool buttons (colourful icon pops).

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
	  label, icon (Assets key / id), variant (hue / role / Color3; default "cyan")
	  size        design px (default layout.nav.size = 108)
	  badge       "!" / "3" (red dot on the top-right corner) or Badge props table
	  keybind     "B" (top-left hint)
	  labelOverhang  how far a long label may spill past the sides (share of size, default 0.36)
	  iconScale   icon box as a share of the button (default 0.8)
	  iconLift    how far the icon pokes above the top edge (share of size, default 0.06)
	  onActivated, keyCode, disabled
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function HudButton(props: any)
	local theme = Provider.useTheme()
	local size = props.size or theme.layout.nav.size
	local glass = theme.preset.recipe == "glass"
	local labelSize = math.max(20, math.floor(size * 0.29))
	local iconScale = props.iconScale or 0.8
	local lift = props.iconLift or 0.06
	return e(Pressable, {
		Size = UDim2.fromOffset(size, size),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		disabled = props.disabled,
		keyCode = props.keyCode,
		onActivated = props.onActivated,
		render = function(state)
			local overlay: any = {}
			if props.badge then
				local b = if type(props.badge) == "table"
					then table.clone(props.badge)
					else { kind = "dot", text = props.badge }
				b.Position = b.Position or UDim2.new(1, -4, 0, 4)
				b.size = b.size or math.floor(size * 0.3)
				overlay.Badge = e(Badge, b)
			end
			if props.label then
				-- (inside the face: game 4's baseline sits ~8% above the bottom edge, so the label box
				-- ends at the bottom outline and the descenders reach it)
				overlay.Label = e(StrokedText, {
					Text = props.label,
					TextSize = labelSize,
					AnchorPoint = Vector2.new(0.5, 1),
					Position = if glass
						then UDim2.new(0.5, 0, 1, -math.floor(size * 0.1))
						else UDim2.new(0.5, 0, 1, -math.floor(size * 0.055)),
					-- the label may overhang the sides a little (long words like "Excavators")
					Size = UDim2.new(1, math.floor(size * (props.labelOverhang or 0.36)), 0, labelSize + 6),
					fit = true,
					ZIndex = 4,
				})
			end
			if props.keybind then
				overlay.Key = e(StrokedText, {
					Text = props.keybind,
					TextSize = math.floor(size * 0.24),
					AutomaticSize = Enum.AutomaticSize.XY,
					Position = UDim2.fromOffset(math.floor(size * 0.1), math.floor(size * 0.06)),
					ZIndex = 4,
				})
			end
			return e(Surface, {
				variant = props.variant or "cyan",
				size = "sm",
				radius = if glass then 5 else 12,
				disabled = props.disabled,
				pressed = state.pressed,
				selected = state.selected and not state.hovered,
				shine = if theme.preset.shineAll then true else "hover",
				shineTrigger = state.shineTick,
				Size = UDim2.fromScale(1, 1),
				overlay = overlay,
			}, {
				-- (the icon area clips the sides and the bottom but reaches above the top edge, so
				-- the icon can poke out of the top like game 4's and a 3D render never spills
				-- sideways)
				IconArea = if props.icon
					then e("Frame", {
						Position = UDim2.fromScale(0, -0.2),
						Size = UDim2.fromScale(1, 1.2),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 2,
					}, {
						Icon = e(Icon, {
							image = props.icon,
							Size = UDim2.fromScale(iconScale, iconScale / 1.2),
							AnchorPoint = Vector2.new(0.5, 0),
							-- top of the icon `lift` above the face's top edge (the area starts 0.2 up)
							Position = UDim2.fromScale(0.5, (0.2 - lift) / 1.2),
							ZIndex = 2,
						}),
					})
					else nil,
			})
		end,
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(HudButton)
