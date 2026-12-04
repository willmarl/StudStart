--[[
	Daily and weekly quests' numbers (ported from DigPower's Config/Quests via HarvestHex). Rules
	in shared/QuestMath, the server in server/QuestService, the window in client/QuestsWindow.

	Periods (UTC, real server time):
	  Daily    up to 3 quests a UTC day (a new set at 00:00 UTC)
	  Weekly   up to 4 quests a week (a new set Monday 00:00 UTC)
	A set is picked from Kinds below by weight, among the kinds open to you (QuestMath.eligible),
	deterministic per player and period (seed = UserId + the day / week number), never two of one
	kind in a set. Fewer kinds open than the count = a smaller set. Unclaimed quests go with
	their period.

	Every quest is the GROWTH of one core counter (d.Counters, Server/Core/Counters) since the
	quest was given out: a snapshot when it's dealt, progress = now - snapshot. So a quest about
	anything is one counter key: the game's loop (or any feature) does Counters.add(player, key)
	and a kind here names that key. No other code needs a hook.

	A kind: { Id (saved), Stat (the counter key), Icon (a StudKit icon), Weight, Unit, Text
	(function(n) -> the sentence, n = the target already formatted: a keyed sentence in
	shared/Text, docs/localization.md), One (the fixed text when the target is 1), Short (big
	numbers as 1.2K),
	Feature (only when that feature is installed), Daily = { ... }, Weekly = { ... } }.
	Units, each in the period's table:
	  PerDay    Share x your own average per day of that counter (once you've had quests on
	            Fallback.After days; until then Fallback[Stat]), at least Min
	  Minutes   plain minutes (the counter is seconds)
	  Count     a plain count
	Eligible: Need = the counter is at least this already (you've done it once).

	Rewards: one list per slot (the n-th quest of a set pays Rewards[period][n]); claiming the
	whole daily set also pays DailyBonus with the last claim. Free only: no Robux in quests.
	-- TODO(agent): add this game's own quest kinds (one per counter its loop writes: "Defeat
	-- {n} foes", "Collect {n} gems"...: each Text a key in shared/Text) and drop Plate / Earn
	-- (and their keys) once the Foo plate is gone; set the rewards to this economy.
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local QuestConfig = {}

local MIN = 60
local CUR = Game.currency.key

QuestConfig.Periods = {
	Daily = { Count = 3, Salt = 1 },
	Weekly = { Count = 4, Salt = 2 },
}
QuestConfig.PeriodOrder = { "Daily", "Weekly" }

-- The pool. A list (not a map) so the pick is the same on every server; Id is saved.
QuestConfig.Kinds = {
	-- the core's Foo loop (template/src/game: PlateSteps, CurrencyEarned)
	{ Id = "Plate", Stat = "PlateSteps", Icon = "star", Weight = 3, Unit = "PerDay", Text = function(n) return Loc.t("quests.plate", { n = n }) end, One = "Step on the plate", Daily = { Share = 0.6, Min = 20 }, Weekly = { Share = 3, Min = 150 } },
	{ Id = "Earn", Stat = "CurrencyEarned", Icon = Game.currency.icon, Weight = 3, Unit = "PerDay", Text = function(n) return Loc.t("quests.earn", { n = n, currency = Game.currency.name }) end, Short = true, Daily = { Share = 0.6, Min = 50 }, Weekly = { Share = 3, Min = 400 } },
	-- other catalog features' counters (used only when that feature is installed)
	{ Id = "Play", Stat = "PlaySeconds", Feature = "playtime", Icon = "timer", Weight = 2, Unit = "Minutes", Daily = { Minutes = 15 }, Weekly = { Minutes = 90 } },
	{ Id = "Spins", Stat = "SpinsSpun", Feature = "spin", Icon = "spin", Weight = 2, Unit = "Count", Text = function(n) return Loc.t("quests.spins", { n = n }) end, One = "Spin the wheel", Daily = { Count = 1 }, Weekly = { Count = 5 } },
	{ Id = "Crates", Stat = "CratesOpened", Feature = "crates", Icon = "chest", Weight = 2, Unit = "Count", Text = function(n) return Loc.t("quests.crates", { n = n }) end, One = "Open a crate", Daily = { Count = 3 }, Weekly = { Count = 20 } },
	{ Id = "Rebirths", Stat = "Rebirths", Feature = "rebirth", Icon = "rebirth", Weight = 1, Unit = "Count", Text = function(n) return Loc.t("quests.rebirths", { n = n }) end, One = "Rebirth", Daily = { Count = 1, Need = 1 }, Weekly = { Count = 3, Need = 1 } },
}

QuestConfig.ById = {}
for _, kind in QuestConfig.Kinds do
	QuestConfig.ById[kind.Id] = kind
end

-- The PerDay unit: your own average per quest day once you've had After days of quests
-- (clamped to the stat's Min..Max), the fallback before that (a fresh player's first days).
QuestConfig.Fallback = {
	After = 3,
	PlateSteps = { PerDay = 40, Min = 10, Max = 100000 },
	CurrencyEarned = { PerDay = 150, Min = 30, Max = 1e12 },
}

-- Per slot: the n-th quest of a set pays Rewards[period][n] (Shared/Core/RewardMath kinds).
QuestConfig.Rewards = {
	Daily = {
		{ { kind = "currency", amount = 100 } },
		{ { kind = "currency", amount = 150 } },
		{ { kind = "boost", boost = CUR, seconds = 10 * MIN } },
	},
	Weekly = {
		{ { kind = "currency", amount = 500 } },
		{ { kind = "currency", amount = 750 } },
		{ { kind = "boost", boost = CUR, seconds = 30 * MIN } },
		{ { kind = "currency", amount = 1500 }, { kind = "boost", boost = CUR, seconds = 15 * MIN } },
	},
}

-- The whole daily set claimed: paid with the last claim.
QuestConfig.DailyBonus = { { kind = "currency", amount = 250 }, { kind = "boost", boost = CUR, seconds = 10 * MIN } }

-- GetQuests: at most one call per this many seconds per player (the window polls every 5 s).
QuestConfig.GetEvery = 0.5
-- The QuestsReady attribute (the HUD badge) and the period rollover are refreshed this often.
QuestConfig.TickSeconds = 5

return QuestConfig
