--!nocheck
-- Playtime gifts' checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local M = Loader.require(shared.Features.playtime.PlaytimeMath)
	local PlaytimeSave = Loader.require(shared.Features.playtime.PlaytimeSave)
	local C = M.Config
	local P = "playtime: "

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(P .. "save field Gifts in the template", type(d.Gifts) == "table" and d.Gifts.Seconds == 0 and next(d.Gifts.Claimed) == nil)
	local junk = PlaytimeSave.sanitize({ Day = "x", Seconds = -5, Claimed = { ["2"] = true, ["99"] = true, foo = true, ["3"] = "yes" } })
	check(P .. "sanitize repairs junk", junk.Day == 0 and junk.Seconds == 0 and junk.Claimed["2"] == true and junk.Claimed["99"] == nil and junk.Claimed["3"] == nil)
	check(P .. "sanitize of a non-table is empty", PlaytimeSave.sanitize("nope").Seconds == 0)
	check(P .. "sanitize caps a day", PlaytimeSave.sanitize({ Seconds = 1e9 }).Seconds == 86400)

	-- the config: seven gifts, rising, each a non-empty free reward list of known kinds
	check(P .. "seven gifts", #C.list == 7)
	local rising, known = true, true
	for i, g in C.list do
		if i > 1 and g.minutes <= C.list[i - 1].minutes then
			rising = false
		end
		if type(g.rewards) ~= "table" or #g.rewards == 0 then
			known = false
		end
		RewardMath.load(shared.Features)
		for _, r in g.rewards or {} do
			if not RewardMath.has(r.kind) then
				known = false
			end
		end
	end
	check(P .. "gift minutes rise", rising)
	check(P .. "every reward is a registered kind", known)
	check(P .. "the first gift by 5 minutes, the last at most an hour", C.list[1].minutes <= 5 and C.list[7].minutes <= 60)

	-- the clock
	local day = 20000
	local now = day * 86400 + 3600
	local p = M.empty()
	M.roll(p, now)
	local b, a = M.advance(p, now, 5)
	check(P .. "a tick counts", b == 0 and a == 5)
	local _, a2 = M.advance(p, now, 9999)
	check(P .. "a hitch counts at most maxTick", a2 == 5 + C.maxTick)
	M.advance(p, now, -50)
	check(P .. "a negative tick counts nothing", p.Seconds == 5 + C.maxTick)
	local q = M.empty()
	q.Day, q.Seconds = day - 1, 3000
	local _, after = M.advance(q, day * 86400 + 4, 20)
	check(P .. "a tick across midnight counts only after it", q.Day == day and after == 4)

	-- unlock and claim
	local r = M.empty()
	M.roll(r, now)
	check(P .. "locked at 0", M.state(r, 1) == "locked")
	local ok, why = M.claim(r, 1, now)
	check(P .. "a locked gift is refused", not ok and why == "locked")
	r.Seconds = C.list[2].minutes * 60
	check(P .. "two gifts ready at the 2nd's minutes", M.summary(r, now).ready == 2)
	check(P .. "claim the first", M.claim(r, 1, now) == true and M.state(r, 1) == "claimed")
	local ok2, why2 = M.claim(r, 1, now)
	check(P .. "a gift is claimed once a day", not ok2 and why2 == "claimed")
	for _, bad in { 0, 8, 1.5, "1", nil, -1, 0 / 0 } do
		local okb, whyb = M.claim(r, bad, now)
		check(P .. `a bad index is refused ({tostring(bad)})`, not okb and whyb == "bad")
	end
	check(P .. "a claimed gift resets the next UTC day", (function()
		local okn = M.canClaim(r, 1, now + 86400)
		return not okn and r.Seconds == 0 and next(r.Claimed) == nil
	end)())

	-- crossed: the toast fires once per gift
	local crossed = M.crossed(100, 130)
	check(P .. "crossing 2 MIN fires once", #crossed == 1 and crossed[1] == 1)
	check(P .. "no cross inside a gift's wait", #M.crossed(130, 200) == 0)

	-- summary and the HUD
	local all = M.empty()
	M.roll(all, now)
	all.Seconds = 86400
	for i = 1, 7 do
		all.Claimed[tostring(i)] = true
	end
	local s = M.summary(all, now)
	check(P .. "all claimed: done, nothing left", s.done and s.left == 0 and s.ready == 0 and s.nextIn == nil)
	local fresh = M.empty()
	M.roll(fresh, now)
	check(P .. "next gift in 2:00 on a fresh day", M.summary(fresh, now).nextIn == 120)

	-- words and layout
	check(P .. "clock", M.clock(107) == "1:47" and M.clock(3725) == "1:02:05" and M.clock(0.2) == "0:01")
	check(P .. "label", M.label(1) == "2 MIN")
	local rects = M.grid(1000, 500, 7, 18)
	check(P .. "grid: 4 over 3", rects[4].y == 0 and rects[5].y > 0 and rects[5].x > rects[1].x)
	check(P .. "grid: inside the box", rects[4].x + rects[4].w <= 1000 and rects[7].y + rects[7].h <= 500)
	check(P .. "reasons read", M.reasonText("locked") ~= "Try again" and M.reasonText("??") == "Try again")
end
