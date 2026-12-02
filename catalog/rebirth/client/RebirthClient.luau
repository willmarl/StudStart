--[[
	Rebirth's client start (docs/CONTRACT.md "Client Start"): the same multiplier source as the
	server, so the client's numbers match what the server pays; ctx kept for other uses (the
	window's top-up comes from its `topUp` prop).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RebirthMath = require(Shared.Features.rebirth.RebirthMath)

local RebirthClient = {}

RebirthClient.ctx = nil :: any

function RebirthClient.Start(ctx: any)
	RebirthClient.ctx = ctx
	ctx.Boosts.addSource("rebirth", function(d, kind)
		return RebirthMath.boost(d, kind)
	end)
end

return RebirthClient
