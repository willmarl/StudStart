--!nocheck
-- The FREE REWARDS chest's checks (ported from HarvestHex tools/checks/live_community's chest
-- half): the claim rules, once per account, the reward grants, Like never pays, the group setting.
return function(ctx)
	local check, Loader, shared, fs, dir = ctx.check, ctx.Loader, ctx.shared, ctx.fs, ctx.dir
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Game = Loader.require(shared.Config.Game)
	local Config = Loader.require(shared.Features.freerewards.FreeRewardsConfig)
	local FreeRewardsMath = Loader.require(shared.Features.freerewards.FreeRewardsMath)
	local FreeRewardsSave = Loader.require(shared.Features.freerewards.FreeRewardsSave)
	local T = "freerewards: "

	local d = Save.template(Save.fragments(shared.Features))
	check(T .. "save field in the template", type(d.FreeRewards) == "table" and d.FreeRewards.Claimed == false)
	check(T .. "sanitize: only a real true counts", FreeRewardsSave.sanitize({ Claimed = "yes" }).Claimed == false and FreeRewardsSave.sanitize({ Claimed = true }).Claimed == true)
	check(T .. "groupId is a number (the setting substituted)", type(Config.groupId) == "number")

	-- the rules
	check(T .. "a member may claim (a group set)", FreeRewardsMath.canClaim({ Claimed = false }, true, 123, false))
	check(T .. "not a member: join first", select(2, FreeRewardsMath.canClaim({ Claimed = false }, false, 123, false)) == "Join the group first")
	check(T .. "no group live: coming soon", select(2, FreeRewardsMath.canClaim({ Claimed = false }, true, 0, false)) == "Coming soon")
	check(T .. "no group in Studio: a simulated member may claim", FreeRewardsMath.canClaim({ Claimed = false }, true, 0, true))
	check(T .. "claimed: refused", select(2, FreeRewardsMath.canClaim({ Claimed = true }, true, 123, true)) == "Claimed")

	-- once per account, and it pays
	RewardMath.load(shared.Features)
	local before = d[Game.currency.key]
	local list = FreeRewardsMath.claim(d)
	check(T .. "the first claim returns the reward and marks it claimed", list == Config.reward and d.FreeRewards.Claimed == true)
	RewardMath.apply(d, list, { now = 1 })
	local paid = 0
	for _, r in Config.reward do
		if r.kind == "currency" then
			paid += r.amount
		end
	end
	check(T .. "the reward grants", d[Game.currency.key] - before == paid)
	check(T .. "a second claim gives nothing", FreeRewardsMath.claim(d) == nil)
	local kindsOk = #Config.reward > 0
	for _, r in Config.reward do
		if not RewardMath.has(r.kind) then
			kindsOk = false
		end
	end
	check(T .. "every reward is a known kind", kindsOk)

	-- Like is only an ask: the server never reads it, the window never sends it
	local server = fs.readFile(dir .. "/server/FreeRewardsService.luau")
	local window = fs.readFile(dir .. "/client/FreeRewardsWindow.luau")
	check(T .. "the server never rewards a like", not string.find(server, "Like", 1, true) and not string.find(server, "liked", 1, true))
	check(T .. "the Like button sends nothing to the server", not string.find(window, "FireServer", 1, true))
end
