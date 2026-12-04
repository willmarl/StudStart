--[[
	Crates' rules, PURE (the server opens crates with them, the window previews with them, the
	checks test them). Ported from HarvestHex's egg tiers (Meta.hatch / HatchMath) and DigPower's
	crates (Open x10 all or none).

	  CrateMath.tier(id) -> tier (unknown = the first)
	  CrateMath.odds(tier) -> { { pet, name, rarity, chance } }   the real odds, for the cards
	  CrateMath.oddsTotal(tier) -> number (100)
	  CrateMath.topRarity(tier) -> rarity    the pool's rarest rarity (what pity guarantees)
	  CrateMath.pityLeft(d, tier), .pityText(d, tier)
	  CrateMath.roll(tier, r) -> pet id      r in [0, 1)
	  CrateMath.rollWithPity(d, tier, r) -> (pet id, forced)   moves the tier's pity counter
	  CrateMath.blocked(d, tier, n, free?, player?) -> why?   nil = n crates can open now
	  CrateMath.open(d, tierId, n, rand, free?, player?) -> (list?, why?)
	      ALL n or none: the currency (or n free crates) and the room for n pets are checked
	      first; each crate rolls with pity and its pet lands (Shared pets PetMath.add).
	      list = { { Id, Kind, Pity = forced } } in open order
	  CrateMath.best(list) -> the rarest entry   CrateMath.sorted(list) -> kinds rarest first
	  CrateMath.autoStop(res, d, tier) -> why?, .autoStopText(count)
	  A `why` is shown as is: with `player` (the server) in that player's language (Loc.forPlayer),
	  else the client's (Loc.t); never wrapped in another sentence (Auto shows it as its own toast).
	Rule: never a Robux crate. A paid random item changes the game's content rating; crates cost
	the soft currency only (and a reward crate is free).
]]

local CrateConfig = require(script.Parent.CrateConfig)
local Pets = script.Parent.Parent:WaitForChild("pets")
local PetConfig = require(Pets:WaitForChild("PetConfig"))
local PetMath = require(Pets:WaitForChild("PetMath"))
local Game = require(script.Parent.Parent.Parent.Config.Game)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local CrateMath = {}

CrateMath.AUTO_GAP = 0.45 -- Auto waits at least this long between two opens
CrateMath.WORLD_WAIT = 3 -- seconds the window waits for a station's opening at most
CrateMath.HOLD = 2.2 -- the x1 reveal stays this long (a tap closes it sooner)
CrateMath.AUTO_HOLD = 0.9 -- Auto's shorter reveal

-- StudKit rarity -> a ClaimPopup row / text style
CrateMath.RARITY_STYLE = { Common = "silver", Uncommon = "lime", Rare = "info", Epic = "purple", Legendary = "gold", Mythic = "pink" }

function CrateMath.tier(id: any): any
	return CrateConfig.byId[id] or CrateConfig.tiers[1]
end

function CrateMath.rank(rarity: string?): number
	return PetMath.rarityRank(rarity)
end

function CrateMath.odds(tier: any): { any }
	local out = {}
	for _, e in tier.pool do
		local p = PetConfig.byId[e.pet]
		table.insert(out, { pet = e.pet, name = if p then p.name else e.pet, rarity = if p then p.rarity else "Common", chance = e.odds })
	end
	return out
end

function CrateMath.oddsTotal(tier: any): number
	local sum = 0
	for _, e in tier.pool do
		sum += e.odds
	end
	return sum
end

function CrateMath.topRarity(tier: any): string
	local best, bestRank = "Common", -1
	for _, e in tier.pool do
		local p = PetConfig.byId[e.pet]
		local r = if p then CrateMath.rank(p.rarity) else -1
		if p and r > bestRank then
			best, bestRank = p.rarity, r
		end
	end
	return best
end

local function pityCount(d: any, tier: any): number
	local P = d.Crates and d.Crates.Pity
	local n = if type(P) == "table" then tonumber(P[tier.id]) else 0
	return math.max(0, math.floor(n or 0))
end

function CrateMath.pityLeft(d: any, tier: any): number
	return math.max(1, tier.pity - pityCount(d, tier))
end

function CrateMath.pityText(d: any, tier: any): string
	local left = CrateMath.pityLeft(d, tier)
	local name = CrateMath.topRarity(tier)
	if left <= 1 then
		return Loc.t("crates.pityNext", { rarity = name })
	end
	return Loc.t("crates.pityIn", { rarity = name, n = tostring(left) })
end

-- Picks from `pool` entries by their odds; r in [0, 1).
local function pick(pool: { any }, r: number): string
	local total = 0
	for _, e in pool do
		total += e.odds
	end
	local x = math.clamp(r, 0, 0.999999) * total
	for _, e in pool do
		x -= e.odds
		if x < 0 then
			return e.pet
		end
	end
	return pool[#pool].pet
end

function CrateMath.roll(tier: any, r: number): string
	return pick(tier.pool, r)
end

-- One roll with pity: the pity-th open in a row without the top rarity IS the top rarity (one
-- of the top pets, by their own odds). The counter resets on any top-rarity pet.
function CrateMath.rollWithPity(d: any, tier: any, r: number): (string, boolean)
	local top = CrateMath.topRarity(tier)
	local count = pityCount(d, tier) + 1
	local kind = CrateMath.roll(tier, r)
	local forced = false
	if PetConfig.byId[kind].rarity ~= top and count >= tier.pity then
		local tops = {}
		for _, e in tier.pool do
			if PetConfig.byId[e.pet].rarity == top then
				table.insert(tops, e)
			end
		end
		kind = pick(tops, r)
		forced = true
	end
	d.Crates.Pity[tier.id] = if PetConfig.byId[kind].rarity == top then nil else count
	return kind, forced
end

function CrateMath.freeCount(d: any, tier: any): number
	local F = d.Crates and d.Crates.Free
	return if type(F) == "table" then math.max(0, math.floor(tonumber(F[tier.id]) or 0)) else 0
end

-- Why n crates of this tier can't open now (nil = they can). free = open held free crates.
-- player (the server): the reason in that player's language.
function CrateMath.blocked(d: any, tier: any, n: number, free: boolean?, player: any?): string?
	if not PetMath.canAdd(d, n) then
		return PetMath.roomText(d, n, player)
	end
	if free then
		if CrateMath.freeCount(d, tier) < n then
			return "No free crates"
		end
	elseif (tonumber(d[Game.currency.key]) or 0) < tier.cost * n then
		return `Not enough {Game.currency.name}`
	end
	return nil
end

function CrateMath.open(d: any, tierId: any, n: number, rand: () -> number, free: boolean?, player: any?): ({ any }?, string?)
	local tier = CrateConfig.byId[tierId]
	if not tier then
		return nil, "No such crate"
	end
	local why = CrateMath.blocked(d, tier, n, free, player)
	if why then
		return nil, why
	end
	if free then
		local left = CrateMath.freeCount(d, tier) - n
		d.Crates.Free[tier.id] = if left > 0 then left else nil
	else
		d[Game.currency.key] -= tier.cost * n
	end
	local list = {}
	for _ = 1, n do
		local kind, forced = CrateMath.rollWithPity(d, tier, rand())
		local pet = PetMath.add(d, kind)
		table.insert(list, { Id = pet.Id, Kind = kind, Pity = forced })
	end
	d.Crates.Opened += n
	return list, nil
end

function CrateMath.best(list: { any }): any?
	local best, bestRank = nil, -1
	for _, e in list do
		local r = PetMath.rank(e.Kind)
		if r > bestRank then
			best, bestRank = e, r
		end
	end
	return best
end

-- { kind, count } rarest first (the x10 results popup).
function CrateMath.sorted(list: { any }): { { kind: string, count: number } }
	local counts, order = {}, {}
	for _, e in list do
		if not counts[e.Kind] then
			counts[e.Kind] = 0
			table.insert(order, e.Kind)
		end
		counts[e.Kind] += 1
	end
	table.sort(order, function(a, b)
		return PetMath.rank(a) > PetMath.rank(b)
	end)
	local out = {}
	for _, kind in order do
		table.insert(out, { kind = kind, count = counts[kind] })
	end
	return out
end

-- After each Auto answer: a refusal stops Auto with the server's reason; an Ok carries on only
-- while the next open could go through (d = the save after the open).
function CrateMath.autoStop(res: any, d: any, tier: any): string?
	if type(res) ~= "table" or res.Ok ~= true then
		return if type(res) == "table" and type(res.Reason) == "string" then res.Reason else "Try again"
	end
	return CrateMath.blocked(d, tier, 1, false)
end

-- The Auto stop toast (the reason, if any, is its own toast: one sentence, one key).
function CrateMath.autoStopText(count: number?): string
	local n = math.max(0, math.floor(tonumber(count) or 0))
	if n <= 0 then
		return "Auto stopped"
	elseif n == 1 then
		return "Auto stopped after 1 crate"
	end
	return Loc.t("crates.autoStoppedMany", { n = tostring(n) })
end

return CrateMath
