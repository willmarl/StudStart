-- StudKit/Primitives/Surface
-- The bevel stack ("stud slab"). Every coloured pressable, header, chip, card and bar is one.
-- Back -> front (see docs/STYLE.md "Bevel recipes"):
--   Base     the whole rect in the lip colour, ringed by the outline (an inner UIStroke)
--   Face     the rect minus the lip at the bottom: the 2/3-stop gradient fill
--     Studs  tiled stud texture (faint), rounded with the face
--     Sheen  static diagonal bands (Glass)
--     Shine  animated white band sweep
--   Rim      over the face: an inner UIStroke of outline + rim width in the rim colour
--   Edge     over the rim: an inner UIStroke of the outline width in the outline colour
--   Content  children, laid over the face (lip excluded) so labels centre on the face
-- Outlines and rims are UIStrokes, not nested insets: UIStroke.Thickness is a float (UIScale
-- multiplies it), so a 3 px outline draws exactly 3 screen px at any UI scale. Inset frames can't
-- do that: UDim offsets are whole numbers, and 2.84 design px truncated to 2 (1 screen px at
-- scale 0.7). Only the lip (the face's bottom) and the content inset are whole-px offsets.
-- Opaque by construction. Translucent surfaces use Primitives/Panel.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Assets = require(script.Parent.Parent.Core.Assets)
local Motion = require(script.Parent.Parent.Core.Motion)

local e = React.createElement

local SHINE_SEQ = nil :: NumberSequence?

local function shineSequence(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.47, peak + (1 - peak) * 0.5),
		NumberSequenceKeypoint.new(0.5, peak),
		NumberSequenceKeypoint.new(0.53, peak + (1 - peak) * 0.5),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Glass sheen: 3 narrow bands, ~12-18% white, leaning "/" (69 deg).
local SHEEN_SEQ = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.18, 1),
	NumberSequenceKeypoint.new(0.185, 0.84),
	NumberSequenceKeypoint.new(0.24, 0.84),
	NumberSequenceKeypoint.new(0.245, 1),
	NumberSequenceKeypoint.new(0.29, 1),
	NumberSequenceKeypoint.new(0.295, 0.86),
	NumberSequenceKeypoint.new(0.315, 0.86),
	NumberSequenceKeypoint.new(0.32, 1),
	NumberSequenceKeypoint.new(0.64, 1),
	NumberSequenceKeypoint.new(0.645, 0.86),
	NumberSequenceKeypoint.new(0.73, 0.86),
	NumberSequenceKeypoint.new(0.735, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function corner(r: number)
	return e("UICorner", { CornerRadius = UDim.new(0, math.max(0, r)) })
end

local function Shine(props: { radius: number, trigger: number?, auto: boolean?, zIndex: number? })
	local theme = Provider.useTheme()
	local cfg = theme.motion.shine
	local offset, fire = Motion.useShine({ auto = props.auto })
	React.useEffect(function()
		if props.trigger and props.trigger > 0 then
			fire()
		end
	end, { props.trigger })
	SHINE_SEQ = SHINE_SEQ or shineSequence(cfg.peak)
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = props.zIndex or 3,
	}, {
		Corner = corner(props.radius),
		Gradient = e("UIGradient", {
			Transparency = SHINE_SEQ,
			Rotation = cfg.angle,
			Offset = offset:map(function(x)
				return Vector2.new(x, 0)
			end),
		}),
	})
end

--[[
	props:
	  variant       role / hue / rarity name / Color3 / "rainbow"   (default "neutral")
	  slab          a pre-resolved theme:slab(...) (overrides variant)
	  size          metrics key "xs" | "sm" | "md" | "lg" | "xl"  (default "md")
	  outline, lip, rim, radius   overrides (design px)
	  flat          no lip (cards, bars, tiles: things you can't press)
	  disabled      darkened + desaturated
	  pressed       sunk: face moves down, lip shrinks to 1 px
	  selected      white outline
	  studs         false to hide; number = tile size override
	  studTransparency
	  sheen         override the preset's static sheen
	  shine         true = auto sweep; "hover" = only when shineTrigger changes
	  shineTrigger  number; each change fires one sweep
	  fill, fillRotation, gradientOffset (binding)   fill overrides
	  outlineColor  override
	  Size, Position, AnchorPoint, LayoutOrder, ZIndex, Rotation, Visible
	  children      content over the face
	  overlay       children positioned relative to the whole surface (overhangs, badges)
]]
local function Surface(props: any)
	local theme = Provider.useTheme()
	local crisp = Provider.useCrisp()
	local whole = Provider.useWhole()
	local preset = theme.preset
	local m = theme:metrics(props.size)
	local slab = props.slab or theme:slab(props.variant or "neutral", props.disabled)

	local outlinePx = props.outline or m.outline
	local rimPx = if props.rim == 0 then 0 else (props.rim or m.rim)
	local w = crisp(outlinePx, preset.minStroke or 1) -- (UIStroke: exact screen px, never under minStroke)
	local rim = if rimPx > 0 then crisp(rimPx, 1) else 0
	local wOffset = whole(outlinePx, preset.minStroke or 1) -- (whole design px: the content inset)
	local lip = if props.flat then 0 else whole(props.lip or m.lip, 1)
	local r = props.radius or m.radius
	local sunk = if props.pressed and lip > 0 then math.max(0, lip - 1) else 0

	local outlineColor = props.outlineColor or (if props.selected then preset.selectedOutline else slab.outline)

	local studsOn = props.studs ~= false and Assets.has(Assets[preset.studs.image])
	local tile = if type(props.studs) == "number" then props.studs else preset.studs.tile
	local sheenOn = if props.sheen ~= nil then props.sheen else preset.sheen
	local shineOn = props.shine ~= nil and props.shine ~= false

	local faceChildren: any = {
		Corner = corner(r),
		Gradient = e("UIGradient", {
			Color = props.fill or slab.fill,
			Rotation = props.fillRotation or slab.fillRotation,
			Offset = props.gradientOffset,
		}),
	}
	if studsOn then
		faceChildren.Studs = e("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = Assets[preset.studs.image],
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(tile, tile),
			ImageTransparency = props.studTransparency or preset.studs.onColor,
			ZIndex = 1,
		}, { Corner = corner(r) })
	end
	if sheenOn then
		faceChildren.Sheen = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			Corner = corner(r),
			Gradient = e("UIGradient", { Transparency = SHEEN_SEQ, Rotation = -21 }),
		})
	end
	if shineOn then
		faceChildren.Shine = e(Shine, {
			radius = r,
			trigger = props.shineTrigger,
			auto = props.shine ~= "hover",
			zIndex = 3,
		})
	end

	-- the face: the whole width, the lip left showing under it (it sinks into the lip when pressed)
	local facePosition = UDim2.fromOffset(0, sunk)
	local faceSize = UDim2.new(1, 0, 1, -lip)

	local function ring(thickness: number, color: Color3, transparency: number?, gradient: any?, z: number)
		return e("Frame", {
			Position = facePosition,
			Size = faceSize,
			BackgroundTransparency = 1,
			ZIndex = z,
		}, {
			Corner = corner(r),
			Stroke = e("UIStroke", {
				Color = color,
				Thickness = thickness,
				Transparency = transparency or 0,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
				LineJoinMode = Enum.LineJoinMode.Round,
			}, { Gradient = gradient }),
		})
	end

	return e("Frame", {
		Size = props.Size or UDim2.fromOffset(200, 76),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Rotation = props.Rotation,
		Visible = props.Visible,
		BackgroundTransparency = 1,
	}, {
		Base = e("Frame", {
			Position = UDim2.fromOffset(0, sunk),
			Size = UDim2.new(1, 0, 1, -sunk),
			BackgroundColor3 = slab.lip,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			Corner = corner(r),
			Stroke = e("UIStroke", {
				Color = outlineColor,
				Thickness = w,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		}),
		Face = e("Frame", {
			Position = facePosition,
			Size = faceSize,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 2,
		}, faceChildren),
		Rim = if rim > 0
			then ring(
				w + rim,
				Color3.new(1, 1, 1),
				slab.rimTransparency,
				e("UIGradient", { Color = ColorSequence.new(slab.rimTop, slab.rimBottom), Rotation = 90 }),
				3
			)
			else nil,
		Edge = ring(w, outlineColor, nil, nil, 4),
		Content = e("Frame", {
			Position = UDim2.fromOffset(wOffset, wOffset + sunk),
			Size = UDim2.new(1, -2 * wOffset, 1, -(2 * wOffset + lip)),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, props.children),
		Overlay = if props.overlay
			then e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 6,
			}, props.overlay)
			else nil,
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(Surface)
