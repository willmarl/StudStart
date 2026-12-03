-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "freerewards",
	name = "Free Rewards",
	summary = "A one-time reward for joining the game's Roblox group (Like the Game is only asked, never paid): a blue-and-gold treasure chest station in the world whose plate opens the window",
	needs = {},
	-- groupId: the studio's Roblox group (0 = none yet: "Coming soon" live). `lune run add freerewards --set groupId=123`
	settings = { groupId = "0", groupName = "our group" },
	save = "shared/FreeRewardsSave",
	-- the world layout's footprint for the station (shared/FreeStation: the chest on its plinth
	-- and the plate in front; FreeStation.FOOTPRINT must match): in the first row behind the
	-- spawn, after the crates (the live-ops props form one attractions row)
	world = { { id = "station", w = 16, d = 24, zone = "front", order = 20 } },
	server = "server/FreeRewardsService",
	client = "client/FreeRewardsClient",
	remotes = { functions = { "FreeRewardsClaim" }, events = {} },
	-- (no HUD entry: the window opens from the station's plate in the world)
	hud = {},
	windows = { freerewards = "client/FreeRewardsWindow" },
	dev = {
		{ label = "Group: member", action = "group", value = true },
		{ label = "Group: not", action = "group", value = false },
		{ label = "Free rewards: reset", action = "freeRewardsReset" },
	},
	analytics = { events = { "FreeRewardsClaim" }, sources = { "FreeRewards" } },
	counters = {},
	checks = { "checks/freerewards" },
	smoke = "smoke",
}
