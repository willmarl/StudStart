-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "crates",
	name = "Crates",
	summary = "Bronze / silver / gold pet crates for {{currency}}: one world station per tier, the menu hides while the station opens the crate, then the reveal; x1, x10 and Auto, pity per tier",
	needs = { "pets" },
	settings = {},
	-- the world layout's footprint for the three stations + their pads (shared/CrateConfig's
	-- local offsets; w along X, d along Z, studs): in the rows behind the spawn, first
	world = { { id = "stations", w = 108, d = 48, zone = "front", order = 10 } },
	save = "shared/CrateSave",
	server = "server/CrateService",
	client = "client/CratesClient",
	remotes = { functions = { "OpenCrate" }, events = {} },
	hud = {},
	windows = { crate = "client/CrateWindow" },
	dev = {
		{ label = "Crates: pity 1 to go", action = "cratesPityNear" },
		{ label = "Crates: +1 free of each", action = "cratesFree", value = 1 },
	},
	rewardKinds = { "shared/CrateRewards" },
	products = {},
	analytics = { events = { "CrateOpen", "CratePity" }, sources = {} },
	counters = { writes = { "CratesOpened", "PetsGot" } },
	checks = { "checks/crates" },
	smoke = "smoke",
}
