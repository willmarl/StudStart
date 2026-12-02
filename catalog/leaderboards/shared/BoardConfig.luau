--[[
	The world leaderboards' numbers (ported from DigPower's LiveOps.Boards via HarvestHex's
	Config/Leaderboards). All-time, global (OrderedDataStore), a scrolling top 50 on a post in the
	world, 10 bars at a time, with each player's own "Your rank" line under it.

	A board: { Id (saved: renaming it loses the board), Name (the title), Stat, Store (the
	OrderedDataStore: bump _v only to wipe it), Color (the title), Icon (before every value: a
	StudKit icon key, or "robux"), ValueStyle, Enabled? }
	Stat = a core counter key (d.Counters, e.g. "CurrencyEarned"), or
	  "@currency"   the currency balance now (it goes down when spent: usually a counter is better)
	  "@robux"      Robux spent here (Top Spenders). Vault rule: a spenders board needs an opt-out
	                setting ("Show me on Top Spenders"); it's off here until the game has one.
	-- TODO(agent): pick this game's 3 boards (one per stat players brag about: the main
	-- currency earned, the core loop's best counter, rebirths...). Three posts fit the manifest's
	-- footprint (52 studs): widen its world w for more.

	The owner (ctx.Owner.id: the user, or the owning group's owner), Config/Game.admins and Hidden below never go
	on the live boards (their entries are removed on their next visit). Studio's local boards
	(no DataStore access) still show everyone.
	Web analogy: sorted-set keys in Redis (ZADD / ZREVRANGE), refreshed on a timer.
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)

local BoardConfig = {}

BoardConfig.Boards = {
	{ Id = "Earned", Name = "Top " .. Game.currency.name, Stat = "CurrencyEarned", Store = "{{gameSlug}}_Top_Earned_v1", Color = Color3.fromHex("#FFC21A"), Icon = Game.currency.icon, ValueStyle = "gold" },
	{ Id = "Steps", Name = "Top Steps", Stat = "PlateSteps", Store = "{{gameSlug}}_Top_Steps_v1", Color = Color3.fromHex("#3BF24A"), Icon = "star", ValueStyle = "success" },
	{ Id = "Spenders", Name = "Top Spenders", Stat = "@robux", Store = "{{gameSlug}}_Top_Spenders_v1", Color = Color3.fromHex("#D423FA"), Icon = "robux", ValueStyle = "purple", Enabled = false },
}

-- Where the posts stand: the generated world layout's "posts" footprint (the manifest's
-- `world`: a row behind the crates / the game's area, facing the spawn; Shared/Core/World),
-- the enabled boards side by side across its centre, Step apart.
BoardConfig.Step = Vector3.new(16, 0, 0)
local World = require(script.Parent.Parent.Parent.Core.World)
local shown = 0
for _, b in BoardConfig.Boards do
	if b.Enabled ~= false then
		shown += 1
	end
end
BoardConfig.place = World.placeOr("leaderboards", "posts", 0, -36, 52, 10)
-- the first post's centre (7.5 studs up: the face's middle)
BoardConfig.Origin = BoardConfig.place.center + Vector3.new(-(math.max(shown, 1) - 1) / 2 * BoardConfig.Step.X, 7.5, 0)
BoardConfig.Facing = Vector3.new(0, 0, 1) -- the faces look this way
BoardConfig.Size = Vector2.new(12, 15) -- a post's face, studs (wide, tall)

BoardConfig.Top = 50 -- rows read per board, and the rows a post holds (it scrolls)
BoardConfig.Shown = 10 -- bars a post shows at once
BoardConfig.RankPage = 100 -- GetSortedAsync's page (ranks to #100 come with the top-50 read)
BoardConfig.RankDepth = 1000 -- "Your rank" past the top 50: read on while the budget allows
BoardConfig.WriteEvery = 120 -- seconds between a player's changed-score writes (and on leave)
BoardConfig.ReadEvery = 300 -- seconds between top-50 refreshes
BoardConfig.MaxBackoff = 600 -- seconds: an error doubles the wait up to this, keeping the cache
BoardConfig.Refresh = 5 -- seconds between the posts' refills (from the cache: no DataStore calls)

-- Testers kept off the live boards besides the owner: { [userId] = true }.
BoardConfig.Hidden = {}

BoardConfig.byId = {}
for _, b in BoardConfig.Boards do
	BoardConfig.byId[b.Id] = b
end

-- The boards that are on.
function BoardConfig.enabled(): { any }
	local out = {}
	for _, b in BoardConfig.Boards do
		if b.Enabled ~= false then
			table.insert(out, b)
		end
	end
	return out
end

return BoardConfig
