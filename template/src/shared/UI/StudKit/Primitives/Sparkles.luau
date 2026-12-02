-- StudKit/Primitives/Sparkles
-- Twinkling 4-point stars over premium art (crates, prismatic cards): each scales
-- 0.6 -> 1.1 and fades in/out on its own random phase, with a slow drift.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Assets = require(script.Parent.Parent.Core.Assets)
local Motion = require(script.Parent.Parent.Core.Motion)

local e = React.createElement

local function Sparkle(props: any)
	local phase = Motion.useLoop(props.period, true, 0.5)
	return e("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = phase:map(function(t)
			local drift = math.sin(t * math.pi * 2) * 0.01
			return UDim2.fromScale(props.x + drift, props.y - drift)
		end),
		Size = UDim2.fromOffset(props.size, props.size),
		BackgroundTransparency = 1,
		Image = Assets.sparkle,
		ImageColor3 = props.color,
		ImageTransparency = phase:map(function(t)
			return math.max(props.floor or 0, 1 - math.sin(t * math.pi)) -- the `transparency` floor
		end),
		ZIndex = props.ZIndex,
	}, {
		Scale = e("UIScale", {
			Scale = phase:map(function(t)
				return 0.6 + 0.5 * math.sin(t * math.pi)
			end),
		}),
	})
end

--[[ props: points = { {x, y, size?}... } (0..1 of the parent), color, period, ZIndex,
	transparency (the least transparency a sparkle reaches, default 0; a warm-up draws them
	at 0.97, Core/WarmUp) ]]
local function Sparkles(props: any)
	if not Assets.has(Assets.sparkle) then
		return nil
	end
	local children = {}
	for i, p in props.points or {} do
		children["S" .. i] = e(Sparkle, {
			x = p[1],
			y = p[2],
			size = p[3] or 28,
			color = props.color or Color3.fromRGB(255, 230, 60),
			period = (props.period or 1.0) + (i % 3) * 0.17,
			ZIndex = props.ZIndex or 5,
			floor = props.transparency,
		})
	end
	return e(React.Fragment, nil, children)
end

return Sparkles
