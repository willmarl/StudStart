--[[
	The wheel's reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "spins", amount = n }   banks n spins (up to SpinConfig.maxBanked)
	Any feature can grant spins with it (the calendar, quests, the free rewards chest).
	A spin is a random roll: a day BOUGHT with Robux should give `paidAs` instead (daily's rule).
]]

local SpinMath = require(script.Parent.SpinMath)

local function text(n: number): string
	return `+{n} {if n == 1 then "Spin" else "Spins"}`
end

return {
	spins = {
		apply = function(d, r, _ctx)
			local n = math.max(0, math.floor(tonumber(r.amount) or 0))
			local added = SpinMath.add(d.Spin, n)
			return if added > 0 then text(added) else "Your spin bank is full"
		end,
		text = function(r)
			return text(math.max(0, math.floor(tonumber(r.amount) or 0)))
		end,
	},
}
