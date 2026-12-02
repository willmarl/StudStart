--[[
	The FREE REWARDS chest's rules, PURE (ported from HarvestHex Shared/CommunityMath).
	  canClaim(state, member, groupId, studio) -> (ok, reason?)
	      reasons: "Claimed", "Coming soon" (no group yet: groupId 0, outside Studio), "Join the group first"
	  claim(d) -> the reward list, or nil when already claimed (sets Claimed FIRST: it pays once)
	The grant itself is Shared/Core/RewardMath (the server applies the list in the same update).
]]

local Config = require(script.Parent.FreeRewardsConfig)

local FreeRewardsMath = {}

function FreeRewardsMath.canClaim(state: any, member: boolean, groupId: number, studio: boolean): (boolean, string?)
	if type(state) == "table" and state.Claimed == true then
		return false, "Claimed"
	end
	local hasGroup = type(groupId) == "number" and groupId > 0
	if not hasGroup and not studio then
		return false, "Coming soon"
	end
	if member ~= true then
		return false, "Join the group first"
	end
	return true, nil
end

function FreeRewardsMath.claim(d: any): { any }?
	d.FreeRewards = d.FreeRewards or { Claimed = false }
	if d.FreeRewards.Claimed == true then
		return nil
	end
	d.FreeRewards.Claimed = true
	return Config.reward
end

return FreeRewardsMath
