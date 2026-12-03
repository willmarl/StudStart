--!nocheck
-- The calendar's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
-- Ported from HarvestHex tools/checks/live_daily + daily_shop: the claim, the pause rule, the
-- rounds, the Robux bar, the receipts (never Robux for nothing, never a paid random roll), the
-- layout on a PC and the smallest phones.
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Game = Loader.require(shared.Config.Game)
	local DailyMath = Loader.require(shared.Features.daily.DailyMath)
	local DailySave = Loader.require(shared.Features.daily.DailySave)
	local DailyConfig = Loader.require(shared.Features.daily.DailyConfig)
	local DailyLayout = Loader.require(shared.Features.daily.DailyLayout)
	local T = "daily: "
	local DAY = 86400
	local t0 = 20000 * DAY + 3600 -- (a UTC day, 01:00)

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(T .. "save field in the template", type(d.Daily) == "table" and d.Daily.Day == 0 and d.Daily.Last == 0)
	local junk = DailySave.sanitize({ Day = 99, Last = -5, Rounds = 0 / 0 })
	check(T .. "sanitize clamps junk", junk.Day == 7 and junk.Last == 0 and junk.Rounds == 0)
	check(T .. "sanitize replaces a non-table", DailySave.sanitize("x").Day == 0)

	-- the config
	check(T .. "7 days configured", #DailyConfig.rewards == 7 and DailyMath.days == 7)
	RewardMath.load(shared.Features)
	local kindsOk = true
	for _, list in DailyConfig.rewards do
		for _, r in list do
			if not RewardMath.has(r.kind) then
				kindsOk = false
			end
		end
	end
	check(T .. "every reward is a known kind", kindsOk)

	-- the claim
	local daily = { Day = 0, Last = 0, Rounds = 0 }
	check(T .. "a fresh save may claim", DailyMath.status(daily, t0).ready)
	local day, rewards = DailyMath.claim(daily, t0)
	check(T .. "the first claim is day 1", day == 1 and rewards == DailyConfig.rewards[1])
	check(T .. "a second claim the same day is refused", DailyMath.claim(daily, t0 + 3000) == nil)
	check(T .. "open again the next UTC day", DailyMath.status(daily, t0 + DAY).ready)
	local day2 = DailyMath.claim(daily, t0 + DAY)
	check(T .. "the next day is day 2", day2 == 2)
	-- the pause rule: three days away, the streak goes on (never resets)
	local day3 = DailyMath.claim(daily, t0 + 5 * DAY)
	check(T .. "a missed day pauses the streak (day 3 after a gap)", day3 == 3 and daily.Rounds == 0)
	-- a clock that ran ahead never locks anyone out for good
	check(T .. "a Last far in the future opens the claim", DailyMath.status({ Day = 2, Last = DailyMath.utcDay(t0) + 9, Rounds = 0 }, t0).ready)

	-- rounds
	local r7 = { Day = 6, Last = 0, Rounds = 0 }
	local d7 = DailyMath.claim(r7, t0)
	check(T .. "day 7 finishes a round", d7 == 7 and r7.Rounds == 1)
	check(T .. "after day 7 comes the next round's day 1", DailyMath.status(r7, t0 + DAY).day == 1)
	local v = DailyMath.view(r7, t0)
	check(T .. "the finished round stays ticked until tomorrow", v.claimed[7] == true and v.claimed[1] == true and v.round == 1)

	-- the Robux bar
	local fresh = { Day = 2, Last = DailyMath.utcDay(t0) - 1, Rounds = 0 }
	check(T .. "Skip Day refused while today's claim is open", select(2, DailyMath.canBuy(fresh, "DailySkip", t0)) == "claimfirst")
	check(T .. "Unlock All allowed while today's is open (it claims it too)", DailyMath.canBuy(fresh, "DailyUnlockAll", t0))
	local o = DailyMath.offer(fresh, t0)
	check(T .. "Unlock All from day 3 pays 5 days", o.UnlockDays == 5 and o.UnlockPaid == 4)
	local claimedToday = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 }
	check(T .. "Skip Day allowed once today's is claimed", DailyMath.canBuy(claimedToday, "DailySkip", t0))
	local done = { Day = 7, Last = DailyMath.utcDay(t0), Rounds = 1 }
	check(T .. "Unlock All refused after day 7 today", select(2, DailyMath.canBuy(done, "DailyUnlockAll", t0)) == "roundlocked")

	-- the receipts: a skip pays the next day, Last stays today (tomorrow's free claim untouched)
	local s1 = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 }
	local g1 = DailyMath.grant(s1, "DailySkip", t0)
	check(T .. "Skip Day pays day 4", #g1.days == 1 and g1.days[1] == 4 and s1.Day == 4 and s1.Last == DailyMath.utcDay(t0))
	check(T .. "tomorrow's free claim is day 5", DailyMath.status(s1, t0 + DAY).day == 5)
	-- a receipt that finds today's free claim open claims it first and still pays
	local s2 = { Day = 3, Last = DailyMath.utcDay(t0) - 1, Rounds = 0 }
	local g2 = DailyMath.grant(s2, "DailySkip", t0)
	check(T .. "a skip with today open pays today AND the next day", #g2.days == 2 and g2.days[1] == 4 and g2.days[2] == 5 and g2.free and g2.paid == 1)
	local s3 = { Day = 2, Last = DailyMath.utcDay(t0), Rounds = 0 }
	local g3 = DailyMath.grant(s3, "DailyUnlockAll", t0)
	check(T .. "Unlock All pays days 3-7 and finishes the round", #g3.days == 5 and s3.Day == 7 and s3.Rounds == 1)
	local s4 = { Day = 7, Last = DailyMath.utcDay(t0), Rounds = 1 }
	local g4 = DailyMath.grant(s4, "DailyUnlockAll", t0)
	check(T .. "an Unlock All on a complete round pays the whole next round", #g4.days == 7 and s4.Rounds == 2)

	-- never a paid random roll: paidAs replaces a random reward on a bought day
	local paid = DailyMath.paid({ { kind = "spins", amount = 1, paidAs = { { kind = "currency", amount = 300 } } }, { kind = "currency", amount = 5 } })
	check(T .. "a bought day pays paidAs instead of a random item", #paid == 2 and paid[1].kind == "currency" and paid[1].amount == 300)
	local merged = DailyMath.merge({ { { kind = "currency", amount = 100 }, { kind = "boost", seconds = 60 } }, { { kind = "currency", amount = 50 }, { kind = "boost", seconds = 30 } } })
	check(T .. "merge adds the same kinds", #merged == 2 and merged[1].amount == 150 and merged[2].seconds == 90)
	local gd = Save.template(Save.fragments(shared.Features))
	gd.Daily = { Day = 2, Last = DailyMath.utcDay(t0), Rounds = 0 }
	local before = gd[Game.currency.key]
	local g5 = DailyMath.grant(gd.Daily, "DailySkip", t0)
	RewardMath.apply(gd, g5.rewards, { now = t0 })
	check(T .. "a skip receipt grants day 3's currency", gd[Game.currency.key] - before == DailyConfig.rewards[3][1].amount)

	-- the bar's buttons
	local items = { DailySkip = { key = "DailySkip", price = 29, id = 0 }, DailyUnlockAll = { key = "DailyUnlockAll", price = 99, id = 0 } }
	local live = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, items, false)
	check(T .. "bar: id 0 on a live server is SOON (off)", live.skip.soon and not live.skip.canBuy)
	local st = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, items, true)
	check(T .. "bar: in Studio a TEST buy is on", st.skip.canBuy and st.skip.test and st.unlock.tag == "4 DAYS!")
	local real = { DailySkip = { key = "DailySkip", price = 29, id = 123 }, DailyUnlockAll = { key = "DailyUnlockAll", price = 99, id = 456 } }
	local off = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, real, false, false)
	check(T .. "bar: a real id with the store off sale is SOON live (off)", off.skip.soon and not off.skip.canBuy and not off.skip.test)
	local offStudio = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, real, true, false)
	check(T .. "bar: a real id off sale is a TEST buy in Studio", offStudio.skip.canBuy and offStudio.skip.test)
	local onSale = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, real, false, true)
	check(T .. "bar: a real id on sale sells live (no SOON, no TEST)", onSale.skip.canBuy and not onSale.skip.soon and not onSale.skip.test)
	-- the bar keeps its own copy of StoreMath's rule (DailyMath stays pure): equal in every case,
	-- the store's switch flipped here and put back
	local StoreConfig = Loader.require(shared.Config.Store)
	local StoreMath = Loader.require(shared.Core.StoreMath)
	local was = StoreConfig.onSale
	for _, on in { false, true } do
		StoreConfig.onSale = on
		for _, its in { items, real } do
			for _, studio in { false, true } do
				local bar = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0), Rounds = 0 } }, t0, its, studio, StoreMath.onSale())
				local tag = `id {its.DailySkip.id}, onSale {on}, studio {studio}`
				check(T .. `bar = StoreMath.soon / .test: {tag}`, bar.skip.soon == StoreMath.soon(its.DailySkip, studio) and bar.skip.test == StoreMath.test(its.DailySkip, studio))
			end
		end
	end
	StoreConfig.onSale = was
	local win = ctx.fs.readFile(ctx.dir .. "/client/DailyWindow.luau")
	check(T .. "the window passes StoreMath.onSale() to the bar", string.find(win, "studio, StoreMath.onSale())", 1, true) ~= nil)
	local open = DailyMath.bar({ Daily = { Day = 3, Last = DailyMath.utcDay(t0) - 1, Rounds = 0 } }, t0, items, true)
	check(T .. "bar: 'Claim first' while today is open", open.skip.text == "Claim first" and not open.skip.showPrice and open.ready)
	check(T .. "bar: prices end in 9", items.DailySkip.price % 10 == 9 and items.DailyUnlockAll.price % 10 == 9)

	-- the layout: the window's real main region on each device (StudKit Scale + MenuLayout)
	local Vector2 = require("@lune/roblox").Vector2
	local kit = shared.UI.StudKit.Core
	local Scale = Loader.require(kit.Scale)
	local MenuLayout = Loader.require(kit.MenuLayout)
	local Theme = Loader.require(kit.Theme).build("Toy")
	local DEVICES = {
		{ name = "Galaxy A06", vp = Vector2.new(706, 339), touch = true },
		{ name = "iPhone 7", vp = Vector2.new(667, 375), touch = true },
		{ name = "Galaxy S21", vp = Vector2.new(800, 360), touch = true },
		{ name = "PC 1080p", vp = Vector2.new(1920, 1080), touch = false },
	}
	for _, dev in DEVICES do
		local scale = Scale.compute(dev.vp, dev.touch)
		local sc = { scale = scale, touch = dev.touch, device = Scale.device(dev.vp, dev.touch), viewport = dev.vp, design = Scale.designSize(dev.vp, scale) }
		local size = MenuLayout.windowRect(Theme.layout, DailyLayout.SIZE, sc).size
		local main = MenuLayout.windowRegions(size, Theme.preset.window, {}).main
		local body = { w = main.w, h = main.h, name = dev.name }
		local L = DailyLayout.body(body)
		local rects = DailyLayout.calendar(L.calendar.w, L.calendar.h, L.gap)
		local inside = true
		for _, r in rects do
			if r.x < 0 or r.y < 0 or r.x + r.w > L.calendar.w + 1 or r.y + r.h > L.calendar.h + 1 or r.w <= 0 or r.h <= 0 then
				inside = false
			end
		end
		check(T .. `layout: 7 cards inside the calendar ({body.name})`, inside and #rects == 7)
		check(T .. `layout: the bar under the calendar ({body.name})`, L.calendar.y + L.calendar.h <= L.skip.y)
		check(T .. `layout: md buttons (tap floor) ({body.name})`, L.buttonSize == "md" and L.barH >= 75)
		check(T .. `layout: Skip and Unlock don't overlap ({body.name})`, L.skip.x + L.skip.w <= L.timer.x and L.timer.x + L.timer.w <= L.unlock.x)
		check(T .. `layout: cards tall enough to read ({body.name})`, rects[1].h >= 100, `{rects[1].h}`)
	end
	check(T .. "layout: a short body drops the lines for the cards", DailyLayout.body({ w = 880, h = 330 }).lines == false)
end
