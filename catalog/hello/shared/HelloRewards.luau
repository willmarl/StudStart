--[[
	Hello's reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "waves", amount = n }   adds n waves (the HelloWaves product grants it)
]]

return {
	waves = {
		apply = function(d, r, _ctx)
			local n = math.max(0, math.floor(tonumber(r.amount) or 0))
			d.Hello.Waves += n
			d.Counters.Waves = (d.Counters.Waves or 0) + n
			return `+{n} Waves`
		end,
		text = function(r)
			return `+{r.amount or 0} Waves`
		end,
	},
}
