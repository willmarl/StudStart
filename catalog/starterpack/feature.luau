-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "starterpack",
	name = "Starter Pack",
	summary = "A one-time R$ 99 bundle of fixed rewards: a pop-up once a few minutes into the first session, and a Shop card until bought (then hidden)",
	needs = {},
	settings = {},
	save = "shared/StarterSave",
	server = "server/StarterService",
	client = "client/StarterClient",
	remotes = { functions = {}, events = { "StarterOffer" } },
	hud = {},
	windows = { starterpack = "client/StarterWindow" },
	dev = {
		{ label = "Starter: offer now", action = "starterOffer" },
		{ label = "Starter: reset", action = "starterReset" },
	},
	products = {
		{ key = "StarterPack", name = "Starter Pack", price = 99, icon = "gift", desc = "One time only: a big bundle of {{currency}} and a 1 h x2 boost.", shopHideAttr = "StarterBought" }, -- (bought: gone from the Shop)
	},
	analytics = { events = { "StarterOffer" }, sources = { "StarterPack" } },
	counters = {},
	checks = { "checks/starterpack" },
	smoke = "smoke",
}
