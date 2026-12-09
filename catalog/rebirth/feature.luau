-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "rebirth",
	name = "Rebirth",
	summary = "Spend {{currency}} to start over for a permanent {{currency}} multiplier (DigPower's ladder and Rebirth window; Skip Rebirth for Robux)",
	needs = {},
	settings = {},
	save = "shared/RebirthSave",
	server = "server/RebirthService",
	client = "client/RebirthClient",
	remotes = { functions = { "Rebirth" }, events = {} },
	hud = {
		{ slot = "nav", id = "rebirth", label = "Rebirth", icon = "rebirth", variant = "pink", window = "rebirth", order = 50, progressAttr = "RebirthProgress" }, -- ("57%", then a green READY)
	},
	windows = { rebirth = "client/RebirthWindow" },
	dev = {
		{ label = "Rebirth: afford next", action = "rebirthAfford" },
		{ label = "Rebirth: +1 now", action = "rebirthNow" },
		{ label = "Rebirth: reset to 0", action = "rebirthReset" },
	},
	products = {
		{ key = "SkipRebirth", name = "Skip Rebirth", price = 49, icon = "rebirth", desc = "Rebirth now, without the {{currency}} cost." },
	},
	analytics = { events = { "Rebirth", "SkipRebirth" }, sources = {} },
	counters = { writes = { "Rebirths" } },
	checks = { "checks/rebirth" },
	smoke = "smoke",
}
