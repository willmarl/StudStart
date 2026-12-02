--[[
	The AFK Pit's rules and layout, PURE (the server, the client and the checks share them;
	DigPower's Shared/Pit + Config/Practice, without the excavator).

	  AfkPitMath.layout(origin?) -> { floor = { center, size }, spots = { { tier, center, size } },
	                                  sign = CFrame, arcade = { center, size } }
	      a 3 x 2 grid of spot pads on a sand floor, the sign at the back facing the front, and a
	      free slot at the front for an arcade (the minigames feature's pad)
	  AfkPitMath.inZone(pos, margin?, origin?) -> boolean   inside the floor (+ margin each way)
	  AfkPitMath.spotAt(pos, origin?) -> tier?               the spot a character stands on
	  AfkPitMath.unlocked(d, tier) -> (ok, why?)             why "rebirths" | "pass"
	  AfkPitMath.requirement(tier) -> string                 the label under a spot's name
	  AfkPitMath.perSecond(tier, multiplier) -> number       {{currency}} a second on that spot
	  AfkPitMath.earn(carry, tier, multiplier, dt) -> (whole, carry)   whole currency to pay now
]]

local Config = require(script.Parent.AfkPitConfig)

local AfkPitMath = {}

AfkPitMath.Config = Config

local COLS = 3
local SPACING_X = 14 -- between spot centres, across
local ROWS_Z = { -6, 8 } -- spot rows (from the centre, towards the front)

function AfkPitMath.layout(origin: Vector3?): any
	local o = origin or Config.origin
	local floor = Config.Floor
	local s = Config.SpotSize
	local spots = {}
	for tier in Config.Tiers do
		local col = (tier - 1) % COLS
		local row = (tier - 1) // COLS + 1
		local x = (col - (COLS - 1) / 2) * SPACING_X
		local z = ROWS_Z[math.min(row, #ROWS_Z)]
		table.insert(spots, { tier = tier, center = o + Vector3.new(x, 0.2, z), size = Vector3.new(s, 0.4, s) })
	end
	local half = floor.Z / 2
	return {
		floor = { center = o + Vector3.new(0, -floor.Y / 2 + 0.05, 0), size = floor },
		spots = spots,
		-- the sign stands at the back edge and faces the front (+Z), where you walk in
		sign = CFrame.lookAt(o + Vector3.new(0, 9, -half + 1), o + Vector3.new(0, 9, half)),
		arcade = { center = o + Vector3.new(0, 0.2, half - 4), size = Vector3.new(10, 0.4, 5) },
	}
end

-- Is `pos` over the pit's floor (and not high above it)?
function AfkPitMath.inZone(pos: Vector3, margin: number?, origin: Vector3?): boolean
	local o = origin or Config.origin
	local m = margin or 0
	local f = Config.Floor
	local rel = pos - o
	return math.abs(rel.X) <= f.X / 2 + m and math.abs(rel.Z) <= f.Z / 2 + m and rel.Y > -6 and rel.Y < 20
end

-- The spot whose pad `pos` (a character's root) stands on, or nil.
function AfkPitMath.spotAt(pos: Vector3, origin: Vector3?): number?
	for _, spot in AfkPitMath.layout(origin).spots do
		local rel = pos - spot.center
		local half = spot.size / 2
		if math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y > 0 and rel.Y < 8 then
			return spot.tier
		end
	end
	return nil
end

function AfkPitMath.unlocked(d: any, tier: number): (boolean, string?)
	local t = Config.Tiers[tier]
	if not t then
		return false, "none"
	end
	if t.Pass and not (d.Passes and d.Passes[t.Pass]) then
		return false, "pass"
	end
	local rebirths = (d.Counters and d.Counters.Rebirths) or 0
	if (t.Rebirths or 0) > rebirths then
		return false, "rebirths"
	end
	return true, nil
end

function AfkPitMath.requirement(tier: number, price: number?): string
	local t = Config.Tiers[tier]
	if t.Pass then
		return if price then `R$ {price}` else "Robux"
	elseif (t.Rebirths or 0) > 0 then
		return `{t.Rebirths} Rebirth{if t.Rebirths == 1 then "" else "s"}`
	end
	return "OPEN"
end

function AfkPitMath.perSecond(tier: number, multiplier: number?): number
	local t = Config.Tiers[tier]
	return if t then Config.rate * t.Mult * (multiplier or 1) else 0
end

-- Pays whole units only; the fraction carries to the next tick (a x1.5 spot at 1 a second pays
-- 1, 2, 1, 2 ...), so no rate is ever rounded away.
function AfkPitMath.earn(carry: number, tier: number, multiplier: number, dt: number): (number, number)
	local total = (carry or 0) + AfkPitMath.perSecond(tier, multiplier) * dt
	local whole = math.floor(total)
	return whole, total - whole
end

return AfkPitMath
