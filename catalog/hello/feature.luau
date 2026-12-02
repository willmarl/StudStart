-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "hello",
	name = "Hello",
	summary = "Example feature: a Hello button top right, a Wave that pays {{reward}} {{currency}} once a day, every plug-in point used once",
	needs = {},
	settings = { reward = "25", icon = "star" },
	save = "shared/HelloSave",
	server = "server/HelloService",
	client = "client/HelloClient",
	remotes = { functions = { "HelloWave" }, events = {} },
	hud = {
		{ slot = "liveops", id = "hello", label = "Hello", icon = "{{icon}}", window = "hello", order = 90, badgeAttr = "HelloReady" },
	},
	windows = { hello = "client/HelloWindow" },
	dev = {
		{ label = "Hello: new day", action = "helloNewDay" },
		{ label = "Hello: +5 waves", action = "helloWaves", value = 5 },
	},
	rewardKinds = { "shared/HelloRewards" },
	products = {
		{ key = "HelloWaves", name = "10 Waves", price = 19, icon = "star", desc = "Ten waves, now." },
	},
	analytics = { events = { "HelloWave" }, sources = { "Hello" } },
	counters = { writes = { "Waves" } },
	checks = { "checks/hello" },
	smoke = "smoke",
}
