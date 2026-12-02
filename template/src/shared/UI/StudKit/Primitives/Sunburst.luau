-- StudKit/Primitives/Sunburst
-- Soft light rays fanning out from behind item art (shop cards, rewards, featured banners).
-- Static by default; `spin` turns it slowly (40 s per turn).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Assets = require(script.Parent.Parent.Core.Assets)
local Motion = require(script.Parent.Parent.Core.Motion)

local e = React.createElement

--[[ props: color, transparency, spin, period, Size, Position, ZIndex ]]
local function Sunburst(props: any)
	local phase = Motion.useLoop(props.period or 40, props.spin == true, 0)
	if not Assets.has(Assets.sunburst) then
		return nil
	end
	return e("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.Position or UDim2.fromScale(0.5, 0.5),
		Size = props.Size or UDim2.fromScale(1.4, 1.4),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundTransparency = 1,
		Image = Assets.sunburst,
		ImageColor3 = props.color or Color3.new(1, 1, 1),
		ImageTransparency = props.transparency or 0.75,
		Rotation = phase:map(function(t)
			return t * 360
		end),
		ZIndex = props.ZIndex or 1,
	})
end

return Sunburst
