--!nocheck
-- Crates' checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

return function(ctx)
	local check, Loader, shared, fs = ctx.check, ctx.Loader, ctx.shared, ctx.fs
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Game = Loader.require(shared.Config.Game)
	local F = shared.Features.crates
	local CrateConfig = Loader.require(F.CrateConfig)
	local CrateSave = Loader.require(F.CrateSave)
	local CrateMath = Loader.require(F.CrateMath)
	local Builder = Loader.require(F.CrateStationBuilder)
	local PetConfig = Loader.require(shared.Features.pets.PetConfig)
	local PetMath = Loader.require(shared.Features.pets.PetMath)
	local C = "crates: "
	local cur = Game.currency.key

	-- the config: real odds, known pets, prices that climb, soft currency only
	local prevCost = 0
	for i, t in CrateConfig.tiers do
		check(C .. `{t.id}: odds add up to 100`, math.abs(CrateMath.oddsTotal(t) - 100) < 1e-9, CrateMath.oddsTotal(t))
		local known = true
		for _, e in t.pool do
			known = known and PetConfig.byId[e.pet] ~= nil and e.odds > 0
		end
		check(C .. `{t.id}: every pool pet exists (pets' PetConfig)`, known)
		check(C .. `{t.id}: dearer than the tier before`, t.cost > prevCost)
		prevCost = t.cost
		check(C .. `{t.id}: a pity of at least 2`, t.pity >= 2)
		check(C .. `{t.id}: index {i}`, t.index == i)
	end
	check(C .. "three tiers (one station builder each)", #CrateConfig.tiers == 3)
	check(C .. "Open x10 is 10", CrateConfig.many == 10)

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(C .. "save field in the template", type(d.Crates) == "table" and d.Crates.Opened == 0)
	local fixed = CrateSave.sanitize({ Pity = { bronze = 5, nope = 3, gold = -2 }, Free = { silver = 2.7, x = 1 }, Opened = "x" }, d)
	check(C .. "sanitize keeps known tiers, drops junk", fixed.Pity.bronze == 5 and fixed.Pity.nope == nil and fixed.Pity.gold == nil and fixed.Free.silver == 2 and fixed.Free.x == nil and fixed.Opened == 0)

	-- rolls
	local bronze = CrateConfig.byId.bronze
	check(C .. "roll 0 is the first pet", CrateMath.roll(bronze, 0) == bronze.pool[1].pet)
	check(C .. "roll 0.9999 is the last pet", CrateMath.roll(bronze, 0.9999) == bronze.pool[#bronze.pool].pet)
	local counts, n = {}, 20000
	local seed = 12345
	local function rand()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _ = 1, n do
		local k = CrateMath.roll(bronze, rand())
		counts[k] = (counts[k] or 0) + 1
	end
	local close = true
	for _, e in bronze.pool do
		close = close and math.abs((counts[e.pet] or 0) / n * 100 - e.odds) < 1.5
	end
	check(C .. "rolls follow the shown odds (20,000 rolls, within 1.5 points)", close)

	-- pity: the pity-th open without the top rarity is the top rarity
	local top = CrateMath.topRarity(bronze)
	check(C .. "bronze's top rarity", top == "Epic", top)
	d.Crates.Pity.bronze = bronze.pity - 1
	local kind, forced = CrateMath.rollWithPity(d, bronze, 0) -- (a roll that would be the commonest pet)
	check(C .. "pity forces the top rarity", forced and PetConfig.byId[kind].rarity == top)
	check(C .. "pity resets after a top pet", d.Crates.Pity.bronze == nil)
	CrateMath.rollWithPity(d, bronze, 0)
	check(C .. "a common open counts toward pity", d.Crates.Pity.bronze == 1)
	check(C .. "pity text", CrateMath.pityText(d, bronze) == `Epic in {bronze.pity - 1} opens`, CrateMath.pityText(d, bronze))

	-- open: all or none
	d = Save.template(Save.fragments(shared.Features))
	local list, why = CrateMath.open(d, "bronze", 1, rand, false)
	check(C .. "no currency: refused, nothing spent", list == nil and why ~= nil and d[cur] == 0 and #d.Pets.List == 0, why)
	d[cur] = bronze.cost * 10 - 1
	list, why = CrateMath.open(d, "bronze", 10, rand, false)
	check(C .. "x10 one short: refused whole", list == nil and d[cur] == bronze.cost * 10 - 1 and #d.Pets.List == 0, why)
	d[cur] = bronze.cost * 10
	list = CrateMath.open(d, "bronze", 10, rand, false)
	check(C .. "x10 opens ten", list ~= nil and #list == 10 and d[cur] == 0 and #d.Pets.List == 10 and d.Crates.Opened == 10)
	check(C .. "best is the rarest", PetMath.rank(CrateMath.best(list).Kind) >= PetMath.rank(list[1].Kind))
	local sorted = CrateMath.sorted(list)
	local total = 0
	for _, r in sorted do
		total += r.count
	end
	check(C .. "results rarest first, counts add up", total == 10 and PetMath.rank(sorted[1].kind) >= PetMath.rank(sorted[#sorted].kind))
	-- storage: a full storage refuses the whole x10
	for _ = 1, PetMath.storage(d) - #d.Pets.List - 5 do
		PetMath.add(d, "foo_pup")
	end
	d[cur] = bronze.cost * 10
	list, why = CrateMath.open(d, "bronze", 10, rand, false)
	check(C .. "room for 5: x10 refused whole", list == nil and why == "Room for 5 more pets" and d[cur] == bronze.cost * 10, why)
	list = CrateMath.open(d, "bronze", 1, rand, false)
	check(C .. "room for 5: x1 opens", list ~= nil and #list == 1)
	check(C .. "unknown tier refused", CrateMath.open(d, "nope", 1, rand, false) == nil)

	-- free crates (reward kind "crate")
	d = Save.template(Save.fragments(shared.Features))
	RewardMath.load(shared.Features)
	check(C .. "reward kind 'crate' registered", RewardMath.has("crate"))
	local lines = RewardMath.apply(d, { { kind = "crate", crate = "gold", amount = 2 } }, { now = 0 })
	check(C .. "a crate reward is held free (not rolled)", d.Crates.Free.gold == 2 and #d.Pets.List == 0 and lines[1] == "+2 Gold Crates", lines[1])
	list = CrateMath.open(d, "gold", 1, rand, true)
	check(C .. "a free open costs nothing and takes one", list ~= nil and d[cur] == 0 and d.Crates.Free.gold == 1)
	CrateMath.open(d, "gold", 1, rand, true)
	check(C .. "the last free crate clears the count", d.Crates.Free.gold == nil)
	check(C .. "no free crate left: refused", CrateMath.open(d, "gold", 1, rand, true) == nil)

	-- auto
	check(C .. "auto stops on a refusal with its reason", CrateMath.autoStop({ Ok = false, Reason = "Too fast" }, d, bronze) == "Too fast")
	check(C .. "auto stops when the next can't open", CrateMath.autoStop({ Ok = true }, d, bronze) ~= nil)
	check(C .. "auto stop text", CrateMath.autoStopText(nil, 3) == "Auto stopped after 3 crates")

	-- the station builder: the contract, the poses, the part budget
	for i, t in CrateConfig.tiers do
		local model = Builder.build(i)
		local groups, parts, body, puff = {}, 0, nil, nil
		for _, x in model:GetDescendants() do
			if x:IsA("BasePart") then
				parts += 1
				local a = x:GetAttribute("Anim")
				if a then
					groups[a] = (groups[a] or 0) + 1
				end
				if x.Name == "CrateBody" then
					body = x
				end
			elseif x:IsA("ParticleEmitter") and x.Name == "Puff" then
				puff = x
			end
		end
		check(C .. `station {i}: name and attributes`, model.Name == "CrateStation" .. i and model:GetAttribute("CrateIndex") == i and model:GetAttribute("CrateId") == t.id)
		check(C .. `station {i}: Lift, Crate and Lid parts`, (groups.Lift or 0) > 0 and (groups.Crate or 0) > 0 and (groups.Lid or 0) > 0)
		check(C .. `station {i}: CrateBody with its Puff`, body ~= nil and puff ~= nil)
		check(C .. `station {i}: at most 150 parts`, parts <= 150, parts)
		model:Destroy()
		local function identity(cf)
			return (cf.Position.Magnitude < 1e-6) and (cf.LookVector - Vector3.new(0, 0, -1)).Magnitude < 1e-6
		end
		local l0, s0, d0 = Builder.pose(i, 0)
		local l1, s1, d1 = Builder.pose(i, Builder.Duration)
		check(C .. `station {i}: pose is identity at 0 and Duration`, identity(l0) and identity(s0) and identity(d0) and identity(l1) and identity(s1) and identity(d1))
		local _, _, lid = Builder.pose(i, Builder.PopAt + 0.1)
		check(C .. `station {i}: the lid is off just after PopAt`, lid.Position.Magnitude > 0.5 or not identity(lid))
		local c = Builder.center(i)
		check(C .. `station {i}: the crate's centre above the floor`, c.Y > CrateConfig.floorY)
	end
	check(C .. "the opening lasts at most 1.6 s", Builder.Duration <= 1.6 and Builder.PopAt < Builder.Duration)

	-- the pads clear each other, the spawn and the Foo plate (the template's world)
	local half = CrateConfig.pad / 2
	local function overlaps(ax, az, aw, bx, bz, bw)
		return math.abs(ax - bx) < (aw + bw) / 2 and math.abs(az - bz) < (aw + bw) / 2
	end
	local clear = true
	for i, a in CrateConfig.tiers do
		for j, b in CrateConfig.tiers do
			if i < j and overlaps(a.pad.x, a.pad.z, CrateConfig.pad, b.pad.x, b.pad.z, CrateConfig.pad) then
				clear = false
			end
		end
		if overlaps(a.pad.x, a.pad.z, CrateConfig.pad, 0, 20, 8) then
			clear = false -- (the spawn)
		end
	end
	local okFoo, Foo = pcall(function()
		return Loader.require(shared.Game.FooConfig)
	end)
	if okFoo and Foo and Foo.platePosition then
		for _, a in CrateConfig.tiers do
			if overlaps(a.pad.x, a.pad.z, CrateConfig.pad, Foo.platePosition.X, Foo.platePosition.Z, Foo.plateSize.X) then
				clear = false
			end
		end
	end
	check(C .. "pads clear each other, the spawn and the Foo plate", clear)

	-- every station part and pad stays inside the crates' world footprint (the layout keeps the
	-- footprint clear of everything else, so this keeps the stations clear too)
	local place = CrateConfig.place
	local inside, worst = true, ""
	local function within(x, z, r)
		return math.abs(x - place.x) + r <= place.w / 2 and math.abs(z - place.z) + r <= place.d / 2
	end
	for i, t in CrateConfig.tiers do
		if not within(t.pad.x, t.pad.z, CrateConfig.pad / 2 + 1) then
			inside, worst = false, `pad {t.id}`
		end
		local model = Builder.build(i)
		for _, x in model:GetDescendants() do
			if x:IsA("BasePart") then
				local pos = x.CFrame.Position -- (the check's fake parts carry CFrame, not Position)
				local r = math.max(x.Size.X, x.Size.Z) / 2
				if not within(pos.X, pos.Z, r) then
					inside, worst = false, `{t.id} {x.Name} at {math.floor(pos.X)}, {math.floor(pos.Z)}`
				end
			end
		end
		model:Destroy()
	end
	check(C .. "stations and pads stay inside the world footprint", inside, worst)
	local _ = half
	local _ = fs
	local _ = CFrame
end
