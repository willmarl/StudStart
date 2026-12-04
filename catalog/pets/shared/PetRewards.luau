--[[
	Pets' reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "pet", pet = "<PetConfig id>", amount = n? }   n copies (default 1)
	A reward pet always lands, even past pet storage (a reward is never lost; only a bought crate
	checks the room first). The line is keyed (shared/Text "pets.gain"): with a player (the
	server's grant, ctx.player) in that player's language, else the client's own; name(r) is the
	pet's bare name for small slots.
]]

local PetConfig = require(script.Parent.PetConfig)
local PetMath = require(script.Parent.PetMath)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local function name(r: any): string
	local def = PetConfig.byId[r.pet or ""]
	return if def then def.name else "Pet"
end

return {
	pet = {
		apply = function(d, r, ctx)
			local def = PetConfig.byId[r.pet or ""]
			if not def then
				return nil
			end
			local n = math.clamp(math.floor(tonumber(r.amount) or 1), 1, 100)
			for _ = 1, n do
				PetMath.add(d, def.id)
			end
			d.Counters.PetsGot = (d.Counters.PetsGot or 0) + n
			local args = { amount = tostring(n), pet = def.name }
			local player = ctx and ctx.player
			return if player then Loc.forPlayer(player, "pets.gain", args) else Loc.t("pets.gain", args)
		end,
		text = function(r, player)
			local args = { amount = tostring(math.max(1, math.floor(tonumber(r.amount) or 1))), pet = name(r) }
			return if player then Loc.forPlayer(player, "pets.gain", args) else Loc.t("pets.gain", args)
		end,
		name = name,
	},
}
