--!nocheck
-- The inventory's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Features = Loader.require(shared.Core.Features)
	local F = shared.Features.inventory
	local InventoryConfig = Loader.require(F.InventoryConfig)
	local InventorySave = Loader.require(F.InventorySave)
	local InventoryMath = Loader.require(F.InventoryMath)
	local I = "inventory: "

	local ids = {}
	for _, it in InventoryConfig.items do
		check(I .. `unique id {it.id}`, not ids[it.id])
		ids[it.id] = true
		check(I .. `{it.id} has an icon`, type(it.icon) == "string" and it.icon ~= "")
	end

	local d = Save.template(Save.fragments(shared.Features))
	check(I .. "save field in the template", type(d.Inventory) == "table" and d.Inventory.NextId == 1)
	local fixed = InventorySave.sanitize({ NextId = 2, Items = { { Id = 7, Item = "foo_gem", Level = 3.6 }, { Id = 7, Item = "foo_gem" }, { Id = 8, Item = "gone" }, 5 } }, d)
	check(I .. "sanitize drops junk, duplicates and unknown items", #fixed.Items == 1 and fixed.Items[1].Level == 3 and fixed.NextId == 8)

	local e1 = InventoryMath.add(d, "foo_gem", 2)
	InventoryMath.add(d, "bar_key")
	check(I .. "add stores items with ids", e1 ~= nil and e1.Id == 1 and #d.Inventory.Items == 2)
	local all = InventoryMath.all(d)
	check(I .. "all lists them, rarest first", #all == 2 and all[1].rarity == "Rare")
	check(I .. "remove", InventoryMath.remove(d, 2) and #d.Inventory.Items == 1 and not InventoryMath.remove(d, 99))
	check(I .. "filter by kind", #InventoryMath.filter(InventoryMath.all(d), "Items") == 1 and #InventoryMath.filter(InventoryMath.all(d), "All") == #InventoryMath.all(d))

	-- full: a reward past the cap grants nothing
	for _ = 1, InventoryConfig.maxItems do
		InventoryMath.add(d, "foo_gem")
	end
	check(I .. "never past maxItems", #d.Inventory.Items == InventoryConfig.maxItems and InventoryMath.add(d, "foo_gem") == nil)

	RewardMath.load(shared.Features)
	check(I .. "reward kind 'item' registered", RewardMath.has("item"))
	local d2 = Save.template(Save.fragments(shared.Features))
	local lines = RewardMath.apply(d2, { { kind = "item", item = "baz_potion", amount = 2 } }, { now = 0 })
	check(I .. "an item reward lands", #d2.Inventory.Items == 2 and lines[1] == "+2 Baz Potion", lines[1])

	-- with pets installed, pets list too
	if Features.has("pets") then
		local PetMath = Loader.require(shared.Features.pets.PetMath)
		PetMath.add(d2, "foo_pup")
		local kinds = InventoryMath.kinds(InventoryMath.all(d2))
		check(I .. "pets list in the inventory (pets installed)", table.find(kinds, "Pets") ~= nil and table.find(kinds, "Items") ~= nil)
	end
end
