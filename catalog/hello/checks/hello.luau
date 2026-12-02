--!nocheck
-- Hello's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Boosts = Loader.require(shared.Core.Boosts)
	local Game = Loader.require(shared.Config.Game)
	local HelloMath = Loader.require(shared.Features.hello.HelloMath)
	local HelloSave = Loader.require(shared.Features.hello.HelloSave)
	local H = "hello: "

	local frags = Save.fragments(shared.Features)
	local d = Save.template(frags)
	check(H .. "save field in the template", type(d.Hello) == "table" and d.Hello.Waves == 0)
	check(H .. "sanitize repairs junk", HelloSave.sanitize("x").Waves == 0 and HelloSave.sanitize({ Waves = -3 }).Waves == 0)

	local now = 10 * 86400 + 5
	check(H .. "ready on a new day", HelloMath.ready(d.Hello, now))
	local paid, rewards = HelloMath.wave(d, now)
	check(H .. "the first wave pays", paid and rewards[1].kind == "currency" and rewards[1].amount == HelloMath.REWARD)
	check(H .. "not ready again the same day", not HelloMath.ready(d.Hello, now + 60))
	local paid2 = HelloMath.wave(d, now + 60)
	check(H .. "a second wave the same day is free", not paid2 and d.Hello.Waves == 2)
	check(H .. "ready the next UTC day", HelloMath.ready(d.Hello, now + 86400))

	RewardMath.load(shared.Features)
	check(H .. "reward kind 'waves' registered", RewardMath.has("waves"))
	local lines = RewardMath.apply(d, { { kind = "waves", amount = 10 } }, { now = now })
	check(H .. "waves reward grants", d.Hello.Waves == 12 and lines[1] == "+10 Waves", lines[1])

	check(H .. "boost +1% per wave, capped at +10%", HelloMath.boost(d, Game.currency.key) == 1.10)
	Boosts.addSource("hello", HelloMath.boost)
	check(H .. "boost joins the stack", math.abs(Boosts.multiplier(d, Game.currency.key, now) - 1.10) < 1e-9)
	Boosts.removeSource("hello")
end
