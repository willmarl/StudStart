--[[
	Playtime gifts, PURE (ported from DigPower's Shared/PlaytimeMath via HarvestHex). The server
	(server/PlaytimeService) counts the time and pays the claims, the window
	(client/PlaytimeWindow) shows them, the checks (checks/playtime) run these rules in Lune.
	Numbers and rewards: shared/PlaytimeConfig.

	The rules:
	  - Seven gifts a day. Each unlocks once you have PLAYED that many minutes TODAY (the UTC day,
	    os.time() // 86400). Only time in the game counts: the server's tick adds it (advance).
	  - Saved (d.Gifts = { Day, Seconds, Claimed }), so a rejoin neither resets the count nor
	    farms it (a gift claimed today stays claimed; ProfileStore's session lock means one
	    server counts at a time).
	  - All seven reset at UTC midnight (roll). A gift unlocked but not claimed by midnight is
	    gone. A tick across midnight pays only the part after it.
	  - Claims are the server's: canClaim checks the index, the day and the saved seconds.

	  clean(v) -> record           the save field's repair (junk -> an empty record)
	  dayOf(now), roll(p, now) -> bool, advance(p, now, dt) -> (before, after)
	  isClaimed / unlocked / state(p, i) "claimed" | "ready" | "locked"
	  canClaim(p, i, now) -> ok, reason ("bad" | "locked" | "claimed"); claim(p, i, now)
	  crossed(before, after) -> { i }   gifts that unlocked between two counts (the toast, once)
	  summary(p, now) -> { ready, left, nextIn?, done }   the HUD badge's numbers
	  clock(seconds), label(i), primary(rewards), look(reward), grid(w, h, n, gap), reasonText
]]

local PlaytimeConfig = require(script.Parent.PlaytimeConfig)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local PlaytimeMath = {}

PlaytimeMath.Config = PlaytimeConfig
PlaytimeMath.DAY = 86400
PlaytimeMath.Notice = "Playtime gift ready!" -- (no emoji in the Roblox UI)
-- the Player attributes the HUD reads (server/PlaytimeService sets them)
PlaytimeMath.ATTR = { ready = "GiftsReady", left = "GiftsLeft", nextAt = "GiftsNextAt", done = "GiftsDone" }

local function gifts(): { any }
	return PlaytimeMath.Config.list
end

local function number(value: any, default: number): number
	local n = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return default
	end
	return n
end

function PlaytimeMath.count(): number
	return #gifts()
end

function PlaytimeMath.dayOf(now: number): number
	return math.floor(now / PlaytimeMath.DAY)
end

-- The seconds of play that unlock gift i (nil: no such gift).
function PlaytimeMath.unlockSeconds(i: number): number?
	local g = gifts()[i]
	return if g then g.minutes * 60 else nil
end

local function validIndex(i: any): boolean
	return type(i) == "number" and i == i and i == math.floor(i) and i >= 1 and i <= #gifts()
end
PlaytimeMath.validIndex = validIndex

function PlaytimeMath.empty(): any
	return { Day = 0, Seconds = 0, Claimed = {} }
end

-- The save field's repair: a missing or junk field becomes an empty record (roll then dates it).
-- Claimed uses string keys ("3"): DataStores can't save sparse arrays.
function PlaytimeMath.clean(v: any): any
	local p = if type(v) == "table" then v else {}
	local claimed = {}
	if type(p.Claimed) == "table" then
		for key, on in p.Claimed do
			local i = tonumber(key)
			if on == true and validIndex(i) then
				claimed[tostring(i)] = true
			end
		end
	end
	return {
		Day = math.max(0, math.floor(number(p.Day, 0))),
		Seconds = math.clamp(number(p.Seconds, 0), 0, PlaytimeMath.DAY),
		Claimed = claimed,
	}
end

-- A new UTC day: start again from 0 with nothing claimed. True when it reset.
function PlaytimeMath.roll(p: any, now: number): boolean
	local day = PlaytimeMath.dayOf(now)
	if p.Day == day then
		return false
	end
	p.Day = day
	p.Seconds = 0
	p.Claimed = {}
	return true
end

--[[
	advance(p, now, dt) -> (before, after): dt seconds of play just went by (the server's tick).
	Rolls first; a tick never counts more than Config.maxTick (a hitch), and after a rollover only
	the part since midnight counts. Seconds stop at a whole day.
]]
function PlaytimeMath.advance(p: any, now: number, dt: number): (number, number)
	local rolled = PlaytimeMath.roll(p, now)
	local before = p.Seconds
	local add = math.clamp(number(dt, 0), 0, PlaytimeMath.Config.maxTick)
	if rolled then
		add = math.min(add, now - p.Day * PlaytimeMath.DAY)
	end
	p.Seconds = math.min(p.Seconds + math.max(0, add), PlaytimeMath.DAY)
	return before, p.Seconds
end

function PlaytimeMath.isClaimed(p: any, i: number): boolean
	return type(p.Claimed) == "table" and p.Claimed[tostring(i)] == true
end

function PlaytimeMath.unlocked(p: any, i: number): boolean
	local need = PlaytimeMath.unlockSeconds(i)
	return need ~= nil and p.Seconds >= need
end

-- "claimed" | "ready" | "locked" (the caller rolls the day first)
function PlaytimeMath.state(p: any, i: number): string
	if PlaytimeMath.isClaimed(p, i) then
		return "claimed"
	end
	return if PlaytimeMath.unlocked(p, i) then "ready" else "locked"
end

-- Can gift i be claimed now? (rolls the day: yesterday's unlocks don't carry over)
function PlaytimeMath.canClaim(p: any, i: any, now: number): (boolean, string?)
	if not validIndex(i) then
		return false, "bad"
	end
	PlaytimeMath.roll(p, now)
	if PlaytimeMath.isClaimed(p, i) then
		return false, "claimed"
	end
	if not PlaytimeMath.unlocked(p, i) then
		return false, "locked"
	end
	return true, nil
end

-- Claim gift i: marks it (the caller grants Config.list[i].rewards in the same save update).
function PlaytimeMath.claim(p: any, i: any, now: number): (boolean, string?)
	local ok, reason = PlaytimeMath.canClaim(p, i, now)
	if not ok then
		return false, reason
	end
	p.Claimed[tostring(i)] = true
	return true, nil
end

-- The gifts that unlocked between two counts of the same day (the "gift ready" toast, once each).
function PlaytimeMath.crossed(before: number, after: number): { number }
	local out = {}
	for i, g in gifts() do
		local need = g.minutes * 60
		if before < need and after >= need then
			table.insert(out, i)
		end
	end
	return out
end

--[[
	summary(p, now) -> { ready, left, nextIn?, done }
	  ready   gifts unlocked and not claimed
	  left    gifts not claimed yet today
	  nextIn  seconds of play until the next locked gift unlocks (nil when none is locked)
	  done    all claimed today (the Gifts button hides until midnight)
]]
function PlaytimeMath.summary(p: any, now: number): any
	PlaytimeMath.roll(p, now)
	local ready, left, nextIn = 0, 0, nil
	for i, g in gifts() do
		local s = PlaytimeMath.state(p, i)
		if s ~= "claimed" then
			left += 1
		end
		if s == "ready" then
			ready += 1
		elseif s == "locked" then
			local wait = g.minutes * 60 - p.Seconds
			if nextIn == nil or wait < nextIn then
				nextIn = wait
			end
		end
	end
	return { ready = ready, left = left, nextIn = nextIn, done = left == 0 }
end

-- "1:47", "12:05", "1:02:05" (rounded up: a gift never shows 0:00 while still locked)
function PlaytimeMath.clock(seconds: number): string
	local s = math.max(0, math.ceil(number(seconds, 0)))
	local h, m, r = s // 3600, (s % 3600) // 60, s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, r)
	end
	return string.format("%d:%02d", m, r)
end

-- "2 MIN", "60 MIN" (keyed: shared/Text; the client's language, English in Lune)
function PlaytimeMath.label(i: number): string
	local g = gifts()[i]
	return if g then Loc.t("playtime.minutes", { tostring(g.minutes) }) else ""
end

--[[
	A card's colour by its main reward's kind (currency gold, a timed x2 orange, anything a
	feature adds, like spins or an egg, purple). The main reward is the rarest of the bundle: a
	feature's kind over the x2 over currency.
]]
local LOOKS = {
	currency = { variant = "gold" },
	boost = { variant = "orange" },
	counter = { variant = "cyan" },
}
local RANK = { boost = 4, currency = 5, counter = 6 }

function PlaytimeMath.primary(rewards: { any }?): number
	local best, rank = 1, math.huge
	for i, entry in rewards or {} do
		local kind = type(entry) == "table" and entry.kind or ""
		local r = RANK[kind] or 2 -- (a feature's own kind: spins, an egg... the rarest)
		if r < rank then
			best, rank = i, r
		end
	end
	return best
end

function PlaytimeMath.look(entry: any): any
	local kind = type(entry) == "table" and entry.kind or nil
	return LOOKS[kind or ""] or { variant = "purple" }
end

--[[
	grid(w, h, n, gap) -> { Rect }: the cards in two rows, the first ceil(n / 2) wide (4 + 3 for
	seven), the second row centred under it; every card the same size.
]]
function PlaytimeMath.grid(w: number, h: number, n: number, gap: number?): { any }
	local g = gap or 18
	local top = math.ceil(n / 2)
	local rows = if n > top then 2 else 1
	local cw = math.floor((w - g * (top - 1)) / math.max(1, top))
	local ch = math.floor((h - g * (rows - 1)) / rows)
	local out = {}
	for i = 1, n do
		local row = if i <= top then 0 else 1
		local inRow = if row == 0 then top else n - top
		local col = if row == 0 then i - 1 else i - top - 1
		local rowW = inRow * cw + (inRow - 1) * g
		local x0 = math.floor((w - rowW) / 2)
		out[i] = { x = x0 + col * (cw + g), y = row * (ch + g), w = cw, h = ch }
	end
	return out
end

local REASONS = {
	bad = "That gift doesn't exist",
	locked = "Keep playing to unlock it!",
	claimed = "Already claimed today",
	busy = "One moment...",
	loading = "Your save is loading",
}
function PlaytimeMath.reasonText(reason: string?): string
	return REASONS[reason or ""] or "Try again"
end

return PlaytimeMath
