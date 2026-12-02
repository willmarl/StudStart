--[[
	The friend boost's client start: the same Boosts source as the server, read off the LocalPlayer's
	Friends attribute (the server counts), so the client's numbers (a HUD breakdown, a preview)
	match what the server pays.
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local FriendMath = require(Shared.Features.friendboost.FriendMath)

local FriendBoostClient = {}

function FriendBoostClient.Start(ctx: any)
	local player = Players.LocalPlayer
	ctx.Boosts.addSource("friends", function(_d, kind)
		if kind ~= Game.currency.key then
			return 1
		end
		return FriendMath.multiplier(player:GetAttribute(FriendMath.ATTR) or 0)
	end)
end

return FriendBoostClient
