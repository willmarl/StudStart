-- StudKit/Primitives/Galaxy
-- The slow animated "galaxy" background (game 4 motion): a nebula layer that rotates 360 deg
-- in 90 s and breathes +-4%, a star layer that drifts, and the stud texture panning one tile
-- per 8 s. Clipped and rounded by a CanvasGroup. Static under reduced motion.
-- Keep it faint: on white bodies it must stay under ~10% contrast so text stays clean.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Assets = require(script.Parent.Parent.Core.Assets)
local Motion = require(script.Parent.Parent.Core.Motion)

local e = React.createElement

--[[
	props:
	  radius              corner radius (match the surface it sits in)
	  strength            0..1 overall visibility (default: 0.14 on light ink, 0.5 on dark)
	  studs               pan the stud texture too (default true)
	  tall                frame is taller than wide
	  animated            default true
	  Size, Position, ZIndex
]]
local function Galaxy(props: any)
	local theme = Provider.useTheme()
	local preset = theme.preset
	local dark = preset.window.ink == "dark"
	local strength = props.strength or (if dark then 0.5 else 0.14)
	local tile = preset.studs.bodyTile
	local animated = props.animated ~= false
	local pan, rotation, breathe = Motion.useGalaxy(tile, animated)
	local starPhase = Motion.useLoop(40, animated, 0)

	return e("CanvasGroup", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex or 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, props.radius or 0) }),
		Nebula = if Assets.has(Assets.galaxy)
			then e("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1.6, 1.6),
				BackgroundTransparency = 1,
				Image = Assets.galaxy,
				ImageTransparency = 1 - strength,
				Rotation = rotation,
				ZIndex = 1,
			}, {
				Aspect = e("UIAspectRatioConstraint", {
					AspectRatio = 1,
					DominantAxis = if props.tall then Enum.DominantAxis.Height else Enum.DominantAxis.Width,
				}),
				Breathe = e("UIScale", { Scale = breathe }),
			})
			else nil,
		Stars = if Assets.has(Assets.stars)
			then e("ImageLabel", {
				Size = UDim2.new(1, 256, 1, 256),
				Position = starPhase:map(function(t)
					return UDim2.fromOffset(-256 + t * 256, -t * 256)
				end),
				BackgroundTransparency = 1,
				Image = Assets.stars,
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(256, 256),
				ImageTransparency = 1 - math.min(1, strength * (if dark then 1.4 else 1.2)),
				ImageColor3 = if dark then Color3.new(1, 1, 1) else Color3.fromRGB(150, 120, 255),
				ZIndex = 2,
			})
			else nil,
		Studs = if props.studs ~= false and Assets.has(Assets[preset.studs.image])
			then e("ImageLabel", {
				Size = UDim2.new(1, tile * 2, 1, tile * 2),
				Position = pan,
				BackgroundTransparency = 1,
				Image = Assets[preset.studs.image],
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(tile, tile),
				ImageTransparency = if dark then 0.9 else preset.studs.onWhite,
				ZIndex = 3,
			})
			else nil,
	})
end

return Galaxy
