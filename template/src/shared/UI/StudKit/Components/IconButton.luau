-- StudKit/Components/IconButton
-- A small square button that is just an icon (settings, music, camera toggles, the HUD's
-- top-right corner). The kit's bevel slab with the icon filling it; a short label may
-- straddle the bottom edge like a HudButton's, and a tooltip pops above it on hover.
-- As a toggle (`on` = true / false) the icon carries the state, not the colour: off is the
-- same icon dimmed with a red slash across it (like a muted speaker), so the button keeps
-- its place and hue in the HUD and reads at a glance.
-- `bare = true` drops the slab: just the big icon and its label (the reference HUDs' "Daily
-- Rewards" / "Spin!" corner buttons).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Tooltip = require(script.Parent.Tooltip)
local Badge = require(script.Parent.Badge)

local e = React.createElement

local SLASH = Color3.fromHex("#FF2437")
local SLASH_OUTLINE = Color3.fromHex("#3E0006")

--[[
	props:
	  icon          Assets key / id / element (a glyph, a ModelView)
	  on            nil = a plain button; true / false = a toggle (off: dimmed + red slash)
	  variant       slab colour (default "dark": tool buttons; the icon pops)
	  size          design px (default 64)
	  label         short word on the bottom edge (optional; "FORWARD")
	  tooltip       title shown above on hover (desktop) / while pressed (touch)
	  tooltipText   its body line (optional)
	  bare          no slab: the icon (bigger) and its label only
	  badge         Badge props (a "SOON" pill, a "!" dot) on the top-right corner
	  onActivated, keyCode, disabled
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function IconButton(props: any)
	local theme = Provider.useTheme()
	local size = props.size or 64
	local glass = theme.preset.recipe == "glass"
	local off = props.on == false
	local labelSize = math.max(16, math.floor(size * 0.26))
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
			if off then
				-- the slash: a rounded red bar with a dark outline, corner to corner over the icon
				overlay.Slash = e("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, if props.label then 0.42 else 0.5),
					Size = UDim2.fromOffset(math.floor(size * 0.86), math.max(5, math.floor(size * 0.11))),
					Rotation = -45,
					BackgroundColor3 = SLASH,
					BorderSizePixel = 0,
					ZIndex = 5,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
					Stroke = e("UIStroke", { Color = SLASH_OUTLINE, Thickness = math.max(2, math.floor(size * 0.035)) }),
				})
			end
			if props.label then
				overlay.Label = e(StrokedText, {
					Text = props.label,
					TextSize = labelSize,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.06)),
					Size = UDim2.new(1, math.floor(size * 0.5), 0, labelSize + 6),
					fit = true,
					ZIndex = 6,
				})
			end
			if props.badge then
				local b = if type(props.badge) == "table" then table.clone(props.badge) else { kind = "dot", text = props.badge }
				b.Position = b.Position or UDim2.new(1, 2, 0, 2)
				b.size = b.size or math.floor(size * 0.32)
				overlay.Badge = e(Badge, b)
			end
			local tip = props.tooltip and (state.hovered or state.pressed)
			if tip then
				overlay.Tip = e(Tooltip, {
					title = props.tooltip,
					titleStyle = "white",
					text = props.tooltipText,
					width = props.tooltipWidth or 260,
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 1, math.floor(size * 0.2) + (if props.label then labelSize else 0)),
					ZIndex = 20,
				})
			end
			if props.bare then
				overlay.Icon = if props.icon
					then e(Icon, {
						image = props.icon,
						Size = UDim2.fromScale(0.96, 0.96),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, if props.label then 0.4 else 0.5),
						transparency = if off or props.disabled then 0.45 else nil,
						ZIndex = 2,
					})
					else nil
				return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, overlay)
			end
			return e(Surface, {
				variant = props.variant or "dark",
				size = "sm",
				radius = if glass then 5 else math.floor(size * 0.2),
				disabled = props.disabled,
				pressed = state.pressed,
				selected = state.selected and not state.hovered,
				shine = "hover",
				shineTrigger = state.shineTick,
				Size = UDim2.fromScale(1, 1),
				overlay = overlay,
			}, {
				Icon = if props.icon
					then e(Icon, {
						image = props.icon,
						Size = UDim2.fromScale(if props.label then 0.66 else 0.74, if props.label then 0.66 else 0.74),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, if props.label then 0.42 else 0.5),
						transparency = if off then 0.45 else nil,
						ZIndex = 2,
					})
					else nil,
			})
		end,
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(IconButton)
