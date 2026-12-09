--[[
	Rebirth's rules, PURE (the server, the window and the checks share them; DigPower's
	Economy.rebirthStep / rebirthMult / rebirthCost / canRebirth, on the one currency).

	  RebirthMath.niceRound(x)          a formula cost rounded to 2 figures (1,900, 6,700, 24K)
	  RebirthMath.step(r) -> { Cost, Mult }   rebirth r + 1 (r = rebirths done)
	  RebirthMath.mult(r)               the multiplier after r rebirths (1 + every rung's Mult)
	  RebirthMath.cost(r)               rebirth r + 1's cost
	  RebirthMath.can(r, have, skip?) -> (ok, why?, cost)   why "max" | "short"; skip = Robux
	  RebirthMath.apply(d, skip?) -> (ok, why?, count, cost)  spends + resets + counts, in the save
	  RebirthMath.boost(d, kind)        the Core/Boosts source (the currency only)
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)
local Config = require(script.Parent.RebirthConfig)

local RebirthMath = {}

RebirthMath.Config = Config

local function whole(v: any): number
	local n = tonumber(v)
	if n == nil or n ~= n or n < 0 or n == math.huge then
		return 0
	end
	return math.floor(n)
end

function RebirthMath.niceRound(x: number): number
	if x ~= x or x <= 0 or x == math.huge then
		return math.max(0, if x ~= x then 0 else x)
	end
	if x < 100 then
		return math.round(x)
	end
	local step = 10 ^ (math.floor(math.log10(x)) - 1)
	return math.round(x / step) * step
end

function RebirthMath.step(rebirths: number?): { Cost: number, Mult: number }
	local r = whole(rebirths)
	local entry = Config.First[r + 1]
	local past = r - #Config.First -- (rebirths into the formula)
	return {
		Cost = if entry and entry.Cost then entry.Cost else RebirthMath.niceRound(Config.BaseCost * Config.CostGrowth ^ past),
		Mult = if entry and entry.Mult then entry.Mult else Config.MultPerRebirth,
	}
end

function RebirthMath.mult(rebirths: number?): number
	local r = whole(rebirths)
	local m = 1
	for i = 1, math.min(r, #Config.First) do
		m += Config.First[i].Mult or Config.MultPerRebirth
	end
	return m + math.max(0, r - #Config.First) * Config.MultPerRebirth
end

function RebirthMath.cost(rebirths: number?): number
	return RebirthMath.step(rebirths).Cost
end

-- Can you rebirth now? `skip` = paid with Robux (the cost is waived, nothing else is).
function RebirthMath.can(rebirths: number, have: number, skip: boolean?): (boolean, string?, number)
	if rebirths >= Config.Max then
		return false, "max", 0
	end
	local cost = if skip then 0 else RebirthMath.cost(rebirths)
	if have < cost then
		return false, "short", cost
	end
	return true, nil, cost
end

-- How close the next rebirth is, for the HUD badge (App progressAttr): have / cost as a fraction
-- rounded DOWN to a whole percent (so the attribute changes at most 100 times a rebirth), 1 when
-- affordable, nil when maxed out (no badge).
function RebirthMath.progress(rebirths: number, have: number): number?
	if rebirths >= Config.Max then
		return nil
	end
	local cost = RebirthMath.cost(rebirths)
	if cost <= 0 or have >= cost then
		return 1
	end
	return math.floor(math.max(0, have) / cost * 100) / 100
end

-- A save field back to zero: a number -> 0, a table -> {} (Config.Resets).
local function reset(d: any, key: string)
	local v = d[key]
	if type(v) == "number" then
		d[key] = 0
	elseif type(v) == "table" then
		d[key] = {}
	end
end

-- The rebirth itself, inside one save update (the remote and the Skip Rebirth receipt).
-- Returns ok, why ("max" | "short"), the new count, the cost paid.
function RebirthMath.apply(d: any, skip: boolean?): (boolean, string?, number, number)
	local count = d.Rebirth.Count
	local ok, why, cost = RebirthMath.can(count, d[Game.currency.key] or 0, skip)
	if not ok then
		return false, why, count, cost
	end
	for _, key in Config.Resets do
		reset(d, key)
	end
	d.Rebirth.Count = count + 1
	d.Counters.Rebirths = (d.Counters.Rebirths or 0) + 1
	return true, nil, count + 1, cost
end

function RebirthMath.boost(d: any, kind: string): number
	if kind ~= Game.currency.key or type(d.Rebirth) ~= "table" then
		return 1
	end
	return RebirthMath.mult(d.Rebirth.Count)
end

return RebirthMath
