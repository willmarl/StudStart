-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "freerewards",
	name = "Free Rewards",
	summary = "A one-time reward for joining the game's Roblox group (Like the Game is only asked, never paid)",
	needs = {},
	-- groupId: the studio's Roblox group (0 = none yet: "Coming soon" live). `lune run add freerewards --set groupId=123`
	settings = { groupId = "0", groupName = "our group" },
	save = "shared/FreeRewardsSave",
	server = "server/FreeRewardsService",
	remotes = { functions = { "FreeRewardsClaim" }, events = {} },
	hud = {
		{ slot = "liveops", id = "freerewards", label = "Free", icon = "gift", window = "freerewards", order = 30, badgeAttr = "FreeRewardsOpen", hideAttr = "FreeRewardsClaimed" },
	},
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
