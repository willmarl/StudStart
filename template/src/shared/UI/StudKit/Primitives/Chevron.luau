-- StudKit/Primitives/Chevron
-- The big light "becomes" arrow between two columns of pills (docs/MENUS.md 1.5, game 4's
-- rebirth chevrons): a chunky block arrow, white fading to pale blue, with a navy outline.
-- `pulse` breathes it 1.0 <-> 1.06 every 1.2 s (the action is ready). `flip` points it left (a
-- Back button's arrow). `Rotation` turns it to point anywhere (an edge arrow toward a target).
--
-- Drawn from two white masks (assets/chevron_fill.png, assets/chevron_outline.png, made by
-- tools/arrows/make_arrows.py from this shape): the outline mask tinted with `outline` under the
-- fill mask coloured by a top-to-bottom UIGradient. It used to be frames (a shaft and a turned
-- square whose back half a ClipsDescendants frame cut away), but Roblox turns clipping off under
-- any rotated ancestor, CanvasGroups included: a rotated Chevron showed the head's whole diamond
-- with the shaft's end under it (an edge arrow pointing at a target). Images need
-- no clips, so any Rotation, or a rotated parent, keeps the flat-backed head.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Motion = require(script.Parent.Parent.Core.Motion)
local Assets = require(script.Parent.Parent.Core.Assets)

local e = React.createElement

local TOP = Color3.fromHex("#FFFFFF")
local BOTTOM = Color3.fromHex("#B9E4FF")
local NAVY = Color3.fromHex("#0D1032")
-- the masks' canvas: the arrow (64 tall, 73 wide at design size) plus MASK_PAD design px on every
-- side (tools/arrows/make_arrows.py MASK_PAD; the outline's 4 px stroke sits inside it)
local MASK_H, MASK_W, MASK_PAD = 64, 73, 6

--[[
	props:
	  size        height in design px (default 64); the width is 1.15 x
	  fill        { top, bottom } Color3 override (default white -> pale blue)
	  outline     Color3 (default navy #0D1032)
	  pulse       breathe (when the action it points to is ready)
	  flip        point left
	  Rotation    degrees, turns the arrow about its centre
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Chevron(props: any)
	local h = props.size or 64
	local w = math.floor(h * 1.15)
	local k = h / MASK_H -- design px per mask design px
	local pulse = Motion.usePulse(1.2, 1.06, props.pulse == true)
	local top = (props.fill and props.fill.top) or TOP
	local bottom = (props.fill and props.fill.bottom) or BOTTOM
	-- flipped = turned half round (the shape is symmetric top to bottom), with the gradient turned
	-- back so the light end stays on top
	local flip = props.flip == true
	local imageW = (MASK_W + 2 * MASK_PAD) * k
	local imageH = (MASK_H + 2 * MASK_PAD) * k

	local function mask(name: string, image: string, z: number, children: any?)
		return e("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(imageW, imageH),
			BackgroundTransparency = 1,
			Image = image,
			ImageColor3 = if name == "Outline" then props.outline or NAVY else Color3.new(1, 1, 1),
			ScaleType = Enum.ScaleType.Stretch,
			ZIndex = z,
		}, children)
	end

	return e("Frame", {
		Size = UDim2.fromOffset(w, h),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Rotation = (props.Rotation or 0) + (if flip then 180 else 0),
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = pulse }),
		Outline = mask("Outline", Assets.chevronOutline, 1),
		Fill = mask("Fill", Assets.chevronFill, 2, {
			-- the gradient spans the whole image; stretch it so top/bottom land on the arrow's own
			-- top and bottom edges (the pad above and below is transparent anyway)
			Gradient = e("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, top),
					ColorSequenceKeypoint.new(MASK_PAD / (MASK_H + 2 * MASK_PAD), top),
					ColorSequenceKeypoint.new(1 - MASK_PAD / (MASK_H + 2 * MASK_PAD), bottom),
					ColorSequenceKeypoint.new(1, bottom),
				}),
				Rotation = if flip then 270 else 90,
			}),
		}),
	})
end

return Chevron
