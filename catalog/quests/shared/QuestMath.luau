--[[
	Daily and weekly quests: the pure rules (ported from DigPower's Shared/QuestMath via
	HarvestHex; numbers in shared/QuestConfig, the server in server/QuestService, the window in
	client/QuestsWindow). `lune run check` runs them (checks/quests).

	The save (shared/QuestSave): d.Quests = {
	    Day     the UTC day number the daily set belongs to (0 = none yet)
	    Week    the week number (weeks start Monday 00:00 UTC) of the weekly set
	    Daily   { { Kind, Target, Start, Claimed } }   (up to Periods.Daily.Count)
	    Weekly  { { Kind, Target, Start, Claimed } }
	    Bonus   the "whole daily set" bonus paid today
	    Days    days a daily set was dealt (the PerDay unit's average divides by it)
	  }
	  Kind = a QuestConfig kind id, Target the amount to gain, Start the counter's value when the
	  quest was given out (the snapshot), Claimed its reward paid.

	Periods (real server time, os.time(), UTC):
	  day(now)      floor(now / 86400)
	  week(now)     Monday-start weeks: 1970-01-01 was a Thursday, so week = (day + 3) // 7
	  endsAt(p, n)  when period p's number n ends (the window's countdown)

	Picking (deterministic): seed = UserId + the period's number (+ a salt per period), a 32-bit
	hash and an xorshift stream (no Random, so Lune runs the same picks); kinds are drawn by weight
	without replacement among the eligible ones, so a set never repeats a kind.

	Progress: stats(d) = the save's counters (d.Counters; a missing one is 0). progress =
	stats[kind.Stat] - Start, clamped 0..Target; done when it reaches Target.

	  context(d), eligible(kind, p, ctx), target(kind, p, ctx), pick(userId, p, n, ctx)
	  due(q, now), refresh(q, userId, now, ctxFn, stats) -> periods dealt
	  progress(quest, stats) -> (value, done), ready(q, stats), claim(q, p, index, stats)
	  text(kind, target), label(kind, value, target), clean(v) (the save field's repair)
]]

local QuestConfig = require(script.Parent.QuestConfig)
local Features = require(script.Parent.Parent.Parent.Core.Features)
local Format = require(script.Parent.Parent.Parent.UI.StudKit.Core.Format)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local QuestMath = {}

QuestMath.Config = QuestConfig
QuestMath.Key = "Quests" -- the save field
QuestMath.Attribute = "QuestsReady" -- the HUD badge: quests done and not claimed
QuestMath.Tolerance = 1e-9

local DAY = 86400
local TWO32 = 4294967296

local function num(value: any): number?
	local n = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return n
end

-- 2 significant figures (a round target: 1,900 not 1,873)
function QuestMath.nice(n: number): number
	if n < 100 then
		return math.max(1, math.floor(n + 0.5))
	end
	local p = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / p + 0.5) * p
end

-- Periods -------------------------------------------------------------------------

function QuestMath.day(now: number): number
	return math.floor(now / DAY)
end

function QuestMath.week(now: number): number
	return math.floor((QuestMath.day(now) + 3) / 7)
end

function QuestMath.number(period: string, now: number): number
	return if period == "Weekly" then QuestMath.week(now) else QuestMath.day(now)
end

-- When period `period`'s number `n` ends (the next one starts).
function QuestMath.endsAt(period: string, n: number): number
	if period == "Weekly" then
		return ((n + 1) * 7 - 3) * DAY
	end
	return (n + 1) * DAY
end

local NUMBER_FIELD = { Daily = "Day", Weekly = "Week" }

-- The seeded stream ---------------------------------------------------------------

-- a * b mod 2^32 for 32-bit unsigned a, b (exact in doubles: each partial product < 2^48)
local function mul32(a: number, b: number): number
	local lo = a * (b % 65536)
	local hi = (a * math.floor(b / 65536)) % 65536
	return (lo + hi * 65536) % TWO32
end

local function mix(h: number, v: number): number
	return mul32(bit32.bxor(h, v % TWO32), 16777619) -- (FNV-1a's prime)
end

-- A stream of numbers in [0, 1), the same for the same userId, period and number.
function QuestMath.stream(userId: number, period: string, n: number): () -> number
	local id = math.abs(math.floor(tonumber(userId) or 0))
	local p = QuestConfig.Periods[period]
	local h = 2166136261
	h = mix(h, id % TWO32)
	h = mix(h, math.floor(id / TWO32) % TWO32)
	h = mix(h, math.abs(math.floor(n)) % TWO32)
	h = mix(h, p and p.Salt or 0)
	-- (a few rounds of avalanche, so neighbouring days don't start alike)
	h = mul32(bit32.bxor(h, bit32.rshift(h, 16)), 0x85EBCA6B)
	h = mul32(bit32.bxor(h, bit32.rshift(h, 13)), 0xC2B2AE35)
	h = bit32.bxor(h, bit32.rshift(h, 16))
	local x = if h == 0 then 0x9E3779B9 else h
	return function(): number
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
		return x / TWO32
	end
end

-- Counters ------------------------------------------------------------------------

-- Every counter a quest can watch: the save's core counters (a missing one is 0).
function QuestMath.stats(d: any): { [string]: number }
	local out = {}
	local c = if type(d) == "table" and type(d.Counters) == "table" then d.Counters else {}
	for k, v in c do
		if type(k) == "string" then
			out[k] = math.max(0, num(v) or 0)
		end
	end
	return out
end

-- Scaling -------------------------------------------------------------------------

-- Your average per quest day of a counter (the fallback until Fallback.After days), clamped.
function QuestMath.perDay(stat: string, stats: { [string]: number }, days: number): number
	local fb = QuestConfig.Fallback
	local r = fb[stat]
	if type(r) ~= "table" then
		return 1
	end
	local avg = if days >= fb.After then (stats[stat] or 0) / days else r.PerDay
	return math.clamp(avg, r.Min, r.Max)
end

-- What the targets scale by, at assignment.
function QuestMath.context(d: any): any
	local stats = QuestMath.stats(d)
	local q = if type(d) == "table" and type(d[QuestMath.Key]) == "table" then d[QuestMath.Key] else {}
	local days = math.max(0, math.floor(num(q.Days) or 0))
	local per = {}
	for stat, r in QuestConfig.Fallback do
		if type(r) == "table" then
			per[stat] = QuestMath.perDay(stat, stats, days)
		end
	end
	return { Stats = stats, PerDay = per, Days = days }
end

local function rule(kindId: string, period: string): (any, any)
	local kind = QuestConfig.ById[kindId]
	return kind, kind and kind[period]
end

function QuestMath.eligible(kindId: string, period: string, ctx: any): boolean
	local kind, r = rule(kindId, period)
	if not kind or not r or kind.Enabled == false then
		return false
	end
	if kind.Feature and not Features.has(kind.Feature) then
		return false -- (that feature's counter never moves in this game)
	end
	if r.Need and ((ctx.Stats or {})[kind.Stat] or 0) < r.Need then
		return false
	end
	return true
end

function QuestMath.target(kindId: string, period: string, ctx: any): number
	local kind, r = rule(kindId, period)
	if not kind or not r then
		return 1
	end
	local raw
	if kind.Unit == "PerDay" then
		raw = (r.Share or 1) * ((ctx.PerDay or {})[kind.Stat] or 1)
	elseif kind.Unit == "Minutes" then
		return (r.Minutes or 1) * 60 -- (shown in minutes; the counter is seconds)
	else
		raw = r.Count or 1
	end
	raw = math.max(raw, r.Min or 1)
	return math.max(1, QuestMath.nice(raw))
end

-- Picking -------------------------------------------------------------------------

-- The kind ids of `period`'s set number `n` for this player (by weight, no repeats).
function QuestMath.pick(userId: number, period: string, n: number, ctx: any): { string }
	local count = QuestConfig.Periods[period] and QuestConfig.Periods[period].Count or 0
	local pool = {}
	for _, kind in QuestConfig.Kinds do
		if QuestMath.eligible(kind.Id, period, ctx) and (kind.Weight or 0) > 0 then
			table.insert(pool, kind)
		end
	end
	local rng = QuestMath.stream(userId, period, n)
	local out = {}
	while #out < count and #pool > 0 do
		local total = 0
		for _, kind in pool do
			total += kind.Weight
		end
		local roll = rng() * total
		local at = #pool
		for i, kind in pool do
			roll -= kind.Weight
			if roll < 0 then
				at = i
				break
			end
		end
		table.insert(out, pool[at].Id)
		table.remove(pool, at)
	end
	return out
end

-- A fresh set for `period` number n: the targets and the snapshots taken now.
function QuestMath.assign(userId: number, period: string, n: number, ctx: any, stats: { [string]: number }): { any }
	local list = {}
	for _, id in QuestMath.pick(userId, period, n, ctx) do
		local kind = QuestConfig.ById[id]
		table.insert(list, { Kind = id, Target = QuestMath.target(id, period, ctx), Start = stats[kind.Stat] or 0, Claimed = false })
	end
	return list
end

-- Does any period need a new set (rolled over, or never had one)?
function QuestMath.due(q: any, now: number): boolean
	if type(q) ~= "table" then
		return true
	end
	for _, period in QuestConfig.PeriodOrder do
		if q[NUMBER_FIELD[period]] ~= QuestMath.number(period, now) then
			return true
		end
	end
	return false
end

--[[
	A new set for every period that rolled over (or never had one). `ctxFn()` gives the context
	(only called when a set is made). Returns the periods that got a new set ({} when none did).
	A new daily set counts a quest day (q.Days: the PerDay unit's average).
]]
function QuestMath.refresh(q: any, userId: number, now: number, ctxFn: () -> any, stats: { [string]: number }): { string }
	local changed = {}
	local ctx = nil
	for _, period in QuestConfig.PeriodOrder do
		local field = NUMBER_FIELD[period]
		local n = QuestMath.number(period, now)
		if q[field] ~= n then
			ctx = ctx or ctxFn()
			q[field] = n
			q[period] = QuestMath.assign(userId, period, n, ctx, stats)
			if period == "Daily" then
				q.Bonus = false
				q.Days = (q.Days or 0) + 1
			end
			table.insert(changed, period)
		end
	end
	return changed
end

-- Progress ------------------------------------------------------------------------

-- (value, done): the counter's growth since the snapshot, clamped 0..Target.
function QuestMath.progress(quest: any, stats: { [string]: number }): (number, boolean)
	local kind = QuestConfig.ById[quest.Kind]
	if not kind then
		return 0, false
	end
	local now = stats[kind.Stat] or 0
	local grown = math.max(0, now - (quest.Start or 0))
	local target = quest.Target or 1
	local done = grown >= target * (1 - QuestMath.Tolerance)
	return (if done then target else math.min(grown, target)), done
end

-- Quests done and not claimed yet, in both periods.
function QuestMath.ready(q: any, stats: { [string]: number }): number
	local n = 0
	for _, period in QuestConfig.PeriodOrder do
		for _, quest in (if type(q) == "table" then q[period] else nil) or {} do
			local _, done = QuestMath.progress(quest, stats)
			if done and not quest.Claimed then
				n += 1
			end
		end
	end
	return n
end

-- The "Quest complete!" toast: more quests are done-and-unclaimed than at the last look. `before`
-- nil = the first look since the player joined (no toast: the badge already shows them).
QuestMath.Notice = "Quest complete!" -- (fixed text: Roblox translates it by itself; no emoji)
function QuestMath.newlyDone(before: number?, after: number): boolean
	return before ~= nil and after > before
end

function QuestMath.claimedCount(list: { any }?): number
	local n = 0
	for _, quest in list or {} do
		if quest.Claimed then
			n += 1
		end
	end
	return n
end

QuestMath.ClaimReasons = {
	bad = "Bad request",
	claimed = "Already claimed",
	notdone = "Not finished yet",
}

--[[
	The ClaimQuest rule (a public endpoint): period "Daily" | "Weekly", index a whole number
	1..#set. Only a finished, unclaimed quest; marks it claimed. Returns ok, a reason code or the
	quest, and (Daily) whether this claim finished the whole set so the bonus is due now.
]]
function QuestMath.claim(q: any, period: unknown, index: unknown, stats: { [string]: number }): (boolean, any, boolean)
	if type(period) ~= "string" or not QuestConfig.Periods[period] then
		return false, "bad", false
	end
	local list = q[period]
	if type(index) ~= "number" or index ~= index or index % 1 ~= 0 or type(list) ~= "table" or index < 1 or index > #list then
		return false, "bad", false
	end
	local quest = list[index]
	if quest.Claimed then
		return false, "claimed", false
	end
	local _, done = QuestMath.progress(quest, stats)
	if not done then
		return false, "notdone", false
	end
	quest.Claimed = true
	local bonus = false
	if period == "Daily" and not q.Bonus and #list > 0 and QuestMath.claimedCount(list) == #list then
		q.Bonus = true
		bonus = true
	end
	return true, quest, bonus
end

-- What the n-th quest of a period pays.
function QuestMath.rewards(period: string, index: number): { any }
	local list = QuestConfig.Rewards[period]
	return list and list[index] or {}
end

-- Words ----------------------------------------------------------------------------

local function amount(kind: any, n: number): string
	if kind and kind.Short then
		return Format.short(n)
	end
	return Format.commas(n)
end

-- "Step on the plate 40 times" (keyed sentences, shared/Text: the client makes its own words
-- from Kind / Target, in its player's language; the server's are English)
function QuestMath.text(kindId: string, target: number): string
	local kind = QuestConfig.ById[kindId]
	if not kind then
		return `{kindId} {target}`
	end
	if kind.Unit == "Minutes" then
		local minutes = math.floor(target / 60 + 0.5)
		return if minutes == 1 then "Play for 1 minute" else Loc.t("quests.play", { tostring(minutes) })
	end
	if target == 1 and kind.One then
		return kind.One
	end
	local n = amount(kind, target)
	if type(kind.Text) == "function" then
		return kind.Text(n) -- (a keyed sentence: shared/Text)
	end
	return `{kindId} {n}`
end

-- The bar's label: "12 / 40" ("7 / 15 min" for play time).
function QuestMath.label(kindId: string, value: number, target: number): string
	local kind = QuestConfig.ById[kindId]
	if kind and kind.Unit == "Minutes" then
		return Loc.t("quests.minutesOf", { tostring(math.floor(value / 60)), tostring(math.floor(target / 60 + 0.5)) })
	end
	return `{amount(kind, math.floor(value))} / {amount(kind, target)}`
end

-- The save ------------------------------------------------------------------------

function QuestMath.empty(): any
	return { Day = 0, Week = 0, Daily = {}, Weekly = {}, Bonus = false, Days = 0 }
end

local function cleanList(list: any, period: string): { any }?
	if type(list) ~= "table" then
		return nil
	end
	local max = QuestConfig.Periods[period].Count
	if #list > max then
		return nil
	end
	local out, seen = {}, {}
	for i = 1, #list do
		local quest = list[i]
		if type(quest) ~= "table" or type(quest.Kind) ~= "string" or not QuestConfig.ById[quest.Kind] or seen[quest.Kind] then
			return nil
		end
		local target, start = num(quest.Target), num(quest.Start)
		if not target or target <= 0 or not start then -- (Start may be under 0: the dev "finish")
			return nil
		end
		seen[quest.Kind] = true
		out[i] = { Kind = quest.Kind, Target = target, Start = start, Claimed = quest.Claimed == true }
	end
	return out
end

-- The save field's repair (old saves: none yet, so the next refresh deals a set). A broken
-- period is dropped (its number back to 0): a new set comes at the next refresh.
function QuestMath.clean(v: any): any
	local old = if type(v) == "table" then v else {}
	local q = QuestMath.empty()
	q.Bonus = old.Bonus == true
	q.Days = math.max(0, math.floor(num(old.Days) or 0))
	for _, period in QuestConfig.PeriodOrder do
		local field = NUMBER_FIELD[period]
		local n = num(old[field])
		local list = cleanList(old[period], period)
		if n and n >= 0 and n % 1 == 0 and list then
			q[field] = n
			q[period] = list
		end
	end
	if q.Day == 0 then
		q.Bonus = false
	end
	return q
end

return QuestMath
