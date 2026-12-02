--[[
	The friend boost's rules, PURE (ported from HarvestHex Shared/BoostMath's friend half and
	Config/Boosts.friends). Roblox friends in the same server each add `per` to the currency
	multiplier, at most `max` counted. Shown as a "+N%" bonus, never marketed as a multiplier.

	  FriendMath.count(n) -> 0..max (whole, clamped; junk is 0)
	  FriendMath.multiplier(n) -> 1 + per * count(n)       (the Boosts source's value)
	  FriendMath.percent(n) -> "+20%"
	  FriendMath.ATTR = "Friends"   the player attribute (the server sets it; the client's Boosts
	                                source and the HUD badge read it)
]]

local FriendMath = {}

FriendMath.PER = tonumber("{{per}}") or 0.10
FriendMath.MAX = math.floor(tonumber("{{max}}") or 5)
FriendMath.ATTR = "Friends"

function FriendMath.count(n: any): number
	local x = tonumber(n)
	if x == nil or x ~= x or x == math.huge or x == -math.huge then
		return 0
	end
	return math.clamp(math.floor(x), 0, FriendMath.MAX)
end

function FriendMath.multiplier(n: any): number
	return 1 + FriendMath.PER * FriendMath.count(n)
end

function FriendMath.percent(n: any): string
	return `+{math.floor(FriendMath.PER * FriendMath.count(n) * 100 + 0.5)}%`
end

return FriendMath
