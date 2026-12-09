--[[
	The wheel's rules, PURE (the server, the window and the checks share them; ported from
	HarvestHex Shared/LiveMath's spin half). Every function takes `now` (UTC seconds).

	Save d.Spin = { NextFree, Banked, Spun, SinceMega }. The free one goes first, then a banked
	one. A NextFree absurdly far ahead (more than one wait + 60 s: clock skew) is clamped.

	  odds(segments?) -> { { index, id, name, weight, odds (0..1, sums to 1), pct } }
	  pctText(odds) -> "30%", "1%", "0.5%"
	  roll(segments?, r, spin?) -> index   r in [0, 1); the pity forces the MEGA PRIZE on the
	                                       pity.every-th spin without it (spin = d.Spin)
	  status(spin, now) -> (freeReady, secondsLeft, banked)
	  use(spin, now) -> "free" | "banked" | nil     mutates (Spun + 1)
	  landed(spin, segment)                          mutates the pity counter after a roll
	  add(spin, n) -> added                          banks spins (up to maxBanked)
	  ready(spin, now) -> spins usable right now (the badge, the Spin (n) button)
	  plusText(n, player?) -> "+1 Spin" | "+3 Spins"   a grant's line (keyed: shared/Text); with a
	                                       player (the server) in that player's language
]]

local Config = require(script.Parent.SpinConfig)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local SpinMath = {}

SpinMath.skewGrace = 60

local function finite(v: any, default: number): number
	local n = tonumber(v)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return default
	end
	return n
end

local function int(v: any, default: number): number
	return math.floor(finite(v, default))
end

function SpinMath.pctText(odds: number): string
	local p = finite(odds, 0) * 100
	if p <= 0 then
		return "0%"
	elseif p >= 1 then
		return string.format("%d%%", math.floor(p + 0.5))
	elseif p < 0.05 then
		return "<0.1%"
	end
	local s = string.format("%.1f%%", p)
	return if s == "1.0%" then "1%" else s
end

local function weightOf(s: any): number
	return math.max(0, finite(type(s) == "table" and s.weight, 0))
end

function SpinMath.odds(segments: { any }?): { any }
	local list = segments or Config.segments
	local total = 0
	for _, s in list do
		total += weightOf(s)
	end
	local out = {}
	for i, s in list do
		local w = weightOf(s)
		local o = if total > 0 then w / total else 0
		out[i] = { index = i, id = s.id, name = s.name, weight = w, odds = o, pct = SpinMath.pctText(o) }
	end
	return out
end

function SpinMath.indexOf(id: string, segments: { any }?): number?
	for i, s in segments or Config.segments do
		if s.id == id then
			return i
		end
	end
	return nil
end

function SpinMath.roll(segments: { any }?, r: number, spin: any?): number
	local list = segments or Config.segments
	local pity = Config.pity
	if pity and type(spin) == "table" and int(spin.SinceMega, 0) >= pity.every - 1 then
		local i = SpinMath.indexOf(pity.segment, list)
		if i then
			return i
		end
	end
	local total, lastLive = 0, 0
	for i, s in list do
		local w = weightOf(s)
		total += w
		if w > 0 then
			lastLive = i
		end
	end
	if total <= 0 or lastLive == 0 then
		return 1
	end
	local x = math.clamp(finite(r, 0), 0, 1) * total
	local cum = 0
	for i, s in list do
		local w = weightOf(s)
		cum += w
		if w > 0 and x < cum then
			return i
		end
	end
	return lastLive
end

function SpinMath.landed(spin: any, segment: any)
	if type(spin) ~= "table" then
		return
	end
	if Config.pity and segment and segment.id == Config.pity.segment then
		spin.SinceMega = 0
	else
		spin.SinceMega = int(spin.SinceMega, 0) + 1
	end
end

local function nextFreeOf(spin: any, now: number): number
	local nf = finite(spin.NextFree, 0)
	if nf > now + Config.freeEvery + SpinMath.skewGrace then
		nf = now + Config.freeEvery
	end
	return nf
end

function SpinMath.status(spin: any, now: number): (boolean, number, number)
	local s = if type(spin) == "table" then spin else {}
	local t = finite(now, 0)
	local nf = nextFreeOf(s, t)
	return t >= nf, math.max(0, nf - t), math.max(0, int(s.Banked, 0))
end

function SpinMath.use(spin: any, now: number): string?
	if type(spin) ~= "table" then
		return nil
	end
	local t = finite(now, 0)
	spin.NextFree = nextFreeOf(spin, t)
	local banked = math.max(0, int(spin.Banked, 0))
	if t >= spin.NextFree then
		spin.NextFree = t + Config.freeEvery
		spin.Spun = math.max(0, int(spin.Spun, 0)) + 1
		return "free"
	elseif banked > 0 then
		spin.Banked = banked - 1
		spin.Spun = math.max(0, int(spin.Spun, 0)) + 1
		return "banked"
	end
	return nil
end

function SpinMath.add(spin: any, n: number): number
	if type(spin) ~= "table" then
		return 0
	end
	local banked = math.max(0, int(spin.Banked, 0))
	local add = math.min(math.max(0, int(n, 0)), math.max(0, Config.maxBanked - banked))
	spin.Banked = banked + add
	return add
end

function SpinMath.ready(spin: any, now: number): number
	local free, _, banked = SpinMath.status(spin, now)
	return banked + (if free then 1 else 0)
end

-- The "Free spin ready!" toast: the free spin came due since the last look. `wasFree` nil = the
-- first look since the player joined (no toast: the badge already shows it). Banked spins don't
-- count (a bought spin has its own "+N Spins" toast).
SpinMath.Notice = "Free spin ready!" -- (fixed text: Roblox translates it by itself; no emoji)
function SpinMath.freeCameDue(wasFree: boolean?, isFree: boolean): boolean
	return wasFree == false and isFree
end

function SpinMath.plusText(n: number, player: any?): string
	if n == 1 then
		return "+1 Spin"
	end
	local args = { tostring(n) }
	return if player then Loc.forPlayer(player, "spin.plus", args) else Loc.t("spin.plus", args)
end

-- The pack for a product key ({ key, spins, best? }) or nil.
function SpinMath.pack(key: string): any?
	for _, p in Config.packs do
		if p.key == key then
			return p
		end
	end
	return nil
end

return SpinMath
