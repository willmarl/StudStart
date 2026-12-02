-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "friendboost",
	name = "Friend Boost",
	summary = "+10% {{currency}} for each Roblox friend in your server (up to 5), with an Invite button",
	needs = {},
	settings = { per = "0.10", max = "5" },
	server = "server/FriendBoostService",
	client = "client/FriendBoostClient",
	remotes = { functions = {}, events = {} },
	hud = {
		{ slot = "liveops", id = "friends", label = "Friends", icon = "friends", window = "friendboost", order = 50, badgeAttr = "Friends" },
	},
	windows = { friendboost = "client/FriendBoostWindow" },
	dev = {
		{ label = "Friends: 2", action = "friends", value = 2 },
		{ label = "Friends: real", action = "friends", value = -1 },
	},
	analytics = { events = {}, sources = {} },
	counters = {},
	checks = { "checks/friendboost" },
	smoke = "smoke",
}
