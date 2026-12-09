--!nocheck
-- Quests' checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Features = Loader.require(shared.Core.Features)
	local M = Loader.require(shared.Features.quests.QuestMath)
	local QuestSave = Loader.require(shared.Features.quests.QuestSave)
	local C = M.Config
	local Q = "quests: "

	-- the "Quest complete!" toast: the done-and-unclaimed count going up while the player is here
	check(Q .. "toast: a quest finishing toasts", M.newlyDone(0, 1) and M.newlyDone(1, 3))
	check(Q .. "toast: not on join, not on a claim, not when nothing changed", not M.newlyDone(nil, 2) and not M.newlyDone(2, 1) and not M.newlyDone(1, 1))
	check(Q .. "toast: fixed text, no emoji", type(M.Notice) == "string" and M.Notice ~= "" and utf8.len(M.Notice) == #M.Notice)

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(Q .. "save field Quests in the template", type(d.Quests) == "table" and d.Quests.Day == 0 and #d.Quests.Daily == 0)
	check(Q .. "sanitize: junk -> empty", QuestSave.sanitize("x").Day == 0 and QuestSave.sanitize({ Daily = "x", Day = 5 }).Day == 0)
	local dup = { Day = 9, Daily = { { Kind = "Plate", Target = 5, Start = 0 }, { Kind = "Plate", Target = 5, Start = 0 } } }
	check(Q .. "sanitize drops a set with a repeated kind", QuestSave.sanitize(dup).Day == 0)
	local good = { Day = 9, Week = 2, Days = 4, Bonus = true, Daily = { { Kind = "Plate", Target = 5, Start = -5, Claimed = true } }, Weekly = {} }
	local s = QuestSave.sanitize(good)
	check(Q .. "sanitize keeps a clean set", s.Day == 9 and s.Days == 4 and s.Bonus == true and s.Daily[1].Claimed == true and s.Daily[1].Start == -5)

	-- the config
	local ids, rewardsOk = {}, true
	RewardMath.load(shared.Features)
	for _, kind in C.Kinds do
		check(Q .. `kind {kind.Id} unique`, not ids[kind.Id])
		ids[kind.Id] = true
		check(Q .. `kind {kind.Id} has a stat, weight and both periods`, type(kind.Stat) == "string" and (kind.Weight or 0) > 0 and kind.Daily and kind.Weekly)
		check(Q .. `kind {kind.Id}: unit known`, kind.Unit == "PerDay" or kind.Unit == "Minutes" or kind.Unit == "Count")
	end
	for _, period in C.PeriodOrder do
		for i = 1, C.Periods[period].Count do
			local list = C.Rewards[period][i]
			if type(list) ~= "table" or #list == 0 then
				rewardsOk = false
			end
			for _, r in list or {} do
				if not RewardMath.has(r.kind) then
					rewardsOk = false
				end
			end
		end
	end
	for _, r in C.DailyBonus do
		if not RewardMath.has(r.kind) then
			rewardsOk = false
		end
	end
	check(Q .. "every slot pays a list of registered reward kinds", rewardsOk)

	-- periods: weeks start Monday 00:00 UTC
	local monday = 1764547200 -- (2025-12-01 00:00 UTC, a Monday)
	check(Q .. "a week starts Monday", M.week(monday) == M.week(monday + 6 * 86400 + 86399) and M.week(monday - 1) == M.week(monday) - 1)
	check(Q .. "endsAt", M.endsAt("Daily", M.day(monday)) == monday + 86400 and M.endsAt("Weekly", M.week(monday)) == monday + 7 * 86400)

	-- picks: deterministic, no repeats, only installed features' kinds
	local ctxA = M.context(d)
	local a1 = M.pick(123, "Daily", 500, ctxA)
	local a2 = M.pick(123, "Daily", 500, ctxA)
	check(Q .. "picks are deterministic", table.concat(a1, ",") == table.concat(a2, ","))
	local seen, repeats = {}, false
	for _, id in M.pick(123, "Weekly", 70, ctxA) do
		if seen[id] then
			repeats = true
		end
		seen[id] = true
	end
	check(Q .. "a set never repeats a kind", not repeats)
	local leaked = false
	for n = 1, 40 do
		for _, id in M.pick(n * 7919, "Daily", n, ctxA) do
			local kind = C.ById[id]
			if kind.Feature and not Features.has(kind.Feature) then
				leaked = true
			end
		end
	end
	check(Q .. "a kind of a feature not installed is never picked", not leaked)
	check(Q .. "a set is at most its count", #a1 <= C.Periods.Daily.Count and #a1 >= 1)

	-- targets scale from your own average with floors
	local fresh = M.context({ Counters = {}, Quests = { Days = 0 } })
	check(Q .. "a fresh player gets the fallback target", M.target("Plate", "Daily", fresh) == M.nice(math.max(C.ById.Plate.Daily.Min, C.ById.Plate.Daily.Share * C.Fallback.PlateSteps.PerDay)))
	local busy = M.context({ Counters = { PlateSteps = 5000 }, Quests = { Days = 10 } })
	check(Q .. "a busy player's target follows their own average", M.target("Plate", "Daily", busy) == M.nice(C.ById.Plate.Daily.Share * 500))
	local idle = M.context({ Counters = { PlateSteps = 1 }, Quests = { Days = 10 } })
	check(Q .. "the floor holds", M.target("Plate", "Daily", idle) >= C.ById.Plate.Daily.Min)
	check(Q .. "minutes are seconds", M.target("Play", "Daily", fresh) == C.ById.Play.Daily.Minutes * 60)
	check(Q .. "nice rounds to 2 figures", M.nice(1873) == 1900 and M.nice(42.4) == 42 and M.nice(0.2) == 1)

	-- refresh, progress, claim
	local q = M.empty()
	local now = monday + 3600
	local stats = { PlateSteps = 10, CurrencyEarned = 100 }
	local dealt = M.refresh(q, 42, now, function()
		return M.context({ Counters = stats, Quests = q })
	end, stats)
	check(Q .. "both periods dealt on a fresh save", #dealt == 2 and #q.Daily >= 1 and q.Days == 1)
	check(Q .. "not due again the same day", not M.due(q, now + 60) and #M.refresh(q, 42, now + 60, function()
		return {}
	end, stats) == 0)
	check(Q .. "due the next day", M.due(q, now + 86400))
	local first = q.Daily[1]
	local kind = C.ById[first.Kind]
	local value, done = M.progress(first, stats)
	check(Q .. "no progress at the snapshot", value == 0 and not done)
	local ok, why = M.claim(q, "Daily", 1, stats)
	check(Q .. "an unfinished quest is refused", not ok and why == "notdone")
	local grown = table.clone(stats)
	for _, quest in q.Daily do
		local k = C.ById[quest.Kind]
		grown[k.Stat] = (grown[k.Stat] or 0) + quest.Target
	end
	check(Q .. "every daily done once each counter grew", M.ready({ Daily = q.Daily, Weekly = {} }, grown) == #q.Daily)
	local half = table.clone(stats)
	half[kind.Stat] = (half[kind.Stat] or 0) + math.floor(first.Target / 2)
	local v2 = M.progress(first, half)
	check(Q .. "progress is the growth", v2 == math.floor(first.Target / 2) or first.Target == 1)
	for _, bad in { { "Hourly", 1 }, { "Daily", 0 }, { "Daily", 99 }, { "Daily", 1.5 }, { 5, 1 }, { "Daily", "1" } } do
		local okb, whyb = M.claim(q, bad[1], bad[2], grown)
		check(Q .. `bad claim refused ({tostring(bad[1])}, {tostring(bad[2])})`, not okb and whyb == "bad")
	end
	local bonusPaid = false
	for i = 1, #q.Daily do
		local okc, _, bonus = M.claim(q, "Daily", i, grown)
		check(Q .. `claim daily {i}`, okc)
		if bonus then
			bonusPaid = true
			check(Q .. "the bonus comes with the last claim", i == #q.Daily)
		end
	end
	check(Q .. "the whole set pays the bonus once", bonusPaid and q.Bonus == true)
	local okAgain, whyAgain = M.claim(q, "Daily", 1, grown)
	check(Q .. "a claimed quest is refused", not okAgain and whyAgain == "claimed")

	-- words
	check(Q .. "text with a target", M.text("Plate", 40) == "Step on the plate 40 times")
	check(Q .. "text for one", M.text("Plate", 1) == "Step on the plate")
	check(Q .. "text for minutes", M.text("Play", 900) == "Play for 15 minutes")
	check(Q .. "label", M.label("Plate", 12, 40) == "12 / 40" and M.label("Play", 420, 900) == "7 / 15 min")
end
