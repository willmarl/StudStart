--[[
	The wheel's numbers (ported from HarvestHex Config/Spin). A free spin every `freeEvery` seconds
	of real server time, plus banked spins (rewards, the Robux packs). Every slice prints its REAL
	chance (paid random items show odds; where Roblox's policy restricts paid random items, the
	packs are hidden and refused).

	A slice: { id, name (about 11 characters: the phone legend), icon (a StudKit icon key or
	"rbxassetid://..."), variant (its colour: neighbours never share a hue; the MEGA PRIZE is the
	one rainbow slice), weight (any scale: shown as a % of the sum), reward (a reward list in the
	core kinds or any installed feature's), rare? (gold text, a big toast) }.
	Pity: the `pity.every`-th spin in a row without the MEGA PRIZE gives it (a safety net against a
	cold streak; with 1 in 100 odds it rarely fires).
]]

local SpinConfig = {}

SpinConfig.freeEvery = 30 * 60
SpinConfig.maxBanked = 999
SpinConfig.spinSeconds = 4.5 -- the wheel's ease-out (StudKit SpinWheel duration)
SpinConfig.rate = 3 -- seconds between spins per player (the server's rate limit)
SpinConfig.pity = { every = 50, segment = "mega" }

-- TODO(agent): this game's prizes (amounts that matter at its economy; a MEGA PRIZE worth chasing)
SpinConfig.segments = {
	{ id = "small", name = "Small Bag", icon = "coin", variant = "gold", weight = 30, reward = { { kind = "currency", amount = 100 } } },
	{ id = "x2", name = "x2 10 min", icon = "x2", variant = "orange", weight = 18, reward = { { kind = "boost", seconds = 10 * 60 } } },
	{ id = "medium", name = "Big Bag", icon = "coin", variant = "cyan", weight = 20, reward = { { kind = "currency", amount = 300 } } },
	{ id = "spin", name = "+1 Spin", icon = "spin", variant = "purple", weight = 12, reward = { { kind = "spins", amount = 1 } } },
	{ id = "x2long", name = "x2 30 min", icon = "boost", variant = "blue", weight = 10, reward = { { kind = "boost", seconds = 30 * 60 } } },
	{ id = "large", name = "Huge Bag", icon = "chest", variant = "pink", weight = 9, reward = { { kind = "currency", amount = 1000 } } },
	{ id = "mega", name = "MEGA PRIZE", icon = "gift", variant = "rainbow", weight = 1, rare = true, reward = { { kind = "currency", amount = 5000 }, { kind = "boost", seconds = 60 * 60 } } },
}

-- The Robux packs (the manifest's products), cheapest first: key -> spins. Cheaper per spin as
-- it grows; the last is the BEST VALUE.
SpinConfig.packs = { { key = "Spins1", spins = 1 }, { key = "Spins3", spins = 3 }, { key = "Spins10", spins = 10, best = true } }

return SpinConfig
