--[[
	The wheel's reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "spins", amount = n }   banks n spins (up to SpinConfig.maxBanked)
	Any feature can grant spins with it (the calendar, quests, the free rewards chest).
	A spin is a random roll: a day BOUGHT with Robux should give `paidAs` instead (daily's rule).
]]

local SpinMath = require(script.Parent.SpinMath)

local text = SpinMath.plusText -- (keyed: with a player, in that player's language)

return {
	spins = {
		apply = function(d, r, ctx)
			local n = math.max(0, math.floor(tonumber(r.amount) or 0))
			local added = SpinMath.add(d.Spin, n)
			return if added > 0 then text(added, ctx and ctx.player) else "Your spin bank is full"
		end,
		text = function(r, player)
			return text(math.max(0, math.floor(tonumber(r.amount) or 0)), player)
		end,
	},
}
