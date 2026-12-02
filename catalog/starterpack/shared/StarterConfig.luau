--[[
	The Starter Pack (ported from HarvestHex's pricing pass, Config/Store.starter): ONE purchase
	ever, a bundle of fixed rewards for R$ 99, offered by a one-time pop-up after a few minutes of
	the player's first session and sold in the Shop until bought. Never a random item (no paid
	random: vault Monetization rules), so every line is a fixed reward.

	The pop-up's "worth" is honest: StarterMath.worth prices only the currency lines, at the Shop's
	BEST per-unit pack rate (what that currency really costs in packs); a line with no price (a
	timed x2) adds nothing. "3x VALUE" shows only when that true worth is at least 3x the price.
	-- TODO(agent): this game's starter contents (aim for a worth of 3x the price at the best pack
	-- rate; add a feature's fixed kinds: a pet, a crate of a known tier, a cosmetic) and its art.
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)

local StarterConfig = {}

StarterConfig.key = "StarterPack" -- the product key (manifest `products`; its id in Config/ProductIds)
StarterConfig.name = "Starter Pack"
StarterConfig.price = 99 -- (the manifest's price must match: checks/starterpack)
StarterConfig.icon = "gift" -- (a detailed StudKit icon or an uploaded art id: no flat images)
StarterConfig.offerAfter = 180 -- seconds into a session before the one-time pop-up
StarterConfig.contents = {
	{ kind = "currency", amount = 25000 },
	{ kind = "boost", boost = Game.currency.key, seconds = 3600 },
}

return StarterConfig
