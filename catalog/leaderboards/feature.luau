-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "leaderboards",
	name = "Leaderboards",
	summary = "Global all-time boards on posts in the world (OrderedDataStore): a scrolling top 50, your own rank under it, the owner kept off",
	needs = {},
	settings = {},
	-- the world layout's footprint for the posts (up to 3, 16 studs apart): a row behind the crates
	world = { { id = "posts", w = 52, d = 10, zone = "back", order = 10 } },
	server = "server/BoardService",
	client = "client/BoardClient",
	remotes = { functions = {}, events = {} },
	hud = {},
	windows = {},
	dev = {
		{ label = "Boards: mock rows", action = "boardsMock", value = true },
		{ label = "Boards: real rows", action = "boardsMock", value = false },
		{ label = "Boards: read now", action = "boardsRefresh" },
	},
	analytics = { events = {}, sources = {} },
	counters = { reads = { "CurrencyEarned", "PlateSteps" } },
	checks = { "checks/leaderboards" },
	smoke = "smoke",
}
