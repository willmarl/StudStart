-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "daily",
	name = "Daily Rewards",
	summary = "A 7-day login calendar (a missed day pauses, never resets) with Skip Day (R$ 29) and Unlock All (R$ 99)",
	needs = {},
	settings = {},
	save = "shared/DailySave",
	server = "server/DailyService",
	remotes = { functions = { "DailyClaim" }, events = { "DailyBought" } },
	hud = {
		{ slot = "liveops", id = "daily", label = "Daily", icon = "daily", window = "daily", order = 10, badgeAttr = "DailyReady" },
	},
	windows = { daily = "client/DailyWindow" },
	dev = {
		{ label = "Daily: next day", action = "dailyNext" },
		{ label = "Daily: reset", action = "dailyReset" },
	},
	-- sold only in the calendar (shop = false): the bar under the cards
	products = {
		{ key = "DailySkip", name = "Skip Day", price = 29, icon = "daily", desc = "The next day of the calendar, now.", shop = false },
		{ key = "DailyUnlockAll", name = "Unlock All", price = 99, icon = "daily", desc = "Every day left this round, now.", shop = false },
	},
	analytics = { events = { "DailyClaim", "DailySkip", "DailyUnlockAll" }, sources = { "Daily" } },
	counters = { writes = { "DailyClaims" } },
	checks = { "checks/daily" },
	smoke = "smoke",
}
