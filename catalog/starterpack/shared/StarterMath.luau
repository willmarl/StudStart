--[[
	The Starter Pack's rules, PURE (server/StarterService, client/StarterWindow and
	checks/starterpack share them).

	  StarterMath.empty() / clean(v)          the save field d.Starter = { Bought, Shown }
	  StarterMath.canBuy(s) -> (ok, reason)    one purchase ever
	  StarterMath.due(s, played) -> bool       the one-time pop-up: not shown, not bought, `played`
	                                           seconds into the session >= Config.offerAfter
	  StarterMath.worth(contents) -> R$        the currency lines at the Shop's best pack rate
	  StarterMath.times(contents) -> n         floor(worth / price): "3x VALUE" when >= 3
	  StarterMath.random(contents) -> bool     any random line? (must be false: no paid random)
]]

local StarterConfig = require(script.Parent.StarterConfig)
local Store = require(script.Parent.Parent.Parent.Config.Store)

local StarterMath = {}

StarterMath.Config = StarterConfig
StarterMath.EVENT = "StarterOffer" -- server -> client: show the pop-up now
-- a LocalPlayer attribute, true once bought: the core Shop hides the card (feature.luau shopHideAttr)
StarterMath.HIDE_ATTR = "StarterBought"

-- reward kinds that roll something (never in a Robux bundle)
local RANDOM_KINDS = { egg = true, crate = true, spin = true, spins = true, roll = true }

function StarterMath.empty(): any
	return { Bought = false, Shown = false }
end

function StarterMath.clean(v: any): any
	local s = if type(v) == "table" then v else {}
	return { Bought = s.Bought == true, Shown = s.Shown == true }
end

function StarterMath.canBuy(s: any): (boolean, string?)
	if type(s) == "table" and s.Bought then
		return false, "Already yours"
	end
	return true, nil
end

function StarterMath.due(s: any, played: number): boolean
	return type(s) == "table" and not s.Bought and not s.Shown and played >= StarterConfig.offerAfter
end

-- The Shop's best per-unit pack rate: Robux per 1 currency (nil without packs).
function StarterMath.bestRate(): number?
	local best = nil
	for _, p in Store.packs do
		local amount = tonumber(p.amount) or 0
		if amount > 0 then
			local rate = p.price / amount
			if not best or rate < best then
				best = rate
			end
		end
	end
	return best
end

-- What the contents really cost bought separately: only the currency lines, at the best rate.
function StarterMath.worth(contents: { any }?): number
	local rate = StarterMath.bestRate()
	if not rate then
		return 0
	end
	local sum = 0
	for _, r in contents or StarterConfig.contents do
		if r.kind == "currency" then
			sum += (tonumber(r.amount) or 0) * rate
		end
	end
	return math.floor(sum)
end

function StarterMath.times(contents: { any }?): number
	return math.floor(StarterMath.worth(contents) / StarterConfig.price)
end

function StarterMath.random(contents: { any }?): boolean
	for _, r in contents or StarterConfig.contents do
		if RANDOM_KINDS[r.kind] then
			return true
		end
	end
	return false
end

return StarterMath
