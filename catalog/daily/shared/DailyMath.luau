--[[
	The calendar's rules, PURE (the server, the window and the checks share them; ported from
	HarvestHex Shared/LiveMath + StoreMath.dailyBar). Every function takes `now` (os.time() on the
	server, workspace:GetServerTimeNow() on the client: both UTC seconds).

	Save d.Daily = { Day, Last, Rounds } (Shared/Features/daily/DailySave). One claim per UTC day:
	ready once today > Last. A missed day PAUSES the streak (the next claim is still Day % 7 + 1).
	A Last more than a day in the future (a clock that ran ahead) never locks anyone out.

	  status(daily, now) -> { ready, day, next, round }
	  rewards(day, rounds) -> the reward list that calendar day gives (round 1's day 7: firstDay7)
	  claim(daily, now) -> (day?, rewards?)            mutates; nil when it isn't time yet
	  view(daily, now) -> { round, today, claimed = { [day] = true }, ready, next, day }
	The Robux bar (products DailySkip / DailyUnlockAll; both only move the calendar FORWARD
	inside today: Last stays today, so tomorrow's free claim goes on from the new day):
	  offer(daily, now) -> { Ready, Day, CanSkip, SkipDay, UnlockDays, UnlockPaid, CanUnlock }
	  canBuy(daily, key, now) -> (ok, why?)   why "claimfirst" | "roundlocked"
	  skip(daily, now), unlockAll(daily, now) -> { { Day, Rewards, Free? } }   (mutate; a receipt
	      that finds today's free claim open claims it first and still pays: never Robux for nothing;
	      an Unlock All that finds the round complete pays the whole next round)
	  paid(rewards) -> what a BOUGHT day gives: a reward with `paidAs` gives that instead (Robux
	      never rolls anything random)
	  merge(bundles) -> one list: the same kind (and boost / key) adds up
	  grant(daily, key, now) -> { rewards (merged, paid), days, paid, free }   a receipt, in one go
	  title(days) -> "Day 4 unlocked!" | "Days 4-7 unlocked!"   the receipt popup's title (client:
	      the server sends the days and the rewards, the window words them: shared/Text)
	  bar(d, now, items, studio, onSale) -> { skip, unlock, ready, roundDone, offer }   the window's
	      bar; items = { [key] = StoreMath item }, onSale = StoreMath.onSale(). StoreMath.live's rule:
	      only a real id with the store on sale sells live; else SOON live, TEST in Studio
]]

local Config = require(script.Parent.DailyConfig)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local DailyMath = {}

local DAY = 86400
DailyMath.DAY = DAY
DailyMath.days = Config.days

DailyMath.reasons = {
	claimfirst = "Claim today's reward first!",
	roundlocked = "All claimed: new round tomorrow",
	soon = "Coming soon!",
	unknown = "Not for sale",
}

local function int(v: any, default: number): number
	local n = tonumber(v)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return default
	end
	return math.floor(n)
end

function DailyMath.utcDay(now: number): number
	return math.floor(int(now, 0) / DAY)
end

function DailyMath.status(daily: any, now: number): { ready: boolean, day: number, next: number, round: number }
	local d = if type(daily) == "table" then daily else {}
	local n = DailyMath.days
	local claimed = math.clamp(int(d.Day, 0), 0, n)
	local last = math.max(0, int(d.Last, 0))
	local rounds = math.max(0, int(d.Rounds, 0))
	local today = DailyMath.utcDay(now)
	return {
		ready = today > last or last > today + 1,
		day = claimed % n + 1,
		next = (today + 1) * DAY,
		round = rounds + 1,
	}
end

function DailyMath.rewards(day: number, rounds: number?): { any }
	if day == DailyMath.days and math.max(0, int(rounds, 0)) <= 0 and Config.firstDay7 then
		return Config.firstDay7
	end
	return Config.rewards[day] or {}
end

function DailyMath.claim(daily: any, now: number): (number?, { any }?)
	if type(daily) ~= "table" then
		return nil, nil
	end
	local s = DailyMath.status(daily, now)
	if not s.ready then
		return nil, nil
	end
	local rounds = math.max(0, int(daily.Rounds, 0))
	local rewards = DailyMath.rewards(s.day, rounds)
	daily.Day = s.day
	daily.Last = DailyMath.utcDay(now)
	daily.Rounds = if s.day == DailyMath.days then rounds + 1 else rounds
	return s.day, rewards
end

function DailyMath.view(daily: any, now: number): any
	local d = if type(daily) == "table" then daily else {}
	local n = DailyMath.days
	local s = DailyMath.status(d, now)
	local claimedDay = math.clamp(int(d.Day, 0), 0, n)
	local rounds = math.max(0, int(d.Rounds, 0))
	local claimed = {}
	local round, today = s.round, s.day
	if not s.ready and claimedDay == n then
		-- the round just finished today: all seven stay ticked until tomorrow
		round = math.max(1, rounds)
		today = n
		for i = 1, n do
			claimed[i] = true
		end
	elseif s.day > 1 then
		for i = 1, s.day - 1 do
			claimed[i] = true
		end
	end
	return { round = round, today = today, claimed = claimed, ready = s.ready, next = s.next, day = s.day }
end

-- The Robux bar --------------------------------------------------------------------------------

function DailyMath.offer(daily: any, now: number): any
	local d = if type(daily) == "table" then daily else {}
	local n = DailyMath.days
	local s = DailyMath.status(d, now)
	local claimed = math.clamp(int(d.Day, 0), 0, n)
	local day = if s.ready then s.day else math.max(1, claimed)
	local paid = n - day
	return {
		Ready = s.ready,
		Day = day,
		CanSkip = not s.ready,
		SkipDay = if s.ready then s.day else day % n + 1,
		UnlockDays = if s.ready then paid + 1 else paid,
		UnlockPaid = paid,
		CanUnlock = paid > 0,
	}
end

function DailyMath.canBuy(daily: any, key: string, now: number): (boolean, string?)
	local o = DailyMath.offer(daily, now)
	if key == "DailySkip" then
		if not o.CanSkip then
			return false, "claimfirst"
		end
		return true, nil
	elseif key == "DailyUnlockAll" then
		if not o.CanUnlock then
			return false, if o.Ready then "claimfirst" else "roundlocked"
		end
		return true, nil
	end
	return false, "unknown"
end

-- one more calendar day today (today's claim already made)
local function advance(daily: any): (number, { any })
	local n = DailyMath.days
	local day = math.clamp(int(daily.Day, 0), 0, n) % n + 1
	local rounds = math.max(0, int(daily.Rounds, 0))
	local rewards = DailyMath.rewards(day, rounds)
	daily.Day = day
	daily.Rounds = if day == n then rounds + 1 else rounds
	return day, rewards
end

local function freeFirst(daily: any, now: number, claims: { any })
	local day, rewards = DailyMath.claim(daily, now)
	if day and rewards then
		table.insert(claims, { Day = day, Rewards = rewards, Free = true })
	end
end

function DailyMath.skip(daily: any, now: number): { any }
	local claims = {}
	freeFirst(daily, now, claims)
	local day, rewards = advance(daily)
	table.insert(claims, { Day = day, Rewards = rewards })
	return claims
end

function DailyMath.unlockAll(daily: any, now: number): { any }
	local n = DailyMath.days
	local claims = {}
	freeFirst(daily, now, claims)
	local paid = 0
	while math.clamp(int(daily.Day, 0), 0, n) < n and paid < n do
		local day, rewards = advance(daily)
		table.insert(claims, { Day = day, Rewards = rewards })
		paid += 1
	end
	if paid == 0 then
		-- the round was already complete when the receipt arrived: the whole next round instead
		for _ = 1, n do
			local day, rewards = advance(daily)
			table.insert(claims, { Day = day, Rewards = rewards })
		end
	end
	return claims
end

function DailyMath.paid(rewards: any): { any }
	local out = {}
	for _, r in (if type(rewards) == "table" then rewards else {}) do
		if type(r) ~= "table" then
			continue
		end
		if type(r.paidAs) == "table" then
			for _, x in r.paidAs do
				table.insert(out, x)
			end
		else
			table.insert(out, r)
		end
	end
	return out
end

-- The key two rewards merge on (nil = never merged: one of a kind).
local function mergeKey(r: any): string?
	if r.unique == true then
		return nil
	end
	return `{tostring(r.kind)}:{tostring(r.boost or r.key or r.token or "")}`
end

function DailyMath.merge(bundles: { { any } }): { any }
	local out, byKey = {}, {}
	for _, rewards in bundles do
		for _, r in (if type(rewards) == "table" then rewards else {}) do
			if type(r) ~= "table" then
				continue
			end
			local key = mergeKey(r)
			local have = key and byKey[key]
			if have then
				if r.seconds then
					have.seconds = (have.seconds or 0) + r.seconds
				end
				if r.amount then
					have.amount = (have.amount or 0) + r.amount
				end
			else
				local copy = table.clone(r)
				copy.paidAs = nil
				table.insert(out, copy)
				if key then
					byKey[key] = copy
				end
			end
		end
	end
	return out
end

function DailyMath.grant(daily: any, key: string, now: number): any
	local claims = if key == "DailyUnlockAll" then DailyMath.unlockAll(daily, now) else DailyMath.skip(daily, now)
	local bundles, days, paid, free = {}, {}, 0, false
	for _, c in claims do
		table.insert(bundles, DailyMath.paid(c.Rewards))
		table.insert(days, c.Day)
		if c.Free then
			free = true
		else
			paid += 1
		end
	end
	return { rewards = DailyMath.merge(bundles), days = days, paid = paid, free = free }
end

-- A receipt popup's title in the local player's language (the window; English in Lune).
function DailyMath.title(days: { number }): string
	if #days > 1 then
		return Loc.t("daily.daysUnlocked", { tostring(days[1]), tostring(days[#days]) })
	end
	return Loc.t("daily.dayUnlocked", { tostring(days[1] or "?") })
end

function DailyMath.bar(d: any, now: number, items: { [string]: any }, studio: boolean?, onSale: boolean?): any
	local daily = d and d.Daily
	local o = DailyMath.offer(daily, now)
	local function button(key: string, name: string, price: number): any
		local item = items[key]
		local ok, why = DailyMath.canBuy(daily, key, now)
		local live = item ~= nil and item.id ~= 0 and onSale == true -- (StoreMath.live; this module stays pure)
		local soon = item == nil or (not live and studio ~= true)
		if ok and soon then
			ok, why = false, "soon"
		end
		local text = if why == "claimfirst" then "Claim first" elseif why == "roundlocked" then "All claimed" else name
		return {
			key = key,
			text = text,
			price = if item then item.price else price,
			showPrice = text == name,
			canBuy = ok,
			why = why,
			reason = if ok then nil else (DailyMath.reasons[why or "unknown"] or DailyMath.reasons.unknown),
			soon = soon,
			test = studio == true and item ~= nil and not live,
		}
	end
	local skip = button("DailySkip", "Skip Day", 29)
	local unlock = button("DailyUnlockAll", "Unlock All", 99)
	if unlock.canBuy and o.UnlockDays > 1 then
		unlock.tag = Loc.t("daily.daysTag", { tostring(o.UnlockDays) })
	end
	local claimed = if type(daily) == "table" then int(daily.Day, 0) else 0
	return { skip = skip, unlock = unlock, ready = o.Ready, roundDone = not o.Ready and claimed == DailyMath.days, offer = o }
end

return DailyMath
