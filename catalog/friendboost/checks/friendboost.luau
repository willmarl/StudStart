--!nocheck
-- The friend boost's checks (ported from HarvestHex tools/checks/live_boosts' friend half): the
-- count's clamp, the multiplier, the "+N%" text, the source joins the one stack, the wiring.
return function(ctx)
	local check, Loader, shared, fs, dir = ctx.check, ctx.Loader, ctx.shared, ctx.fs, ctx.dir
	local Boosts = Loader.require(shared.Core.Boosts)
	local Save = Loader.require(shared.Core.Save)
	local Game = Loader.require(shared.Config.Game)
	local FriendMath = Loader.require(shared.Features.friendboost.FriendMath)
	local T = "friendboost: "

	check(T .. "settings substituted (per, max)", FriendMath.PER > 0 and FriendMath.MAX >= 1)
	check(T .. "count clamps to 0..MAX", FriendMath.count(-3) == 0 and FriendMath.count(99) == FriendMath.MAX and FriendMath.count(2.7) == 2 and FriendMath.count(0 / 0) == 0)
	check(T .. "no friends: no boost", FriendMath.multiplier(0) == 1)
	check(T .. "two friends: +2 x per", math.abs(FriendMath.multiplier(2) - (1 + 2 * FriendMath.PER)) < 1e-9)
	check(T .. "capped at MAX friends", FriendMath.multiplier(50) == FriendMath.multiplier(FriendMath.MAX))
	check(T .. "the text is a +N% bonus", FriendMath.percent(2) == `+{math.floor(FriendMath.PER * 200 + 0.5)}%` and FriendMath.percent(0) == "+0%")

	-- the source joins the one multiplier stack (as the client adds it)
	local d = Save.template(Save.fragments(shared.Features))
	local n = 3
	Boosts.addSource("friends", function(_d, kind)
		return if kind == Game.currency.key then FriendMath.multiplier(n) else 1
	end)
	check(T .. "the stack multiplies the currency", math.abs(Boosts.multiplier(d, Game.currency.key, 1) - FriendMath.multiplier(3)) < 1e-9)
	check(T .. "other kinds untouched", Boosts.multiplier(d, "Xp", 1) == 1)
	Boosts.removeSource("friends")

	-- the wiring: both sides add the same source; the server counts with IsFriendsWith (pcall)
	local server = fs.readFile(dir .. "/server/FriendBoostService.luau")
	local client = fs.readFile(dir .. "/client/FriendBoostClient.luau")
	check(T .. "the server adds the 'friends' source", string.find(server, 'addSource("friends"', 1, true) ~= nil)
	check(T .. "the client adds the same source", string.find(client, 'addSource("friends"', 1, true) ~= nil)
	check(T .. "IsFriendsWith is called in a pcall", string.find(server, "pcall(function()\n\t\t\treturn a:IsFriendsWith", 1, true) ~= nil)
end
