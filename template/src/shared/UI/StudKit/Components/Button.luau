-- StudKit/Components/Button
-- The stud-slab button. Colour = meaning: success (buy/claim/equip), cta (the ONE big action),
-- premium (Robux), danger, neutral (locked/back), gift, info, currency, rainbow (best value
-- only), or any hue / Color3. disabled = same colour darkened ~58%, label stays white.
-- Slots: icon (left of the label), bigIcon (behind the label, breaking the top edge),
-- price (icon + amount inside), tag (overhangs the top-right corner), caption (straddles
-- the bottom edge).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Color = require(script.Parent.Parent.Core.Color)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Sunburst = require(script.Parent.Parent.Primitives.Sunburst)
local PriceChip = require(script.Parent.PriceChip)
local Badge = require(script.Parent.Badge)

local e = React.createElement
local RAINBOW = Color.hexList(Color.RAINBOW)

-- height, default width, TextSize, metrics key (design px at 1080)
local SIZES = {
	sm = { h = 56, w = 170, text = 30, metrics = "sm" },
	md = { h = 76, w = 240, text = 38, metrics = "md" },
	lg = { h = 91, w = 294, text = 42, metrics = "lg" },
	xl = { h = 109, w = 367, text = 50, metrics = "xl" },
}

--[[
	props:
	  text, variant (default "success"), size "sm"|"md"|"lg"|"xl" (default "md")
	  width (design px) | Size (UDim2)
	  disabled, onActivated, keyCode, onDisabledActivated (a click while disabled: Pressable)
	  icon            Assets key / id, left of the label
	  bigIcon         Assets key / id, centred behind the label, ~1.1x height, pokes out the top
	  bigIconScale    its size as a share of the height (default 1.15)
	  glow            a soft white sunburst behind the bigIcon (offers: "2x Wins", "4x Speed")
	  sideIcon        an icon overhanging the LEFT edge, tilted (game 4's "MAX" pencil); the
	                  label moves right to clear it
	  textSize        label TextSize override (design px)
	  fitText         shrink the label to the button's width (never under 70%) when it would
	                  overflow: buttons in a row whose width the layout decides (ActionBar)
	  price           { amount, currency?, style?, old?, format? }  (replaces/follows the label)
	  tag             Badge props, overhangs the top-right corner ({ text = "BEST!", style = "best" });
	                  { price = 9 } is a lime Robux price hanging over a corner (Position /
	                  AnchorPoint to move it: game 4's offers hang it over the top-left)
	  caption         { text, style? } straddling the bottom edge ("KEEP LEVELS!", "Buy 3")
	  shine           override auto shine sweep (default: preset.shineAll, or cta/premium/rainbow)
	  animateRainbow  scroll the rainbow fill (one cycle per 6 s)
	  selected        white outline (segmented/selected state)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Button(props: any)
	local theme = Provider.useTheme()
	local spec = SIZES[props.size or "md"] or SIZES.md
	local variant = props.variant or "success"
	local disabled = props.disabled == true
	local width = props.width or spec.w
	local textSize = props.textSize or math.floor(spec.text * (theme.preset.labelScale or 1))
	local shineDefault = theme.preset.shineAll or variant == "cta" or variant == "premium" or variant == "rainbow"
	local shine = (if props.shine ~= nil then props.shine else shineDefault) and not disabled
	local animated = variant == "rainbow" and props.animateRainbow == true and not disabled
	local rainbowFill = Motion.useCycle(RAINBOW, theme.motion.rainbowCycle, animated)

	return e(Pressable, {
		Size = props.Size or UDim2.fromOffset(width, spec.h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		disabled = disabled,
		onActivated = props.onActivated,
		onDisabledActivated = props.onDisabledActivated,
		keyCode = props.keyCode,
		render = function(state)
			local content: any = {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, math.floor(spec.text * 0.25)),
				}),
			}
			if props.icon then
				content.Icon = e(Icon, { image = props.icon, size = math.floor(spec.h * 0.58), LayoutOrder = 1 })
			end
			if props.text then
				local fitLabel = props.fitText and not props.price
				content.Label = e(StrokedText, {
					Text = props.text,
					TextSize = textSize,
					AutomaticSize = if fitLabel then nil else Enum.AutomaticSize.XY,
					Size = if fitLabel
						then UDim2.new(1, -(if props.icon then math.floor(spec.h * 0.58) + 24 else 20), 0, textSize + 8)
						else nil,
					fit = fitLabel,
					LayoutOrder = 2,
				})
			end
			if props.price then
				content.Price = e(PriceChip, {
					amount = props.price.amount,
					currency = props.price.currency,
					style = props.price.style or "plain",
					old = props.price.old,
					format = props.price.format,
					TextSize = textSize,
					LayoutOrder = 3,
				})
			end

			local face: any = {}
			if props.bigIcon then
				-- (sized from the button's real height when Size overrides the size's default)
				local h = if props.Size then props.Size.Y.Offset else spec.h
				if h <= 0 then
					h = spec.h
				end
				local big = math.floor(h * (props.bigIconScale or 1.15))
				face.BigIcon = e(Icon, {
					image = props.bigIcon,
					size = big,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, -math.floor(h * 0.12)),
					ZIndex = 1,
					transparency = 0.05,
				})
				if props.glow then
					face.Glow = e(Sunburst, {
						Size = UDim2.fromOffset(big * 1.5, big * 1.5),
						Position = UDim2.new(0.5, 0, 0.5, -math.floor(h * 0.12)),
						transparency = 0.55,
						spin = true,
						ZIndex = 0,
					})
				end
			end
			local overlay: any = {}
			if props.sideIcon then
				local h = if props.Size then props.Size.Y.Offset else spec.h
				if h <= 0 then
					h = spec.h
				end
				overlay.SideIcon = e(Icon, {
					image = props.sideIcon,
					size = math.floor(h * 1.25),
					AnchorPoint = Vector2.new(0.42, 0.55),
					Position = UDim2.fromScale(0, 0.5),
					Rotation = -12,
					ZIndex = 7,
				})
				content.Pad = e("UIPadding", { PaddingLeft = UDim.new(0, math.floor(h * 0.55)) })
			end
			if props.tag and props.tag.price then
				-- premium price tag overhanging a corner: lime Robux icon + number, no plate
				overlay.Tag = e(PriceChip, {
					amount = props.tag.price,
					currency = props.tag.currency,
					format = props.tag.format,
					style = props.tag.style or "lime",
					TextSize = props.tag.TextSize or math.floor(spec.text * 0.9),
					AnchorPoint = props.tag.AnchorPoint or Vector2.new(0.5, 0.5),
					Position = props.tag.Position or UDim2.new(1, -math.floor(spec.h * 0.3), 0, 0),
					Rotation = props.tag.rotation,
					ZIndex = 8,
				})
			elseif props.tag then
				local tag = table.clone(props.tag)
				tag.Position = tag.Position or UDim2.new(1, -math.floor(spec.h * 0.25), 0, 0)
				tag.TextSize = tag.TextSize or math.floor(spec.text * 0.85)
				tag.ZIndex = 8
				overlay.Tag = e(Badge, tag)
			end
			if props.caption then
				overlay.Caption = e(StrokedText, {
					Text = props.caption.text,
					style = props.caption.style or "lime",
					TextSize = props.caption.TextSize or math.floor(spec.text * 0.62),
					AutomaticSize = Enum.AutomaticSize.XY,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 1, -2),
					ZIndex = 8,
				})
			end

			return e(Surface, {
				variant = variant,
				size = spec.metrics,
				disabled = disabled,
				pressed = state.pressed,
				selected = props.selected or (state.selected and not state.hovered),
				shine = if shine then true else "hover",
				shineTrigger = state.shineTick,
				fill = if animated then rainbowFill else nil,
				Size = UDim2.fromScale(1, 1),
				overlay = overlay,
			}, {
				Glow = face.Glow,
				BigIcon = face.BigIcon,
				Row = e("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 3,
				}, content),
			})
		end,
	})
end

return Button
