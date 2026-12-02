-- StudKit/Components/OddsRow
-- The odds strip of an egg / crate / spin: one rarity card per possible drop, left to right
-- from common to rare, each with its chance. The rarest drop with a chance is featured
-- (STYLE 4.2): 1.33x size, overhanging the row, an "OP!" hype badge. Zero-chance entries
-- are left out. Real odds only: Roblox requires showing them for paid random items.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Format = require(script.Parent.Parent.Core.Format)
local ItemCard = require(script.Parent.ItemCard)

local e = React.createElement

--[[
	props:
	  entries      { { name, rarity, chance (percent 0..100), image?, state?, count? } } in order
	  cardSize     Vector2 (default 150 x 184)
	  gap          design px (default theme.space.sm)
	  feature      default true: the rarest entry with a chance gets 1.33x + "OP!"
	  featureBadge Badge props (default { text = "OP!", style = "hype" })
	  Size, Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function OddsRow(props: any)
	local theme = Provider.useTheme()
	local card: Vector2 = props.cardSize or Vector2.new(150, 184)
	local gap = props.gap or theme.space.sm
	local shown = {}
	for _, entry in props.entries or {} do
		if (entry.chance or 0) > 0 then
			table.insert(shown, entry)
		end
	end
	local featured = 0
	if props.feature ~= false then
		local bestRank = -1
		for i, entry in shown do
			local rank = theme:rarityInfo(entry.rarity or "Common").rank
			if rank >= bestRank then
				bestRank, featured = rank, i
			end
		end
	end
	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}),
	}
	for i, entry in shown do
		local big = i == featured and #shown > 1
		local size = if big then Vector2.new(math.floor(card.X * 1.33), math.floor(card.Y * 1.33)) else card
		children["E" .. i] = e(ItemCard, {
			name = entry.name,
			rarity = entry.rarity,
			image = entry.image,
			sub = Format.percent(entry.chance),
			state = entry.state,
			count = entry.count,
			size = size,
			badge = if big then (props.featureBadge or { text = "OP!", style = "hype" }) else nil,
			LayoutOrder = i,
			ZIndex = if big then 2 else 1,
		})
	end
	return e("Frame", {
		Size = props.Size or UDim2.new(1, 0, 0, math.floor(card.Y * 1.33) + 8),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return OddsRow
