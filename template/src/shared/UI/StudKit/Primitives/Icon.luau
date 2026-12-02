-- StudKit/Primitives/Icon
-- An image by Assets key ("robux", "coin", "check"...) or rbxassetid. Falls back to a stroked
-- glyph when the asset has not been uploaded, so layouts never show an empty hole.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Assets = require(script.Parent.Parent.Core.Assets)
local Icons = require(script.Parent.Parent.Core.Icons)
local Provider = require(script.Parent.Parent.Core.Provider)

local e = React.createElement

local FALLBACK = {
	robux = "R",
	coin = "$",
	check = "V",
	lock = "L",
	gift = "G",
	star = "*",
	trophy = "T",
	plus = "+",
}

--[[
	props: image (Assets key, Icons key or id), size (number, design px), color (ImageColor3), transparency,
	       outline (Color3: a dark ring + drop behind a flat glyph), outlineWidth,
	       Rotation, Position, AnchorPoint, ZIndex, LayoutOrder, scale (binding/number), Size
	`image` may also be a React element (a Primitives/ModelView render, a game's own glyph):
	it fills the icon's box and receives `tint` (= color) and `transparency`, so silhouettes
	and dimmed art work the same as for images.
]]
local function Icon(props: any)
	local theme = Provider.useTheme()
	local image = props.image
	local size = props.size or 48
	local common: any = {
		Size = props.Size or UDim2.fromOffset(size, size),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		Rotation = props.Rotation,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
	}
	local scale = if props.scale then e("UIScale", { Scale = props.scale }) else nil
	if type(image) == "table" then
		return e("Frame", common, {
			Scale = scale,
			-- host elements ("TextLabel") only get the size; components also get tint/transparency
			Art = React.cloneElement(
				image,
				if type(image.type) == "string"
					then { Size = UDim2.fromScale(1, 1) }
					else { Size = UDim2.fromScale(1, 1), tint = props.color, transparency = props.transparency }
			),
		})
	end
	-- a kit glyph key (Core/Assets), then a cartoon icon key (Core/Icons: "paw", "gem"), then an id
	local id = Assets[image] or Icons[image] or image
	if type(id) == "string" and Assets.has(id) then
		common.Image = id
		common.ImageColor3 = props.color
		common.ImageTransparency = props.transparency
		common.ScaleType = Enum.ScaleType.Fit
		if props.outline then
			-- a flat white glyph (Roblox's Robux icon) gets the text look: a dark ring + drop,
			-- drawn as tinted copies behind it
			local w = props.outlineWidth or math.max(2, math.floor(size * 0.06))
			local ring: any = {}
			for i, o in { { -w, 0 }, { w, 0 }, { 0, -w }, { 0, w }, { 0, w + 2 } } do
				ring["O" .. i] = e("ImageLabel", {
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromOffset(o[1], o[2]),
					BackgroundTransparency = 1,
					Image = id,
					ImageColor3 = props.outline,
					ImageTransparency = props.transparency,
					ScaleType = Enum.ScaleType.Fit,
				})
			end
			return e("Frame", {
				Size = common.Size,
				Position = common.Position,
				AnchorPoint = common.AnchorPoint,
				Rotation = common.Rotation,
				ZIndex = common.ZIndex,
				LayoutOrder = common.LayoutOrder,
				BackgroundTransparency = 1,
			}, {
				Scale = scale,
				Ring = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, ring),
				Face = e("ImageLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = id,
					ImageColor3 = props.color,
					ImageTransparency = props.transparency,
					ScaleType = Enum.ScaleType.Fit,
					ZIndex = 2,
				}),
			})
		end
		return e("ImageLabel", common, { Scale = scale })
	end
	common.Text = FALLBACK[image] or "?"
	common.TextScaled = true
	common.FontFace = theme:font()
	common.TextColor3 = props.color or Color3.new(1, 1, 1)
	return e("TextLabel", common, {
		Scale = scale,
		Stroke = e("UIStroke", { Thickness = 2, Color = Color3.fromRGB(13, 16, 50) }),
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(Icon)
