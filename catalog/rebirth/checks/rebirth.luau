--!nocheck
-- Rebirth's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
-- The ladder (DigPower's rebirthStep / rebirthMult), the rule, the reset, the multiplier, the save.
return function(ctx)
	local check, Loader, shared, fs = ctx.check, ctx.Loader, ctx.shared, ctx.fs
	local Save = Loader.require(shared.Core.Save)
	local Boosts = Loader.require(shared.Core.Boosts)
	local Game = Loader.require(shared.Config.Game)
	local M = Loader.require(shared.Features.rebirth.RebirthMath)
	local C = Loader.require(shared.Features.rebirth.RebirthConfig)
	local RebirthSave = Loader.require(shared.Features.rebirth.RebirthSave)
	local R = "rebirth: "
	local key = Game.currency.key

	-- the ladder
	check(R .. "the first rungs are written out, then the formula", M.cost(0) == C.First[1].Cost and M.cost(#C.First - 1) == C.First[#C.First].Cost and M.cost(#C.First) == M.niceRound(C.BaseCost))
	local rising = true
	for r = 1, 30 do
		if M.cost(r) <= M.cost(r - 1) then
			rising = false
		end
	end
	check(R .. "every rebirth costs more than the last (30 rungs)", rising)
	check(R .. "formula costs are rounded to 2 figures", M.niceRound(6737) == 6700 and M.niceRound(23580) == 24000 and M.niceRound(55) == 55)
	check(R .. "the multiplier is 1 + every rung's Mult (x1, x2, x3 ...)", M.mult(0) == 1 and M.mult(1) == 1 + C.First[1].Mult and M.mult(#C.First + 2) == M.mult(#C.First) + 2 * C.MultPerRebirth)
	check(R .. "junk rebirth counts read as 0", M.mult(-3) == 1 and M.mult(0 / 0) == 1 and M.cost(nil) == C.First[1].Cost)

	-- the HUD badge's progress ("57%", then READY; nil at Max = no badge)
	local c0 = M.cost(0)
	check(R .. "progress: a whole percent, rounded down", M.progress(0, 0) == 0 and M.progress(0, c0 * 0.576) == 0.57 and M.progress(0, c0 - 1) < 1)
	check(R .. "progress: affordable = 1 (READY), more than enough too", M.progress(0, c0) == 1 and M.progress(0, c0 * 5) == 1)
	check(R .. "progress: maxed out = nil (no badge)", M.progress(C.Max, 10 ^ 12) == nil)
	check(R .. "progress: the HUD entry reads it", fs.readFile("src/features/rebirth/feature.luau"):find('progressAttr = "RebirthProgress"', 1, true) ~= nil)

	-- the rule
	check(R .. "short of the cost: refused with the cost", select(2, M.can(0, C.First[1].Cost - 1)) == "short" and select(3, M.can(0, 0)) == C.First[1].Cost)
	check(R .. "enough: allowed", (M.can(0, C.First[1].Cost)))
	check(R .. "Skip Rebirth waives the cost", (M.can(0, 0, true)) and select(3, M.can(0, 0, true)) == 0)
	check(R .. "nothing past Max, not even for Robux", not M.can(C.Max, math.huge, true) and select(2, M.can(C.Max, 0, true)) == "max")

	-- the rebirth in a save
	local frags = Save.fragments(shared.Features)
	local d = Save.template(frags)
	check(R .. "save field in the template", type(d.Rebirth) == "table" and d.Rebirth.Count == 0)
	d[key] = C.First[1].Cost + 250
	local ok, _, count, cost = M.apply(d, false)
	check(R .. "a rebirth counts, resets the currency and logs the counter", ok and count == 1 and cost == C.First[1].Cost and d.Rebirth.Count == 1 and d[key] == 0 and d.Counters.Rebirths == 1, d[key])
	local okShort, why = M.apply(d, false)
	check(R .. "a second one without the cost is refused and changes nothing", not okShort and why == "short" and d.Rebirth.Count == 1)
	d[key] = 77
	local okSkip = M.apply(d, true)
	check(R .. "Skip Rebirth rebirths without the cost (and still resets)", okSkip and d.Rebirth.Count == 2 and d[key] == 0)
	local keepsPasses = d.Passes ~= nil and d.Counters.Rebirths == 2
	check(R .. "keeps counters and passes", keepsPasses)
	check(R .. "a reset field that is a table becomes {}", (function()
		local t = { Rebirth = { Count = 0 }, Counters = {}, [key] = 5000, Upgrades = { Speed = 3 } }
		local old = C.Resets
		C.Resets = { key, "Upgrades" }
		local res = M.apply(t, true)
		C.Resets = old
		return res and next(t.Upgrades) == nil and t[key] == 0
	end)())

	-- the multiplier joins the stack (the currency only)
	Boosts.addSource("rebirth", M.boost)
	check(R .. "boost: the currency x(1 + rebirths), other kinds x1", math.abs(Boosts.multiplier(d, key, 0) - M.mult(2)) < 1e-9 and M.boost(d, "Xp") == 1)
	Boosts.removeSource("rebirth")

	-- the save
	check(R .. "sanitize repairs junk", RebirthSave.sanitize("x").Count == 0 and RebirthSave.sanitize({ Count = -2 }).Count == 0 and RebirthSave.sanitize({ Count = 4.6 }).Count == 4 and RebirthSave.sanitize({ Count = 0 / 0 }).Count == 0)

	-- the wiring (sources)
	local function src(rel: string): string
		return (string.gsub(fs.readFile(ctx.dir .. "/" .. rel), "\r\n", "\n"))
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local svc = src("server/RebirthService.luau")
	check(R .. "the remote can't ask for a skip (that's the product)", has(svc, "pcall(rebirth, player, false)"))
	check(R .. "one save update does the rule, the reset and the count", has(svc, "RebirthMath.apply(d, skip)") and has(svc, 'ctx.Store.onGrant("SkipRebirth"') and has(svc, 'ctx.Store.onCheck("SkipRebirth"'))
	check(R .. "analytics Rebirth + the cost as a sink", has(svc, 'ctx.Analytics.custom(player, "Rebirth"') and has(svc, 'ctx.Analytics.sink(player, res.cost'))
	local win = src("client/RebirthWindow.luau")
	check(R .. "the window: DigPower's compare (ComparePills + ActionBar), a top-up on the dark button, Skip Rebirth", has(win, "e(ComparePills") and has(win, "e(ActionBar") and has(win, "onDisabledActivated") and has(win, '"StorePrompt", "SkipRebirth"'))
end
