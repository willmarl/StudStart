--[[
	Pets' client start (docs/CONTRACT.md "Client Start"): the same Boosts source as the server (so
	the client's numbers match what the server pays), and the pets that follow players.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PetMath = require(Shared.Features.pets.PetMath)

local PetsClient = {}

function PetsClient.Start(ctx: any)
	ctx.Boosts.addSource("pets", function(d, kind)
		return PetMath.boost(d, kind)
	end)
	require(script.Parent.PetFollow).Start()
end

return PetsClient
