-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "inventory",
	name = "Inventory",
	summary = "Everything a player owns in one window (items, and pets when `pets` is installed), tabs by kind, reward kind item",
	needs = {},
	settings = {},
	save = "shared/InventorySave",
	server = "server/InventoryService",
	remotes = { functions = {}, events = {} },
	hud = {
		{ slot = "nav", id = "inventory", label = "Items", icon = "inventory", variant = "orange", window = "inventory", order = 45 },
	},
	windows = { inventory = "client/InventoryWindow" },
	dev = {
		{ label = "Items: +3 random", action = "inventoryGive", value = 3 },
		{ label = "Items: clear", action = "inventoryClear" },
	},
	rewardKinds = { "shared/InventoryRewards" },
	analytics = { events = {}, sources = {} },
	counters = {},
	checks = { "checks/inventory" },
	smoke = "smoke",
}
