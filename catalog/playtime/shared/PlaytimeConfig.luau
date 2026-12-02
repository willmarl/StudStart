--[[
	Playtime gifts' numbers (ported from DigPower's Config/LiveOps.Playtime via HarvestHex's
	Config/LiveOps.gifts). Seven free gifts a UTC day, each unlocked by minutes PLAYED TODAY;
	claimed by hand in the Gifts window; all seven reset at 00:00 UTC. Free items only: no Robux,
	never a paid random item.

	Rewards are reward lists (Shared/Core/RewardMath kinds: currency, boost, counter, plus any kind
	an installed feature registers, e.g. a "spins" or "egg" kind). The biggest gift is the last.
	-- TODO(agent): set the gifts' rewards to this game's economy (a gift should feel worth a
	-- minute or two of play at that point; the 60 MIN one the best of the day). Kinds from other
	-- features (spins, eggs, crates) make the later gifts more exciting than plain currency.
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)

local PlaytimeConfig = {}

local CUR = Game.currency.key

PlaytimeConfig.tick = 5 -- seconds between clock ticks (the server counts play time this often)
PlaytimeConfig.maxTick = 30 -- the most one tick may count: a server hitch never pays a jump

PlaytimeConfig.list = {
	{ minutes = 2, rewards = { { kind = "currency", amount = 50 } } },
	{ minutes = 5, rewards = { { kind = "boost", boost = CUR, seconds = 300 } } },
	{ minutes = 10, rewards = { { kind = "currency", amount = 150 } } },
	{ minutes = 15, rewards = { { kind = "boost", boost = CUR, seconds = 600 } } },
	{ minutes = 25, rewards = { { kind = "currency", amount = 400 } } },
	{ minutes = 40, rewards = { { kind = "currency", amount = 750 }, { kind = "boost", boost = CUR, seconds = 600 } } },
	{ minutes = 60, rewards = { { kind = "currency", amount = 1500 }, { kind = "boost", boost = CUR, seconds = 900 } } },
}

return PlaytimeConfig
