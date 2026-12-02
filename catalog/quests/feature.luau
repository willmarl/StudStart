-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "quests",
	name = "Quests",
	summary = "Up to 3 daily and 4 weekly quests from the core counters, claimed in a Quests window (Daily / Weekly tabs, an all-dailies bonus)",
	needs = {},
	settings = {},
	save = "shared/QuestSave",
	server = "server/QuestService",
	remotes = { functions = { "GetQuests", "ClaimQuest" }, events = {} },
	hud = {
		{ slot = "liveops", id = "quests", label = "Quests", icon = "quests", window = "quests", order = 40, badgeAttr = "QuestsReady" },
	},
	windows = { quests = "client/QuestsWindow" },
	dev = {
		{ label = "Quests: finish", action = "questsFinish" },
		{ label = "Quests: new", action = "questsReset" },
	},
	analytics = { events = { "QuestClaim", "QuestBonus" }, sources = { "Quest" } },
	counters = { reads = { "*" } },
	checks = { "checks/quests" },
	smoke = "smoke",
}
