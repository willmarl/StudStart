-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "spin",
	name = "Spin the Wheel",
	summary = "A prize wheel: a free spin every 30 min, banked spins, odds printed on every slice, a MEGA prize with pity",
	needs = {},
	settings = {},
	save = "shared/SpinSave",
	server = "server/SpinService",
	remotes = { functions = { "SpinNow" }, events = {} },
	hud = {
		{ slot = "liveops", id = "spin", label = "Spin", icon = "spin", window = "spin", order = 20, badgeAttr = "SpinsReady" },
	},
	windows = { spin = "client/SpinWindow" },
	dev = {
		{ label = "Spin: ready", action = "spinReady" },
		{ label = "Spins +5", action = "spins", value = 5 },
		{ label = "Spin: pity next", action = "spinPityNext" },
		{ label = "Paid random: off", action = "paidRandom", value = false },
		{ label = "Paid random: on", action = "paidRandom", value = true },
	},
	rewardKinds = { "shared/SpinRewards" },
	-- spin packs: sold only in the wheel's window (shop = false), and only where Roblox's policy
	-- allows paid random items (PolicyService); the server refuses them elsewhere
	products = {
		{ key = "Spins1", name = "1 Spin", price = 19, icon = "spin", desc = "1 wheel spin, kept for later.", shop = false },
		{ key = "Spins3", name = "3 Spins", price = 49, icon = "spin", desc = "3 wheel spins, kept for later.", shop = false },
		{ key = "Spins10", name = "10 Spins", price = 149, icon = "spin", desc = "10 wheel spins, kept for later.", shop = false },
	},
	analytics = { events = { "SpinUsed" }, sources = { "Spin" } },
	counters = { writes = { "Spins" } },
	checks = { "checks/spin" },
	smoke = "smoke",
}
