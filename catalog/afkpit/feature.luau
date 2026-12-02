-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "afkpit",
	name = "AFK Pit",
	summary = "An AFK area of tiered spots: stand on one to earn {{currency}} every second (DigPower's Practice Pit; better spots by rebirths or Robux)",
	needs = {},
	-- origin: "" = the generated world layout's place (the "pit" footprint below); or a hand-picked
	-- centre on the ground ("x, y, z"). rate: {{currency}} a second on a x1 spot
	settings = { origin = "", rate = "1" },
	-- the world layout's footprint (the sand floor 48 x 40 + its rim; the arcade of
	-- minigames sits inside it): a column beside the rows, near the spawn
	world = { { id = "pit", w = 52, d = 44, zone = "left", order = 10 } },
	save = "shared/AfkPitSave",
	server = "server/AfkPitService",
	client = "client/AfkPitClient",
	remotes = { functions = {}, events = { "AfkPitGain" } },
	hud = {},
	windows = {},
	dev = {
		{ label = "AFK Pit: go (spot 1)", action = "afkpitGo", value = 1 },
		{ label = "AFK Pit: go (best spot)", action = "afkpitGo", value = 6 },
		{ label = "AFK Pit: own its passes", action = "afkpitPasses" },
	},
	passes = {
		{ key = "AfkEmerald", name = "Emerald Spot", price = 69, icon = "gem", desc = "Unlock the AFK Pit's Emerald Spot: x9 {{currency}} while you stand on it." },
		{ key = "AfkPrism", name = "Prism Spot", price = 299, icon = "star", desc = "Unlock the AFK Pit's Prism Spot: x36 {{currency}} while you stand on it." },
	},
	analytics = { events = {}, sources = { "AfkPit" } },
	counters = { reads = { "Rebirths" }, writes = { "AfkSeconds", "CurrencyEarned" } },
	checks = { "checks/afkpit" },
	smoke = "smoke",
}
