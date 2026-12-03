--[[
	The core's Robux items. Features add their own products in their manifest (`products`), so
	this file is only the game-wide ones. Every id is 0 until the item is created on Roblox
	(Open Cloud); with id 0 a live server shows "SOON" and Studio buys it free (a test purchase).
	Items are created OFF SALE, so a real id alone sells nothing: `Store.onSale` below keeps every
	item SOON on live servers (and a free TEST in Studio) until launch.
	Feature product ids go in Config/ProductIds (game-owned), never in a feature's copy.

	Price rules (doctor checks them): every price ends in 9, from R$ 19; the cheapest pack is the
	cheap first buy; a bigger pack is never dearer per unit. Never a paid random item.
]]

local Store = {}

-- The one on-sale switch (the vault's Launch Checklist): false until launch. While false, a live
-- server sells NOTHING, real id or not: every item is SOON (its Roblox item is off sale, so a
-- prompt would fail), and Studio buys it free as a TEST. Like a feature flag that keeps checkout
-- closed while the products already exist. Launch (the owner's yes) PATCHes every pass and
-- product isForSale=true, sets this true, flips tools/checks/onsale's LAUNCHED, runs the checks,
-- rebuilds and republishes.
Store.onSale = false

-- Game passes: key -> { name, price, passId, icon, desc, boost? = { kind, x } (Core/Boosts) }
Store.passes = {
	Coins2 = {
		name = "x2 {{currency}}",
		price = 49,
		passId = 0,
		icon = "x2",
		desc = "Double {{currency}} from everything, forever.",
		boost = { kind = "{{currency}}", x = 2 },
	},
}

-- Currency packs (developer products). `amount` = how much it gives; packs scale with
-- progress in many games: change Store.packAmount, not the table.
Store.packs = {
	{ key = "PackSmall", name = "Pile of {{currency}}", price = 29, productId = 0, icon = "coin", amount = 500 },
	{ key = "PackMedium", name = "Bag of {{currency}}", price = 99, productId = 0, icon = "coin", amount = 2000 },
	{ key = "PackLarge", name = "Vault of {{currency}}", price = 299, productId = 0, icon = "coin", amount = 7500 },
}

-- What a pack gives this player (a hook for progress-scaled packs; d = the save).
function Store.packAmount(pack: any, _d: any): number
	return pack.amount
end

-- The order the Shop shows its sections in.
Store.sections = { "passes", "packs", "products" }

return Store
