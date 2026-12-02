--[[
	The Starter Pack's client start: when the server says the one-time offer is due
	(StarterOffer), open its window.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StarterMath = require(Shared.Features.starterpack.StarterMath)

local StarterClient = {}

function StarterClient.Start(ctx: any)
	ctx.Remotes.Event(StarterMath.EVENT).OnClientEvent:Connect(function()
		ctx.App.open("starterpack")
	end)
end

return StarterClient
