--[[
	Hello's reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "waves", amount = n }   adds n waves (the HelloWaves product grants it)
	Its line "+10 Waves" is a keyed sentence (shared/Text "hello.plusWaves"): with a player (the
	server's grant: ctx.player) in that player's language (Loc.forPlayer), else Loc.t.
]]

local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local function text(n: number, player: any?): string
	local args = { tostring(n) }
	return if player then Loc.forPlayer(player, "hello.plusWaves", args) else Loc.t("hello.plusWaves", args)
end

return {
	waves = {
		apply = function(d, r, ctx)
			local n = math.max(0, math.floor(tonumber(r.amount) or 0))
			d.Hello.Waves += n
			d.Counters.Waves = (d.Counters.Waves or 0) + n
			return text(n, ctx and ctx.player)
		end,
		text = function(r, player)
			return text(math.floor(tonumber(r.amount) or 0), player)
		end,
	},
}
