-- StudKit/Primitives/Chevron
-- The big light "becomes" arrow between two columns of pills (docs/MENUS.md 1.5, game 4's
-- rebirth chevrons): a chunky block arrow, white fading to pale blue, with a navy outline. Drawn
-- from frames (no image upload): a shaft and a head (a square turned 45 deg, half of it clipped
-- away). The outline layer is drawn first and the fill layer over it, so the seam where the shaft
-- meets the head never shows. The head's flat back edge (above and below the shaft) is a clip,
-- which cuts the diamond's stroke off, so the outline layer also strokes a bar there, clipped to
-- the left of the edge: the outline runs all the way round. Every stroke is a UIStroke at
-- `crisp` thickness (whole screen px). `pulse` breathes it 1.0 <-> 1.06 every 1.2 s (the action
-- is ready).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Color = require(script.Parent.Parent.Core.Color)

local e = React.createElement

local TOP = Color3.fromHex("#FFFFFF")
local BOTTOM = Color3.fromHex("#B9E4FF")
local NAVY = Color3.fromHex("#0D1032")
local BACK_PAD = 8 -- room left of the head's back edge for its stroke (strokes stay under 8 design px)

--[[
	props:
	  size        height in design px (default 64); the width is 1.15 x
	  fill        { top, bottom } Color3 override (default white -> pale blue)
	  outline     Color3 (default navy #0D1032)
	  pulse       breathe (when the action it points to is ready)
	  Rotation, Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Chevron(props: any)
	local crisp = Provider.useCrisp()
	local theme = Provider.useTheme()
	local h = props.size or 64
	local w = math.floor(h * 1.15)
	local headDepth = math.floor(h / 2)
	local base = w - headDepth -- the head's flat back edge
	local shaftH = math.floor(h * 0.46)
	local shaftY = math.floor((h - shaftH) / 2)
	local side = h / math.sqrt(2)
	local stroke = crisp(4, theme.preset.minStroke or 2)
	local pulse = Motion.usePulse(1.2, 1.06, props.pulse == true)
	local top = (props.fill and props.fill.top) or TOP
	local bottom = (props.fill and props.fill.bottom) or BOTTOM
	local outline = props.outline or NAVY
	-- the shaft's own gradient continues the head's (the head spans the full height)
	local shaftTop = Color.mix(top, bottom, shaftY / h)
	local shaftBottom = Color.mix(top, bottom, (shaftY + shaftH) / h)

	local function layer(name: string, withStroke: boolean, z: number)
		local function strokeOf()
			return if withStroke
				then e("UIStroke", {
					Color = outline,
					Thickness = stroke,
					LineJoinMode = Enum.LineJoinMode.Round,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				})
				else nil
		end
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, {
			Shaft = e("Frame", {
				Position = UDim2.fromOffset(0, shaftY),
				Size = UDim2.fromOffset(base + math.floor(h * 0.12), shaftH),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, math.floor(shaftH * 0.22)) }),
				Gradient = e("UIGradient", { Color = ColorSequence.new(shaftTop, shaftBottom), Rotation = 90 }),
				Stroke = strokeOf(),
			}),
			-- the head: the right half of a diamond, clipped at its back edge
			Clip = e("Frame", {
				Position = UDim2.fromOffset(base, -8),
				Size = UDim2.fromOffset(headDepth + 16, h + 16),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
			}, {
				Head = e("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(0, 8 + h / 2),
					Size = UDim2.fromOffset(side, side),
					Rotation = 45,
					BackgroundColor3 = Color3.new(1, 1, 1),
					BorderSizePixel = 0,
				}, {
					Corner = e("UICorner", { CornerRadius = UDim.new(0, math.floor(h * 0.06)) }),
					Gradient = e("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 45 }),
					Stroke = strokeOf(),
				}),
			}),
			-- the head's back edge: a bar starting at the clip line (x = base) whose stroke's left
			-- side sits just left of it; a clip keeps only that side (top and bottom rounded like
			-- the other joins). The clip reaches 1 px into the head, so the bar overlaps it: Roblox
			-- culls a fully clipped frame together with its stroke. The head's fill covers that
			-- 1 px, the shaft's fill the bar's middle.
			BackClip = if withStroke
				then e("Frame", {
					Position = UDim2.fromOffset(base - BACK_PAD + 1, -BACK_PAD),
					Size = UDim2.fromOffset(BACK_PAD, h + 2 * BACK_PAD),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
				}, {
					Back = e("Frame", {
						Position = UDim2.fromOffset(BACK_PAD - 1, BACK_PAD),
						Size = UDim2.fromOffset(BACK_PAD, h),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
					}, {
						Stroke = strokeOf(),
					}),
				})
				else nil,
		})
	end

	return e("Frame", {
		Size = UDim2.fromOffset(w, h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Rotation = props.Rotation,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = pulse }),
		Outline = layer("Outline", true, 1),
		Fill = layer("Fill", false, 2),
	})
end

return Chevron
