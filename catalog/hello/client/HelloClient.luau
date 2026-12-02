--[[
	Hello's client start (docs/CONTRACT.md "Client Start"): the same multiplier source as the
	server, so the client's numbers (a HUD breakdown, a preview) match what the server pays.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HelloMath = require(Shared.Features.hello.HelloMath)

local HelloClient = {}

function HelloClient.Start(ctx: any)
	ctx.Boosts.addSource("hello", function(d, kind)
		return HelloMath.boost(d, kind)
	end)
end

return HelloClient
