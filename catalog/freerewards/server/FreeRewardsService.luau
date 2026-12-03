--[[
	The FREE REWARDS chest's server (ported from HarvestHex Hub/Services/CommunityService). A
	one-time reward for joining the game's Roblox group; liking the game is only asked for in the
	window (nothing here reads it).

	  FreeRewardsClaim () -> { Ok, Reason?, Code?, Lines? }     no argument is read
	      One call per claimGap seconds and one at a time; claimed already -> refused before any
	      web lookup; then membership ON THE SERVER (isMember); then ONE save update checks again
	      (FreeRewardsMath.canClaim) and grants (claim sets Claimed first). Once per account.
	isMember: Studio's simulation first (dev "group"); groupId 0 = nobody; else
	Player:IsInGroupAsync (pcall), and if that says no GroupService:GetGroupsAsync (not cached,
	so a join made this session counts). A failed lookup is "not a member".
	The station (it replaced the old top-right HUD button: a place in the world players walk to):
	builds Shared FreeStation into workspace.FreeRewards (the chest, the plate, its label and badge)
	in the feature's world footprint, and watches the plate on the server (a light poll, POLL
	seconds): a character's root over it sets the player attribute FreeRewardsOnPad
	(FreeStation.PAD_ATTR) true, off it false (FreeStation.sync); client/FreeRewardsClient opens the
	window on the step on. On the server so the smoke test can walk onto it.
	Attributes: FreeRewardsOpen (true until claimed), FreeRewardsClaimed (each client dims its own
	view of the station), FreeRewardsOnPad, GroupSim (Studio: the simulated membership, for the
	window).
	Analytics: FreeRewardsClaim, the currency as the "FreeRewards" source. Dev: group, freeRewardsReset.
	Web analogy: a POST /claim that re-checks the user's org membership with the identity
	provider before it writes, inside one DB transaction.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local Config = require(Shared.Features.freerewards.FreeRewardsConfig)
local FreeRewardsMath = require(Shared.Features.freerewards.FreeRewardsMath)
local FreeStation = require(Shared.Features.freerewards.FreeStation)

local FreeRewardsService = {}

local STUDIO = RunService:IsStudio()
local CODES = { Claimed = "claimed", ["Coming soon"] = "soon", ["Join the group first"] = "join" }
local POLL = 0.2 -- seconds between two looks at who stands on the plate

-- Sets FreeRewardsOnPad on every player whose character stands on the plate (and clears it).
local function watchPlate()
	while true do
		task.wait(POLL)
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			FreeStation.sync(player, if root then root.Position else nil)
		end
	end
end

function FreeRewardsService.Start(ctx: any)
	FreeStation.build().Parent = workspace
	task.spawn(watchPlate)
	local sim: { [Player]: boolean? } = {}
	local busy: { [Player]: boolean } = {}
	local lastCall: { [Player]: number } = {}

	local function mark(player: Player)
		local d = ctx.Data.Get(player)
		if d then
			local claimed = d.FreeRewards.Claimed == true
			player:SetAttribute("FreeRewardsOpen", not claimed)
			player:SetAttribute("FreeRewardsClaimed", claimed)
		end
	end

	local function isMember(player: Player): boolean
		if STUDIO and sim[player] ~= nil then
			return sim[player] == true
		end
		local groupId = Config.groupId
		if type(groupId) ~= "number" or groupId <= 0 then
			return false
		end
		local ok, member = pcall(function()
			return player:IsInGroupAsync(groupId)
		end)
		if ok and member == true then
			return true
		end
		local ok2, groups = pcall(function()
			return GroupService:GetGroupsAsync(player.UserId)
		end)
		if ok2 and type(groups) == "table" then
			for _, g in groups do
				if type(g) == "table" and g.Id == groupId then
					return true
				end
			end
		end
		return false
	end

	local function claim(player: Player): any
		local now = os.clock()
		if now - (lastCall[player] or -math.huge) < Config.claimGap then
			return { Ok = false, Code = "wait", Reason = "One moment..." }
		end
		lastCall[player] = now
		if busy[player] then
			return { Ok = false, Code = "busy", Reason = "One moment..." }
		end
		local d = ctx.Data.Get(player)
		if not d then
			return { Ok = false, Code = "loading", Reason = "Still loading" }
		elseif d.FreeRewards.Claimed then
			return { Ok = false, Code = "claimed", Reason = "Claimed" } -- (before any web lookup)
		end
		busy[player] = true
		local ok, member = pcall(isMember, player) -- (yields: the web lookups)
		busy[player] = nil
		member = ok and member == true
		local res = ctx.Data.Update(player, function(save)
			local can, why = FreeRewardsMath.canClaim(save.FreeRewards, member, Config.groupId, STUDIO)
			if not can then
				return { ok = false, why = why }
			end
			local list = FreeRewardsMath.claim(save)
			if not list then
				return { ok = false, why = "Claimed" }
			end
			local lines, gained = RewardMath.apply(save, list, { now = os.time(), player = player })
			return { ok = true, lines = lines, gained = gained, balance = save[Game.currency.key] }
		end)
		if not res then
			return { Ok = false, Code = "loading", Reason = "Still loading" }
		elseif not res.ok then
			return { Ok = false, Code = CODES[res.why] or "loading", Reason = res.why or "Still loading" }
		end
		ctx.Analytics.custom(player, "FreeRewardsClaim", 1)
		if res.gained > 0 then
			ctx.Analytics.source(player, res.gained, res.balance, "FreeRewards", "Onboarding")
			ctx.Notify.gain(player, res.gained)
		end
		mark(player)
		return { Ok = true, Lines = res.lines, Gained = res.gained }
	end
	ctx.Remotes.Function("FreeRewardsClaim").OnServerInvoke = claim

	ctx.Dev.register("group", function(player, value)
		local v = if type(value) == "boolean" then value else nil
		sim[player] = v
		player:SetAttribute("GroupSim", v)
		lastCall[player] = nil
		return { Ok = true, Member = v }
	end)
	ctx.Dev.register("freeRewardsReset", function(player)
		ctx.Data.Update(player, function(d)
			d.FreeRewards.Claimed = false
		end)
		lastCall[player] = nil
		mark(player)
		return { Ok = true }
	end)
	-- (smoke scripts: a claim through the same code as the window's Claim)
	ctx.Dev.register("freeRewardsClaim", function(player)
		lastCall[player] = nil
		return claim(player)
	end)

	ctx.Data.OnLoaded(mark)
	Players.PlayerRemoving:Connect(function(player)
		sim[player] = nil
		busy[player] = nil
		lastCall[player] = nil
	end)
end

return FreeRewardsService
