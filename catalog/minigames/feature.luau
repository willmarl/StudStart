-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "minigames",
	name = "Mini Games",
	summary = "Three 2D arcade games at the AFK Pit (a runner, a flappy flyer and a catcher, reskinned to the game's theme in shared/MinigameSkin): rewards in {{currency}} and a global Top 10 per game",
	needs = { "afkpit" },
	settings = {},
	save = "shared/MinigameSave",
	skin = "shared/MinigameSkin", -- the look every game reskins (the doctor warns until themed = true)
	server = "server/MinigameService",
	client = "client/MinigamesClient",
	remotes = { functions = { "StartMinigame", "FinishMinigame", "GetMinigames", "GetMinigameTop", "MinigameRig" }, events = {} },
	hud = {},
	windows = { minigames = "client/MinigamesWindow" },
	dev = {
		{ label = "Mini Games: go to the arcade", action = "minigamesGo" },
		{ label = "Mini Games: use up today", action = "minigamesCap" },
		{ label = "Mini Games: new day", action = "minigamesNewDay" },
		{ label = "Mini Games: a 60-point run", action = "minigamesRun", value = "SpikeDash:60" },
	},
	analytics = { events = { "MinigameStart", "MinigameEnd" }, sources = { "Minigame" } },
	counters = { writes = { "MinigameRuns" } },
	checks = { "checks/minigames" },
	smoke = "smoke",
}
