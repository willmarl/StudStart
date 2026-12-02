-- StudKit/Components/Pill
-- A stat value as a coloured slab (docs/MENUS.md 1.4, 1.5, 4.4): "x3 Speed" on a blue pill with
-- the stat's icon big at its LEFT edge, overhanging it (game 4), and the label centred in the
-- rest. `iconSide = "behind"` puts the icon behind the label instead. Flat (no lip: you can't press it),
-- coloured by the STAT, not by the menu (one colour per stat across the game). Used in compares
-- (ComparePills), detail panels and hero cards.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

-- height, default width, TextSize
local SIZES = {
	sm = { h = 56, w = 200, text = 31, metrics = "sm" },
	md = { h = 76, w = 264, text = 40, metrics = "md" },
	lg = { h = 91, w = 320, text = 46, metrics = "lg" },
}

--[[
	props:
	  text        "x3 Speed", "Max Lvl. 125"
	  icon        Assets / Icons key, id or element, drawn big behind the label (optional)
	  iconScale   its size as a share of the height (default 1.05)
	  iconSide    "left" (default: on the left edge, overhanging it by a quarter) | "behind"
	  variant     the stat's colour (role / hue / Color3; default "info")
	  size        "sm" | "md" (default) | "lg"
	  width       design px (default per size) | Size (UDim2)
	  TextSize    label size override (siblings: pass one size to all)
	  style       label text style (default "white")
	  disabled    darkened (a stat you don't have yet)
	  shine, shineTrigger   Surface's sweep (true = now and then; "hover" = each trigger change)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Pill(props: any)
	local theme = Provider.useTheme()
	local spec = SIZES[props.size or "md"] or SIZES.md
	local h = if props.Size and props.Size.Y.Offset > 0 then props.Size.Y.Offset else spec.h
	local textSize = props.TextSize or math.floor(spec.text * (theme.preset.labelScale or 1))
	local iconSize = math.floor(h * (props.iconScale or 1.05))
	local behind = props.iconSide == "behind"
	-- the label's room: right of the icon's inner three quarters
	local leftPad = if props.icon and not behind then math.floor(iconSize * 0.75) else 8
	return e(Surface, {
		variant = props.variant or "info",
		size = spec.metrics,
		flat = true,
		disabled = props.disabled,
		shine = props.shine,
		shineTrigger = props.shineTrigger,
		Size = props.Size or UDim2.fromOffset(props.width or spec.w, spec.h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	}, {
		-- (content never clips: the icon may overhang the slab)
		Icon = if props.icon
			then e(Icon, {
				image = props.icon,
				size = iconSize,
				AnchorPoint = if behind then Vector2.new(0.5, 0.5) else Vector2.new(0.25, 0.5),
				Position = if behind then UDim2.new(0.66, 0, 0.42, 0) else UDim2.new(0, 0, 0.5, -2),
				Rotation = if behind then 8 else -8,
				transparency = if props.disabled then 0.35 else nil,
				ZIndex = 1,
			})
			else nil,
		Label = e(StrokedText, {
			Text = props.text or "",
			TextSize = textSize,
			style = props.style or "white",
			Size = UDim2.new(1, -(leftPad + 8), 1, 0),
			Position = UDim2.fromOffset(leftPad, 0),
			fit = true,
			ZIndex = 8,
		}),
	})
end

return Pill
