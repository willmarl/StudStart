--[[
	Pets' reward kind (manifest `rewardKinds`; Shared/Core/RewardMath loads it on both sides):
	  { kind = "pet", pet = "<PetConfig id>", amount = n? }   n copies (default 1)
	A reward pet always lands, even past pet storage (a reward is never lost; only a bought crate
	checks the room first).
]]

local PetConfig = require(script.Parent.PetConfig)
local PetMath = require(script.Parent.PetMath)

local function name(r: any): string
	local def = PetConfig.byId[r.pet or ""]
	return if def then def.name else "Pet"
end

return {
	pet = {
		apply = function(d, r, _ctx)
			local def = PetConfig.byId[r.pet or ""]
			if not def then
				return nil
			end
			local n = math.clamp(math.floor(tonumber(r.amount) or 1), 1, 100)
			for _ = 1, n do
				PetMath.add(d, def.id)
			end
			d.Counters.PetsGot = (d.Counters.PetsGot or 0) + n
			return if n == 1 then `+1 {def.name}` else `+{n} {def.name}`
		end,
		text = function(r)
			local n = math.max(1, math.floor(tonumber(r.amount) or 1))
			return `+{n} {name(r)}`
		end,
	},
}
