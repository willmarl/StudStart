--[[
	Rebirth's numbers (ported from DigPower's Config/Rebirth). A rebirth costs {{currency}}: you need
	the cost, the save fields in `Resets` go back to zero, and the rebirth adds `Mult` to your
	permanent {{currency}} multiplier (a Core/Boosts source, so every payout gets it).

	The ladder is data: `First` lists the first rungs written out, in order, and the formula takes
	over after them. With F = #First and r = rebirths done so far:
	  rebirth r + 1 costs  First[r + 1].Cost, or BaseCost x CostGrowth ^ (r - F)  (rounded to 2 figures)
	  and adds             First[r + 1].Mult, or MultPerRebirth
	So with Mult 1 everywhere the multiplier runs x1, x2, x3 ... (x(1 + rebirths)).
	An easy first rung a few minutes in is the hook (DigPower: the first rebirth at ~3 min, the
	second at ~25-45 min); tune with a pacing bot, not by feel.

	Max: no rebirth (paid or the Skip Rebirth product) takes you past this many.
	-- TODO(agent): set the ladder from this game's income (pacing), and what a rebirth resets.
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)

local RebirthConfig = {}

-- The first rungs: Cost ({{currency}}), Mult (added to the multiplier).
RebirthConfig.First = {
	{ Cost = 1000, Mult = 1 },
	{ Cost = 10000, Mult = 1 },
	{ Cost = 50000, Mult = 1 },
}
-- Then the formula (counted from the first rebirth after First):
RebirthConfig.BaseCost = 200000
RebirthConfig.CostGrowth = 3.5
RebirthConfig.MultPerRebirth = 1
RebirthConfig.Max = 100

-- The save fields a rebirth resets (a number -> 0, a table -> {}). The currency always; add this
-- game's "level", "upgrades" and the like. Counters, passes, pets and the rebirth count are kept.
RebirthConfig.Resets = { Game.currency.key }

return RebirthConfig
