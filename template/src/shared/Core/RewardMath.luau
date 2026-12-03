--[[
	Rewards, the pure half: one typed "grant" endpoint every reward source posts to (daily
	calendar, quests, gifts, codes, the Foo plate...). A reward list is { { kind = ..., ... } }.
	Each kind has a handler: apply(d, r, ctx) changes the save and returns a line for the
	player ("+50 Coins"); text(r, player?) previews it without granting. A line is a keyed
	sentence (Config/Text, docs/localization.md): with a player in that player's language (the
	server; apply passes ctx.player), else the client's own language. PURE: the server's Core/Rewards
	wraps it in a save update; the client and the checks use text().

	Core kinds:
	  currency  { kind = "currency", amount = n }           the soft currency (Config/Game)
	  boost     { kind = "boost", boost = "Coins", seconds = n }   x2 of that kind for n seconds
	  counter   { kind = "counter", key = "X", amount = n }  adds to a Counter (rarely a reward)
	Features add kinds in a shared module named in their manifest `rewardKinds` (it returns
	{ [kind] = { apply = fn, text = fn } }); loaded on first use, on both sides.
]]

local Game = require(script.Parent.Parent.Config.Game)
local Features = require(script.Parent.Features)
local Boosts = require(script.Parent.Boosts)
local Format = require(script.Parent.Parent.UI.StudKit.Core.Format)
local Loc = require(script.Parent.Loc)

local RewardMath = {}

export type Handler = { apply: (d: any, r: any, ctx: any) -> string?, text: (r: any, player: any?) -> string, name: ((r: any) -> string)? }

local kinds: { [string]: Handler } = {}
local loaded = false

-- The lines are keyed (Config/Text "core.*", docs/localization.md): with a player (the server's
-- grant lines, ctx.player) in that player's language, else Loc.t (the client's own language;
-- English on the server and in Lune).
kinds.currency = {
	apply = function(d, r, ctx)
		local n = math.max(0, math.floor(tonumber(r.amount) or 0))
		d[Game.currency.key] += n
		return RewardMath.text(r, ctx.player)
	end,
	text = function(r, player)
		local args = { amount = Format.commas(math.floor(tonumber(r.amount) or 0)), currency = Game.currency.name }
		return if player then Loc.forPlayer(player, "core.currencyGain", args) else Loc.t("core.currencyGain", args)
	end,
}
kinds.boost = {
	apply = function(d, r, ctx)
		Boosts.addTimed(d, r.boost or Game.currency.key, math.max(0, tonumber(r.seconds) or 0), ctx.now)
		return RewardMath.text(r, ctx.player)
	end,
	text = function(r, player)
		-- "x2 Coins for 1 h" (whole hours) / "x2 Coins for 30 min"
		local m = math.floor((tonumber(r.seconds) or 0) / 60)
		local boost = r.boost or Game.currency.name
		if m >= 60 and m % 60 == 0 then
			local hours = { boost = boost, n = tostring(m // 60) }
			return if player then Loc.forPlayer(player, "core.boostForHours", hours) else Loc.t("core.boostForHours", hours)
		end
		local minutes = { boost = boost, n = tostring(m) }
		return if player then Loc.forPlayer(player, "core.boostForMinutes", minutes) else Loc.t("core.boostForMinutes", minutes)
	end,
}
kinds.counter = {
	apply = function(d, r, ctx)
		local key = tostring(r.key)
		d.Counters[key] = (d.Counters[key] or 0) + (tonumber(r.amount) or 0)
		return RewardMath.text(r, ctx.player)
	end,
	text = function(r, player)
		local args = { amount = tostring(r.amount or 0), counter = tostring(r.key) }
		return if player then Loc.forPlayer(player, "core.counterGain", args) else Loc.t("core.counterGain", args)
	end,
}

-- Adds (or replaces) a kind. Prefer the manifest's `rewardKinds` module (loaded on both sides).
function RewardMath.register(kind: string, handler: Handler)
	assert(type(handler.apply) == "function" and type(handler.text) == "function", "a reward kind needs apply and text")
	kinds[kind] = handler
end

-- Loads every installed feature's rewardKinds modules once. `featuresFolder` is for the checks.
function RewardMath.load(featuresFolder: any?)
	if loaded then
		return
	end
	loaded = true
	local folder = featuresFolder or script.Parent.Parent:FindFirstChild("Features")
	for _, id in Features.list() do
		for _, name in (Features.get(id).rewardKinds or {}) do
			local mod = require(folder:WaitForChild(id):WaitForChild(name))
			for kind, handler in mod do
				RewardMath.register(kind, handler)
			end
		end
	end
end

function RewardMath.has(kind: string): boolean
	RewardMath.load()
	return kinds[kind] ~= nil
end

-- One reward's player-facing text (no grant). `player` (server side): in that player's
-- language (Loc.forPlayer); without it the client's own language (Loc.t), English on the server.
function RewardMath.text(r: any, player: any?): string
	RewardMath.load()
	local h = kinds[r.kind]
	return if h then h.text(r, player) else `?{tostring(r.kind)}`
end

-- A reward's bare name when its kind has one (a pet: "Lava Pup"), for small slots; else nil.
-- (Never strip a prefix off text(): the prefix is translated.)
function RewardMath.name(r: any): string?
	RewardMath.load()
	local h: any = kinds[r.kind]
	if h and type(h.name) == "function" then
		return h.name(r)
	end
	return nil
end

-- The lines for a whole list (previews: calendar cards, quest rows); `player` as in text().
function RewardMath.lines(list: { any }, player: any?): { string }
	local out = {}
	for _, r in list do
		table.insert(out, RewardMath.text(r, player))
	end
	return out
end

-- Grants a list into the save. ctx = { now, rand?, player? }. Returns (lines, currencyGained).
-- An unknown kind is skipped (and reported), never an error mid-grant.
function RewardMath.apply(d: any, list: { any }, ctx: any): ({ string }, number)
	RewardMath.load()
	local lines, before = {}, d[Game.currency.key]
	ctx = ctx or {}
	ctx.now = ctx.now or os.time()
	for _, r in list do
		local h = kinds[r.kind]
		if h then
			local line = h.apply(d, r, ctx)
			if line then
				table.insert(lines, line)
			end
		else
			warn(`RewardMath: unknown reward kind {tostring(r.kind)}`)
		end
	end
	return lines, d[Game.currency.key] - before
end

return RewardMath
