--!nocheck
-- The AFK Pit's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
-- The tiers, the layout (spots on the floor, apart, clear of the Foo plate and the spawn), the
-- unlock rules, the pay (rates, the carried fraction), the save, the wiring.
local Vector3 = require("@lune/roblox").Vector3

return function(ctx)
	local check, Loader, shared, fs = ctx.check, ctx.Loader, ctx.shared, ctx.fs
	local Save = Loader.require(shared.Core.Save)
	local StoreMath = Loader.require(shared.Core.StoreMath)
	local M = Loader.require(shared.Features.afkpit.AfkPitMath)
	local AfkPitSave = Loader.require(shared.Features.afkpit.AfkPitSave)
	local C = M.Config
	local A = "afkpit: "

	-- the tiers
	local rising, passesSold = true, true
	for i, t in C.Tiers do
		if i > 1 and t.Mult <= C.Tiers[i - 1].Mult then
			rising = false
		end
		if t.Pass then
			local item = StoreMath.get(t.Pass)
			if not (item and item.kind == "pass") then
				passesSold = false
			end
		end
	end
	check(A .. "six spots, each pays more than the last", #C.Tiers == 6 and rising)
	check(A .. "the first spot is open (no rebirths, no Robux)", C.Tiers[1].Rebirths == 0 and C.Tiers[1].Pass == nil)
	check(A .. "every Robux spot's pass is sold (manifest passes)", passesSold)
	check(A .. "the settings arrived (origin, rate)", typeof(C.origin) == "Vector3" and C.rate > 0)
	-- the floor fits the manifest's world footprint (52 x 44) so the layout keeps the pit clear
	check(A .. "the floor fits its world footprint", C.Floor.X <= 52 and C.Floor.Z <= 44)

	-- the layout
	local L = M.layout()
	local half = C.Floor / 2
	local inside, apart = true, true
	for i, s in L.spots do
		local rel = s.center - L.floor.center
		if math.abs(rel.X) + s.size.X / 2 > half.X or math.abs(rel.Z) + s.size.Z / 2 > half.Z then
			inside = false
		end
		for j, o in L.spots do
			if j > i and math.abs(s.center.X - o.center.X) < (s.size.X + o.size.X) / 2 + 1 and math.abs(s.center.Z - o.center.Z) < (s.size.Z + o.size.Z) / 2 + 1 then
				apart = false
			end
		end
		-- the arcade slot (minigames) never overlaps a spot
		local a = L.arcade
		if math.abs(s.center.X - a.center.X) < (s.size.X + a.size.X) / 2 and math.abs(s.center.Z - a.center.Z) < (s.size.Z + a.size.Z) / 2 then
			apart = false
		end
	end
	check(A .. "every spot is on the floor", inside)
	check(A .. "spots (and the arcade slot) never overlap, a stud apart at least", apart)
	check(A .. "standing on a spot finds it; between spots and off the pit finds none", (function()
		for _, s in L.spots do
			if M.spotAt(s.center + Vector3.new(0, 3, 0)) ~= s.tier then
				return false
			end
		end
		return M.spotAt(C.origin + Vector3.new(0, 3, -19)) == nil and M.spotAt(C.origin + Vector3.new(200, 3, 0)) == nil and M.spotAt(L.spots[1].center + Vector3.new(0, 30, 0)) == nil
	end)())
	check(A .. "the zone: the floor is in, past it out, a margin widens it", M.inZone(C.origin + Vector3.new(0, 3, 0)) and not M.inZone(C.origin + Vector3.new(half.X + 4, 3, 0)) and M.inZone(C.origin + Vector3.new(half.X + 4, 3, 0), 8))
	-- clear of the game's own world (the Foo plate and the spawn, Shared.Game.FooConfig)
	local okFoo, Foo = pcall(function()
		return Loader.require(shared.Game.FooConfig)
	end)
	if okFoo and Foo and Foo.platePosition then
		check(A .. "the pit is clear of the Foo plate and the spawn", not M.inZone(Foo.platePosition, 6) and not M.inZone(Vector3.new(0, 0.5, 20), 6))
	end
	check(A .. "the sign faces the front (where you walk in)", L.sign.LookVector.Z > 0.9)

	-- unlocks
	local d = Save.template(Save.fragments(shared.Features))
	check(A .. "save field in the template", type(d.AfkPit) == "table" and d.AfkPit.Seconds == 0)
	check(A .. "spot 1 open on a fresh save", (M.unlocked(d, 1)))
	check(A .. "a rebirth spot needs its rebirths (d.Counters.Rebirths)", select(2, M.unlocked(d, 3)) == "rebirths")
	d.Counters.Rebirths = C.Tiers[3].Rebirths
	check(A .. "... and opens with them", (M.unlocked(d, 3)))
	local robux = 5
	check(A .. "a Robux spot needs its pass", select(2, M.unlocked(d, robux)) == "pass")
	d.Passes[C.Tiers[robux].Pass] = true
	check(A .. "... and opens with it", (M.unlocked(d, robux)))
	check(A .. "an unknown spot is never open", not M.unlocked(d, 99))
	check(A .. "requirement labels", M.requirement(1) == "OPEN" and M.requirement(2) == "1 Rebirth" and M.requirement(3) == "3 Rebirths" and M.requirement(robux, 69) == "R$ 69")

	-- the pay
	check(A .. "rate x Mult x multiplier", M.perSecond(3, 2) == C.rate * C.Tiers[3].Mult * 2)
	local total, carry = 0, 0
	for _ = 1, 10 do
		local whole
		whole, carry = M.earn(carry, 2, 1, 1)
		total += whole
	end
	check(A .. "fractions carry: a x1.5 spot pays 15 in 10 s at rate 1", total + carry == C.rate * 15 and carry < 1, total)
	check(A .. "nothing on no spot", M.perSecond(0, 1) == 0)

	-- the save
	check(A .. "sanitize repairs junk", AfkPitSave.sanitize(5).Seconds == 0 and AfkPitSave.sanitize({ Seconds = -1, Earned = 2.7 }).Earned == 2)

	-- the wiring (sources)
	local function src(rel: string): string
		return (string.gsub(fs.readFile(ctx.dir .. "/" .. rel), "\r\n", "\n"))
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local svc = src("server/AfkPitService.luau")
	check(A .. "one save update a tick pays, counts and carries", has(svc, "AfkPitMath.earn(carry[player] or 0, tier, ctx.Boosts.multiplier(save, key), Config.Tick)") and has(svc, "save.Counters.AfkSeconds"))
	check(A .. "pay logged to analytics in batches, not per tick", has(svc, "Config.AnalyticsEvery") and has(svc, '"AfkPit", "Gameplay"'))
	check(A .. "StudKit world builders (pads, labels, sign)", has(svc, "WorldPad.new(") and has(svc, "WorldText.new(") and has(svc, "WorldSign.new("))
	check(A .. "the floating +N and the Robux unlock prompt", has(src("client/AfkPitClient.luau"), 'Remotes.Event("AfkPitGain")') and has(src("client/AfkPitClient.luau"), '"StorePrompt"'))
end
