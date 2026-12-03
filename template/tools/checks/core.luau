--!nocheck
--[[
	The core's checks: the save (template, repair, feature fragments), the multiplier stack, the
	reward grant, the store rules, and that the generated files match the manifests.
]]

return function(ctx)
	local check, Loader, shared, Gen = ctx.check, ctx.Loader, ctx.shared, ctx.Gen
	local Game = Loader.require(shared.Config.Game)
	local Save = Loader.require(shared.Core.Save)
	local Boosts = Loader.require(shared.Core.Boosts)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local StoreMath = Loader.require(shared.Core.StoreMath)
	local Features = Loader.require(shared.Core.Features)
	local cur = Game.currency.key
	local C = "core: "

	-- generated files
	local ok, stale = Gen.fresh(".")
	check(C .. "generated files fresh (else: lune run generate)", ok, table.concat(stale, ", "))
	local _, _, problems = Gen.render(".")
	check(C .. "every manifest is valid", #problems == 0, table.concat(problems, "; "))
	check(C .. "currency key set", type(cur) == "string" and cur ~= "" and not string.find(cur, "{", 1, true), cur)

	-- the world layout (tools/lib/Gen.layout): every footprint placed, none overlapping, all on
	-- the baseplate (the overlap / off-baseplate problems also fail "every manifest is valid")
	local worldProblems = {}
	for _, p in problems do
		if string.sub(p, 1, 6) == "world:" then
			table.insert(worldProblems, p)
		end
	end
	check(C .. "world: no footprints overlap, all on the baseplate", #worldProblems == 0, table.concat(worldProblems, "; "))
	local World = Loader.require(shared.Core.World)
	local placed = true
	for _, id in Features.list() do
		for _, f in (ctx.fs.isFile(`src/features/{id}/feature.luau`) and (Gen.loadManifest(`src/features/{id}/feature.luau`).world or {})) or {} do
			if World.place(id, f.id) == nil then
				placed = false
			end
		end
	end
	check(C .. "world: every feature footprint has a place", placed)
	check(C .. "world: the spawn has a place (src/game/world.luau)", World.place("game", "spawn") ~= nil)

	-- the save
	local frags = Save.fragments(shared.Features)
	local t = Save.template(frags)
	check(C .. "template has the currency", t[cur] == 0)
	check(C .. "template has every feature field", (function()
		for _, f in frags do
			if t[f.field] == nil then
				return false
			end
		end
		return true
	end)())
	local junk = { [cur] = "lots", Counters = { A = -5, B = 3, [7] = 1 }, Passes = { X = "yes", Y = true }, Purchases = "?", Settings = { Music = 1 } }
	Save.sanitize(junk, frags)
	check(C .. "sanitize: currency number", junk[cur] == 0)
	check(C .. "sanitize: counters clamped", junk.Counters.A == 0 and junk.Counters.B == 3 and junk.Counters[7] == nil)
	check(C .. "sanitize: passes only true", junk.Passes.X == nil and junk.Passes.Y == true)
	check(C .. "sanitize: settings defaults", junk.Settings.Music == true and junk.Settings.Sfx == true)
	check(C .. "sanitize: tables", type(junk.Purchases) == "table" and type(junk.Timed) == "table")
	for _, f in frags do
		check(C .. `sanitize: feature field {f.field} filled`, junk[f.field] ~= nil)
	end
	local many = Save.template(frags)
	for i = 1, 80 do
		many.Purchases["p" .. i] = i
	end
	Save.sanitize(many, frags)
	local n = 0
	for _ in many.Purchases do
		n += 1
	end
	check(C .. "sanitize keeps the newest receipts", n == Save.PURCHASES_KEPT and many.Purchases.p80 and not many.Purchases.p1)

	-- the multiplier stack
	local d = Save.template(frags)
	check(C .. "no boost = x1", Boosts.multiplier(d, cur, 1000) == 1)
	Boosts.addTimed(d, cur, 60, 1000)
	check(C .. "timed x2", Boosts.multiplier(d, cur, 1030) == 2)
	check(C .. "timed ends", Boosts.multiplier(d, cur, 1061) == 1)
	Boosts.addTimed(d, cur, 60, 1030)
	check(C .. "timed extends, never stacks", Boosts.timedLeft(d, cur, 1030) == 90 and Boosts.multiplier(d, cur, 1030) == 2)
	d.Passes.Coins2 = true
	local passX = 1
	for _, item in StoreMath.items() do
		if item.kind == "pass" and item.key == "Coins2" and item.boost and item.boost.kind == cur then
			passX = item.boost.x
		end
	end
	check(C .. "a pass multiplies with the rest", Boosts.multiplier(d, cur, 1030) == 2 * passX)
	Boosts.addSource("test", function(_d, kind)
		return if kind == cur then 3 else 1
	end)
	check(C .. "a feature source multiplies", Boosts.multiplier(d, cur, 1030) == 6 * passX)
	Boosts.removeSource("test")

	-- rewards
	RewardMath.load(shared.Features)
	local r = Save.template(frags)
	local lines, gained = RewardMath.apply(r, {
		{ kind = "currency", amount = 50 },
		{ kind = "boost", boost = cur, seconds = 600 },
		{ kind = "counter", key = "X", amount = 2 },
	}, { now = 100 })
	check(C .. "rewards: currency", r[cur] == 50 and gained == 50)
	check(C .. "rewards: boost", Boosts.timedLeft(r, cur, 100) == 600)
	check(C .. "rewards: counter", r.Counters.X == 2)
	check(C .. "rewards: a line each", #lines == 3, #lines)
	check(C .. "rewards: text", RewardMath.text({ kind = "currency", amount = 1500 }) == `+1,500 {Game.currency.name}`, RewardMath.text({ kind = "currency", amount = 1500 }))
	for _, id in Features.list() do
		for _, name in Features.get(id).rewardKinds or {} do
			check(C .. `rewards: {id}'s kinds load ({name})`, shared.Features[id]:FindFirstChild(name) ~= nil)
		end
	end

	-- the store
	local probs = StoreMath.problems()
	check(C .. "store rules (prices end in 9, packs cheaper per unit)", #probs == 0, table.concat(probs, "; "))
	local keys = {}
	for _, item in StoreMath.items() do
		check(C .. `store: one item per key ({item.key})`, not keys[item.key])
		keys[item.key] = true
		check(C .. `store: {item.key} SOON live unless StoreMath.live (an id, on sale), free in Studio`, StoreMath.soon(item, false) == not StoreMath.live(item) and not StoreMath.soon(item, true))
	end
	local top = StoreMath.topUp(1, Save.template(frags))
	check(C .. "top-up: the cheapest pack covers a small shortfall", top ~= nil and top.price == 29, top and top.price)
	local big = StoreMath.topUp(10 ^ 12, Save.template(frags))
	check(C .. "top-up: the biggest pack when none covers it", big ~= nil and big.price == 299, big and big.price)

	-- the HUD entries every feature declares are well formed
	for _, slot in { "nav", "liveops", "bottom", "currency" } do
		for _, h in Features.hud(slot) do
			check(C .. `hud {h.feature}:{h.id} has label + icon`, type(h.label) == "string" and type(h.icon) == "string")
		end
	end
end
