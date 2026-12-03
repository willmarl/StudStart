--[[
	The FREE REWARDS chest (ported from HarvestHex Config/Community): a one-time reward for joining
	the game's Roblox group. "Like the Game!" is only ASKED: Roblox has no API that sees a like, and
	rewarding one is engagement manipulation (Roblox policy). The window says so by thanking you
	and paying nothing for it.
]]

local FreeRewardsConfig = {}

-- The studio's Roblox group (the manifest setting `groupId`; 0 = none: the Join row says
-- "Coming soon" and claims are refused on live servers; Studio can simulate a member).
-- TODO(agent): the studio's group id (`lune run add freerewards --set groupId=<id>` or edit here)
FreeRewardsConfig.groupId = tonumber("{{groupId}}") or 0
FreeRewardsConfig.groupName = "{{groupName}}"

-- Once per account (save FreeRewards.Claimed). Core reward kinds (or any installed feature's:
-- spin adds { kind = "spins", amount = 3 }).
-- TODO(agent): this game's reward (worth joining for: a few minutes of play's worth or more)
FreeRewardsConfig.reward = {
	{ kind = "currency", amount = 500 },
	{ kind = "boost", seconds = 15 * 60 },
}

-- seconds between two claims from one player (each may run two web lookups)
FreeRewardsConfig.claimGap = 3

-- the window's words (no paragraphs)
FreeRewardsConfig.text = {
	title = "Free Rewards",
	headline = "FREE REWARD",
	complete = "Complete:",
	like = { title = "Like the Game!", sub = "Tap the thumbs up", button = "Like", done = "Thank you!" },
	join = { title = "Join the Group!", button = "Join", done = "Joined!", soon = "Coming soon" },
	-- the station in the world (shared/FreeStation): the plate's label, its sub once claimed,
	-- the badge over the chest while unclaimed
	station = { title = "FREE REWARDS", sub = "Like + join the group", claimed = "Claimed", badge = "FREE!" },
}

return FreeRewardsConfig
