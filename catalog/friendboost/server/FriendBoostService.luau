--[[
	The friend boost's server (ported from HarvestHex Common/BoostService's friend half). Counts
	each player's Roblox friends in this server (player:IsFriendsWith, pcall, cached per pair; a
	failed call is asked again next time), sets the Friends attribute (0..MAX: the HUD badge and the
	client's Boosts source) and adds the currency multiplier source "friends" to Core/Boosts.

	A Boosts source sees only the save (d), not the player, so the server keeps the count by save
	table (a weak map from d to the count: the save table is the same object all session).
	Recounted when anyone joins or leaves. Dev: friends (value n = fake friends; -1 = the real count).
	Web analogy: a referral bonus computed from the friends graph of who's online.
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local FriendMath = require(Shared.Features.friendboost.FriendMath)

local FriendBoostService = {}

function FriendBoostService.Start(ctx: any)
	local counts: { [Player]: number } = {}
	local devCounts: { [Player]: number } = {}
	local cache: { [string]: boolean } = {} -- "lowId:highId" -> friends?
	local bySave = setmetatable({}, { __mode = "k" }) :: { [any]: number }

	local function areFriends(a: Player, b: Player): boolean
		local lo, hi = math.min(a.UserId, b.UserId), math.max(a.UserId, b.UserId)
		local key = `{lo}:{hi}`
		if cache[key] ~= nil then
			return cache[key]
		end
		local ok, yes = pcall(function()
			return a:IsFriendsWith(b.UserId)
		end)
		if ok then
			cache[key] = yes == true
		end
		return ok and yes == true
	end

	local function friendsOf(player: Player): number
		return FriendMath.count(devCounts[player] or counts[player] or 0)
	end

	local function publish(player: Player)
		local n = friendsOf(player)
		local d = ctx.Data.Get(player)
		if d then
			bySave[d] = n
		end
		if player:GetAttribute(FriendMath.ATTR) ~= n then
			player:SetAttribute(FriendMath.ATTR, n)
		end
	end

	local function refresh()
		local list = Players:GetPlayers()
		for _, player in list do
			local n = 0
			for _, other in list do
				if other ~= player and other.Parent == Players and player.Parent == Players and areFriends(player, other) then
					n += 1
				end
			end
			counts[player] = n
			publish(player)
		end
	end

	ctx.Boosts.addSource("friends", function(d, kind)
		if kind ~= Game.currency.key then
			return 1
		end
		return FriendMath.multiplier(bySave[d] or 0)
	end)

	ctx.Dev.register("friends", function(player, value)
		local n = tonumber(value)
		devCounts[player] = if n and n == n and n >= 0 then FriendMath.count(n) else nil
		publish(player)
		local d = ctx.Data.Get(player)
		return {
			Ok = true,
			Friends = friendsOf(player),
			Multiplier = if d then ctx.Boosts.multiplier(d, Game.currency.key) else nil,
		}
	end)

	ctx.Data.OnLoaded(function(player)
		publish(player)
		task.spawn(refresh)
	end)
	Players.PlayerAdded:Connect(function()
		task.spawn(refresh)
	end)
	Players.PlayerRemoving:Connect(function(player)
		counts[player] = nil
		devCounts[player] = nil
		task.defer(refresh)
	end)
end

return FriendBoostService
