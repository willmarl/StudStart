-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "playtime",
	name = "Playtime Gifts",
	summary = "7 free gifts a UTC day for minutes played today (2-60 MIN), a Gifts button top right, a 4 + 3 card window",
	needs = {},
	settings = {},
	save = "shared/PlaytimeSave",
	server = "server/PlaytimeService",
	remotes = { functions = { "GetPlaytime", "ClaimPlaytime" }, events = {} },
	hud = {
		{ slot = "liveops", id = "playtime", label = "Gifts", icon = "gift", window = "playtime", order = 20, badgeAttr = "GiftsReady", hideAttr = "GiftsDone", countdownAttr = "GiftsNextAt" }, -- (nothing ready: the next gift's countdown pill)
	},
	windows = { playtime = "client/PlaytimeWindow" },
	dev = {
		{ label = "Gifts: +5 min", action = "playtimeAdd", value = 5 },
		{ label = "Gifts: reset today", action = "playtimeReset" },
	},
	analytics = { events = { "PlaytimeClaim" }, sources = { "Playtime" } },
	counters = { writes = { "PlaySeconds" } },
	checks = { "checks/playtime" },
	smoke = "smoke",
}
