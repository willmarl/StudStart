--!nocheck
-- Pets' checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
local roblox = require("@lune/roblox")
local Color3, Vector3 = roblox.Color3, roblox.Vector3

return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Boosts = Loader.require(shared.Core.Boosts)
	local Game = Loader.require(shared.Config.Game)
	local F = shared.Features.pets
	local PetConfig = Loader.require(F.PetConfig)
	local PetSave = Loader.require(F.PetSave)
	local PetMath = Loader.require(F.PetMath)
	local PetTrail = Loader.require(F.PetTrail)
	local PetBuilder = Loader.require(F.PetBuilder)
	local P = "pets: "

	-- the config
	local ids, okRarity, okLook = {}, true, true
	for _, p in PetConfig.pets do
		check(P .. `unique id {p.id}`, not ids[p.id])
		ids[p.id] = true
		okRarity = okRarity and table.find(PetConfig.LADDER, p.rarity) ~= nil
		okLook = okLook and type(p.look) == "table" and (p.look.shape == "pup" or p.look.shape == "bird")
			and pcall(Color3.fromHex, p.look.color) and pcall(Color3.fromHex, p.look.accent)
	end
	check(P .. "every rarity is on the ladder", okRarity)
	check(P .. "every look is valid (shape, hex colours)", okLook)

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(P .. "save field in the template", type(d.Pets) == "table" and d.Pets.NextId == 1 and #d.Pets.List == 0)
	local fixed = PetSave.sanitize({ NextId = "x", List = { { Id = 4, Kind = "foo_pup" }, { Id = 4, Kind = "foo_pup" }, { Id = 9, Kind = "gone_pet" }, "junk" }, Equipped = { 4, 4, 99 } }, d)
	check(P .. "sanitize drops junk, duplicates and unknown kinds", #fixed.List == 1 and fixed.List[1].Id == 4)
	check(P .. "sanitize keeps equipped ids owned and unique", #fixed.Equipped == 1 and fixed.Equipped[1] == 4)
	check(P .. "sanitize moves NextId past every id", fixed.NextId == 5)
	check(P .. "sanitize of junk is the default", PetSave.sanitize(nil, d).NextId == 1)

	-- add, slots, storage
	check(P .. "3 slots, 50 kept", PetMath.slots(d) == PetConfig.slots and PetMath.storage(d) == PetConfig.storage)
	for _ = 1, 4 do
		PetMath.add(d, "foo_pup")
	end
	check(P .. "the first pets go out while a slot is free", #d.Pets.Equipped == 3 and #d.Pets.List == 4)
	d.Passes.PetSlots = true
	d.Passes.PetStorage = true
	check(P .. "the passes add slots and storage", PetMath.slots(d) == PetConfig.slots + PetConfig.slotsPass and PetMath.storage(d) == PetConfig.storage + PetConfig.storagePass)
	d.Passes.PetSlots = nil
	d.Passes.PetStorage = nil
	check(P .. "room", PetMath.room(d) == PetConfig.storage - 4 and PetMath.canAdd(d, 46) and not PetMath.canAdd(d, 47))

	-- toggle / best / delete
	local ok, why = PetMath.toggle(d, 4)
	check(P .. "equip past the slots is refused", not ok and why == "All pet slots are full")
	check(P .. "unequip then equip", PetMath.toggle(d, 1) and PetMath.toggle(d, 4) and table.find(d.Pets.Equipped, 4) ~= nil)
	check(P .. "a pet you don't own is refused", not PetMath.toggle(d, 999) and not PetMath.toggle(d, "1"))
	PetMath.add(d, "baz_dragon")
	PetMath.equipBest(d)
	check(P .. "Equip Best puts the rarest first", d.Pets.Equipped[1] == 5)
	check(P .. "delete refuses junk", not PetMath.delete(d, "x") and not PetMath.delete(d, {}) and not PetMath.delete(d, { 999 }) and not PetMath.delete(d, { 1, 1 }))
	local okDel, _, n = PetMath.delete(d, { 5, 1 })
	check(P .. "delete takes pets (equipped too) out of both lists", okDel and n == 2 and #d.Pets.List == 3 and table.find(d.Pets.Equipped, 5) == nil)

	-- auto-equip keeps the best set (Studio run 2026-11-30: pups out while a better bunny sat)
	local d2 = Save.template(Save.fragments(shared.Features))
	for _, kind in { "foo_pup", "foo_pup", "foo_pup", "foo_bunny" } do
		PetMath.add(d2, kind)
	end
	local bunny
	for _, p in d2.Pets.List do
		if p.Kind == "foo_bunny" then
			bunny = p.Id
		end
	end
	check(P .. "a better new pet goes out over a worse one (automatic)", bunny ~= nil and table.find(d2.Pets.Equipped, bunny) ~= nil and #d2.Pets.Equipped == PetMath.slots(d2))
	PetMath.toggle(d2, bunny)
	check(P .. "a hand unequip switches to manual", d2.Pets.Manual == true and table.find(d2.Pets.Equipped, bunny) == nil)
	PetMath.add(d2, "foo_kitty")
	local kitty = d2.Pets.List[#d2.Pets.List].Id
	check(P .. "manual: a new pet only fills the free slot, with the best unequipped", #d2.Pets.Equipped == PetMath.slots(d2) and table.find(d2.Pets.Equipped, bunny) ~= nil and table.find(d2.Pets.Equipped, kitty) == nil)
	PetMath.equipBest(d2)
	check(P .. "Equip Best turns automatic back on", d2.Pets.Manual == false)
	check(P .. "sanitize keeps Manual", PetSave.sanitize({ List = {}, Equipped = {}, Manual = true }, d2).Manual == true and PetSave.sanitize({ List = {}, Equipped = {} }, d2).Manual == false)

	-- the boost
	PetMath.unequipAll(d)
	check(P .. "no pets out: x1", PetMath.boost(d, Game.currency.key) == 1)
	PetMath.toggle(d, 2)
	local pup = PetConfig.byId.foo_pup.boost
	check(P .. "one pet out adds its boost", math.abs(PetMath.boost(d, Game.currency.key) - (1 + pup)) < 1e-9)
	check(P .. "another kind: x1", PetMath.boost(d, "Xp") == 1)
	Boosts.addSource("pets", PetMath.boost)
	check(P .. "boost joins the stack", math.abs(Boosts.multiplier(d, Game.currency.key, 0) - (1 + pup)) < 1e-9)
	Boosts.removeSource("pets")
	check(P .. "outKinds", PetMath.outKinds(d)[1] == "foo_pup")
	check(P .. "items for the inventory", #PetMath.items(d) == 3 and PetMath.items(d)[1].kind == "Pets")

	-- the reward kind
	RewardMath.load(shared.Features)
	check(P .. "reward kind 'pet' registered", RewardMath.has("pet"))
	local before = #d.Pets.List
	local lines = RewardMath.apply(d, { { kind = "pet", pet = "bar_owl", amount = 2 } }, { now = 0 })
	check(P .. "a pet reward lands", #d.Pets.List == before + 2 and lines[1] == "+2 Bar Owl", lines[1])
	check(P .. "an unknown pet grants nothing", #RewardMath.apply(d, { { kind = "pet", pet = "nope" } }, { now = 0 }) == 0)

	-- the follow maths
	local trail = {}
	for i = 0, 20 do
		PetTrail.push(trail, Vector3.new(0, 0, -i))
	end
	local owner = Vector3.new(0, 0, -20)
	local t1 = PetTrail.target(trail, owner, 1, Vector3.new(0, 0, -1))
	check(P .. "pet 1 walks behind its owner", t1.Z > owner.Z + 3)
	local a, b = PetTrail.slot(1), PetTrail.slot(2)
	check(P .. "each next pet walks farther back", b > a)
	local pos = PetTrail.spring(Vector3.new(10, 0, 0), Vector3.zero, Vector3.zero, 9, 1)
	check(P .. "the spring settles toward its target", pos.Magnitude < 1)
	check(P .. "the budget keeps the nearest", next(PetTrail.budget({ { key = "far", dist = 100, count = 3 }, { key = "near", dist = 1, count = 3 } }, 3, 200)) == "near")

	-- the builder (every pet builds, a small part count, nothing collides)
	local maxParts, solid = 0, false
	for _, p in PetConfig.pets do
		local m = PetBuilder.build(p.id)
		local n = 0
		for _, part in m:GetDescendants() do
			if part:IsA("BasePart") then
				n += 1
				solid = solid or part.CanCollide or not part.Anchored
			end
		end
		maxParts = math.max(maxParts, n)
		check(P .. `{p.id} builds with a PrimaryPart`, m.PrimaryPart ~= nil)
		m:Destroy()
	end
	check(P .. "at most 25 parts a pet", maxParts <= 25, maxParts)
	check(P .. "every pet part anchored and non-colliding", not solid)
end
