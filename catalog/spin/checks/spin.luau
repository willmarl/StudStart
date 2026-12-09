--!nocheck
-- The wheel's checks (ported from HarvestHex tools/checks/live_spin): odds, the roll, pity, the
-- free spin's timer and its skew clamp, the bank, the reward kind, the packs and the layout.
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local StoreMath = Loader.require(shared.Core.StoreMath)
	local SpinMath = Loader.require(shared.Features.spin.SpinMath)
	local SpinConfig = Loader.require(shared.Features.spin.SpinConfig)
	local SpinSave = Loader.require(shared.Features.spin.SpinSave)
	local SpinLayout = Loader.require(shared.Features.spin.SpinLayout)
	local T = "spin: "
	local now = 1_800_000_000

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(T .. "save field in the template", type(d.Spin) == "table" and d.Spin.Banked == 0 and d.Spin.SinceMega == 0)
	check(T .. "sanitize repairs junk", SpinSave.sanitize({ Banked = -4, NextFree = 0 / 0 }).Banked == 0 and SpinSave.sanitize(7).Spun == 0)

	-- the "Free spin ready!" toast: only when the free spin comes due while the player is here
	check(T .. "toast: the free spin coming due toasts once", SpinMath.freeCameDue(false, true) and not SpinMath.freeCameDue(true, true))
	check(T .. "toast: not on join, not while it's still on its timer", not SpinMath.freeCameDue(nil, true) and not SpinMath.freeCameDue(false, false))
	check(T .. "toast: fixed text, no emoji", type(SpinMath.Notice) == "string" and SpinMath.Notice ~= "" and utf8.len(SpinMath.Notice) == #SpinMath.Notice)
	local spinRec = { NextFree = now + 30, Banked = 0 }
	local freeBefore = SpinMath.status(spinRec, now)
	local freeAfter = SpinMath.status(spinRec, now + 31)
	check(T .. "toast: the timer running out reads as came due", SpinMath.freeCameDue(freeBefore, freeAfter))

	-- odds
	local odds = SpinMath.odds()
	local sum = 0
	for _, o in odds do
		sum += o.odds
	end
	check(T .. "odds sum to 1", math.abs(sum - 1) < 1e-9)
	check(T .. "every slice shows a chance", #odds == #SpinConfig.segments and odds[#odds].pct ~= "")
	check(T .. "pctText", SpinMath.pctText(0.3) == "30%" and SpinMath.pctText(0.005) == "0.5%" and SpinMath.pctText(0.01) == "1%")
	local one = 0
	for _, seg in SpinConfig.segments do
		if seg.variant == "rainbow" then
			one += 1
		end
	end
	check(T .. "the MEGA PRIZE is the one rainbow slice", one == 1 and SpinMath.indexOf(SpinConfig.pity.segment) ~= nil)
	local hueOk = true
	for i, seg in SpinConfig.segments do
		local nxt = SpinConfig.segments[i % #SpinConfig.segments + 1]
		if seg.variant == nxt.variant then
			hueOk = false
		end
	end
	check(T .. "neighbouring slices never share a colour", hueOk)

	-- the roll: in range, a zero weight never comes up, the distribution follows the weights
	local counts = {}
	local seed = 7
	local function nextNumber() -- (a small LCG: the same numbers every run)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _ = 1, 20000 do
		local i = SpinMath.roll(nil, nextNumber())
		counts[i] = (counts[i] or 0) + 1
	end
	local fit = true
	for i, o in odds do
		if math.abs((counts[i] or 0) / 20000 - o.odds) > 0.02 then
			fit = false
		end
	end
	check(T .. "the roll follows the printed odds", fit)
	check(T .. "the roll stays in range at r = 1", SpinMath.roll(nil, 1) >= 1 and SpinMath.roll(nil, 0.9999999) <= #SpinConfig.segments)
	check(T .. "a zero-weight slice never comes up", SpinMath.roll({ { id = "a", weight = 0 }, { id = "b", weight = 1 } }, 0) == 2)

	-- pity
	local mega = SpinMath.indexOf(SpinConfig.pity.segment)
	check(T .. "pity: the every-th spin without it is the MEGA PRIZE", SpinMath.roll(nil, 0, { SinceMega = SpinConfig.pity.every - 1 }) == mega)
	check(T .. "pity: not before", SpinMath.roll(nil, 0, { SinceMega = SpinConfig.pity.every - 2 }) ~= mega)
	local sp = { SinceMega = 10 }
	SpinMath.landed(sp, SpinConfig.segments[1])
	check(T .. "pity: a miss counts up", sp.SinceMega == 11)
	SpinMath.landed(sp, SpinConfig.segments[mega])
	check(T .. "pity: the MEGA PRIZE resets it", sp.SinceMega == 0)

	-- the free spin and the bank
	local s = { NextFree = 0, Banked = 0, Spun = 0, SinceMega = 0 }
	check(T .. "a fresh save has its free spin", SpinMath.ready(s, now) == 1)
	check(T .. "the free spin goes first", SpinMath.use(s, now) == "free" and s.NextFree == now + SpinConfig.freeEvery)
	check(T .. "no spin left", SpinMath.use(s, now + 1) == nil)
	check(T .. "bank 2", SpinMath.add(s, 2) == 2 and SpinMath.ready(s, now + 1) == 2)
	check(T .. "a banked spin when the free one isn't ready", SpinMath.use(s, now + 1) == "banked" and s.Banked == 1 and s.Spun == 2)
	check(T .. "the free spin comes back", SpinMath.status(s, now + SpinConfig.freeEvery))
	local skew = { NextFree = now + 10 * SpinConfig.freeEvery, Banked = 0 }
	local _, leftSkew = SpinMath.status(skew, now)
	check(T .. "a NextFree far ahead is clamped to one wait", leftSkew <= SpinConfig.freeEvery)
	check(T .. "the bank is capped", SpinMath.add({ Banked = SpinConfig.maxBanked - 1 }, 5) == 1)

	-- the reward kind
	RewardMath.load(shared.Features)
	check(T .. "reward kind 'spins' registered", RewardMath.has("spins"))
	local lines = RewardMath.apply(d, { { kind = "spins", amount = 3 } }, { now = now })
	check(T .. "spins reward banks", d.Spin.Banked == 3 and lines[1] == "+3 Spins", lines[1])
	local kindsOk = true
	for _, seg in SpinConfig.segments do
		for _, r in seg.reward do
			if not RewardMath.has(r.kind) then
				kindsOk = false
			end
		end
	end
	check(T .. "every prize is a known reward kind", kindsOk)

	-- the packs: products sold only in the wheel, cheaper per spin as they grow
	local prev, ladderOk, prices = nil, true, {}
	for i, p in SpinConfig.packs do
		local item = StoreMath.get(p.key)
		if not item or item.shop ~= false or item.price % 10 ~= 9 then
			ladderOk = false
		else
			prices[i] = item.price
			local per = item.price / p.spins
			if prev and per >= prev then
				ladderOk = false
			end
			prev = per
		end
	end
	check(T .. "packs: products, shop = false, prices end in 9, cheaper per spin", ladderOk and #prices == #SpinConfig.packs)
	-- SOON / TEST come from StoreMath (an id AND the store on sale: Config/Store.onSale), never the id alone
	local win = ctx.fs.readFile(ctx.dir .. "/client/SpinWindow.luau")
	check(T .. "packs: the window asks StoreMath.soon / .test", string.find(win, "StoreMath.soon(item, studio)", 1, true) ~= nil and string.find(win, "StoreMath.test(item, studio)", 1, true) ~= nil)

	-- the layout: the "M" window's real main region on each device (StudKit Scale + MenuLayout)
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
		local size = MenuLayout.windowRect(Theme.layout, "M", sc).size
		local main = MenuLayout.windowRegions(size, Theme.preset.window, {}).main
		local L = SpinLayout.layout(main.w, main.h, MenuLayout.minText(scale), prices)
		check(T .. `layout: the wheel and the column fit side by side ({dev.name})`, L.size > 120 and L.colX >= L.size and L.colW >= 160, `size {L.size} colW {L.colW}`)
		check(T .. `layout: the column fits the height ({dev.name})`, L.columnH <= main.h + 1, `{L.columnH} > {main.h}`)
		check(T .. `layout: the packs row fits the column ({dev.name})`, L.ladder.minCol <= L.colW + 1, `{L.ladder.minCol} > {L.colW}`)
	end
end
