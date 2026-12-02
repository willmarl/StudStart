--[[
	A pet's card art: its 3D model in a StudKit ModelView (no screenshots or uploads; always the
	real model, a detailed image rather than a flat glyph). Pass the element anywhere StudKit
	takes an `image` (ItemCell, ItemCard, OddsRow entries).

	  PetArt.image(kind, props?) -> element   props: yaw, pitch, spin, fill, Size, ZIndex

	One builder function per kind, kept: ModelView rebuilds its model when `model` changes, and a
	new inline function every render would rebuild every card on every save push.
]]

local StudKit = script.Parent.Parent.Parent.UI.StudKit
local React = require(StudKit.Packages).React
local ModelView = require(StudKit.Primitives.ModelView)
local PetBuilder = require(script.Parent.PetBuilder)

local PetArt = {}

local makers: { [string]: () -> Model } = {}

local function maker(kind: string): () -> Model
	local fn = makers[kind]
	if not fn then
		fn = function()
			return PetBuilder.build(kind)
		end
		makers[kind] = fn
	end
	return fn
end

function PetArt.image(kind: string, props: any?): any
	local p = props or {}
	return React.createElement(ModelView, {
		model = maker(kind),
		yaw = p.yaw or 30,
		pitch = p.pitch or 14,
		fill = p.fill or 0.92,
		spin = p.spin,
		Size = p.Size or UDim2.fromScale(1, 1),
		ZIndex = p.ZIndex,
	})
end

return PetArt
