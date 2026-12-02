--[[
	The calendar's numbers. A day is a reward list in the core kinds (Shared/Core/RewardMath):
	  { kind = "currency", amount = n }          the soft currency
	  { kind = "boost", seconds = n }            x2 currency for n seconds (boost = "<kind>" for another)
	plus any kind another installed feature registers (spin: { kind = "spins", amount = n }).
	The FIRST reward of a day is its headline: it picks the card's picture and colour. Optional
	fields on a reward: icon (a StudKit icon key or "rbxassetid://..."), variant (the card's colour).

	Robux never buys a random item: a reward that rolls something (an egg, a crate, a spin) gives
	`paidAs` instead when that day is BOUGHT (Skip Day / Unlock All); a free claim still gives it.
	  e.g. { kind = "spins", amount = 1, paidAs = { { kind = "currency", amount = 300 } } }

	Missed days PAUSE the streak (you go on where you left off), they never reset it: the friendlier
	rule for a kids' game played on weekends (HarvestHex's). Ported from HarvestHex Config/Daily.
]]

local DailyConfig = {}

DailyConfig.days = 7

-- TODO(agent): this game's rewards (sizes that matter at its economy; a day-7 prize worth coming back for)
DailyConfig.rewards = {
	{ { kind = "currency", amount = 100 } },
	{ { kind = "boost", seconds = 10 * 60 } },
	{ { kind = "currency", amount = 250 } },
	{ { kind = "currency", amount = 400 } },
	{ { kind = "boost", seconds = 20 * 60 }, { kind = "currency", amount = 200 } },
	{ { kind = "currency", amount = 750 }, { kind = "boost", seconds = 15 * 60 } },
	{ { kind = "currency", amount = 2000 }, { kind = "boost", seconds = 30 * 60 } },
}

-- The FIRST round's day 7 (Rounds == 0), when set: a daily-only exclusive (HarvestHex gave a
-- Golden Goose pet). nil = day 7 is DailyConfig.rewards[7] every round.
-- TODO(agent): an exclusive first-round day 7 (a pet, a trail, a title) from an installed feature's reward kind
DailyConfig.firstDay7 = nil

-- Stickers on a card until it is claimed (the big days).
DailyConfig.stickers = { [6] = "x2!", [7] = "OP!" }

DailyConfig.text = {
	title = "Daily Rewards",
	sub = "Log in every day for big rewards!",
	warn = "Miss a day? Your place is kept!",
}

return DailyConfig
