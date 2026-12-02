--[[
	The inventory's rules, PURE. One generic item shape for the window, whatever it came from:
	  { id (unique string), kind ("Items" | "Pets" | ...), item (config id), name, rarity, level,
	    icon? (an icon key) or pet? (a pet kind: its 3D art), equipped?, stat?, desc? }
	Sources: the inventory's own items (d.Inventory) and, when the `pets` feature is installed,
	every pet (Shared pets PetMath.items). A new source is one more block in `all`.

	  InventoryMath.add(d, itemId, level?) -> entry?   nil when the inventory is full
	  InventoryMath.remove(d, id) -> boolean
	  InventoryMath.all(d) -> { item }                  every source, rarest first
	  InventoryMath.kinds(list) -> { kind }             the tabs that have something (config order)
	  InventoryMath.filter(list, kind) -> { item }      "All" = everything
]]

local InventoryConfig = require(script.Parent.InventoryConfig)
local pets = script.Parent.Parent:FindFirstChild("pets")
local PetMath = if pets and pets:FindFirstChild("PetMath") then require(pets:FindFirstChild("PetMath")) else nil

local InventoryMath = {}

local LADDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local function rarityRank(r: string?): number
	return table.find(LADDER, r or "") or 0
end

function InventoryMath.add(d: any, itemId: string, level: number?): any?
	assert(InventoryConfig.byId[itemId], `unknown item {tostring(itemId)}`)
	local inv = d.Inventory
	if #inv.Items >= InventoryConfig.maxItems then
		return nil
	end
	local entry = { Id = inv.NextId, Item = itemId, Level = math.max(1, math.floor(level or 1)) }
	inv.NextId += 1
	table.insert(inv.Items, entry)
	return entry
end

function InventoryMath.remove(d: any, id: unknown): boolean
	for i, it in d.Inventory.Items do
		if it.Id == id then
			table.remove(d.Inventory.Items, i)
			return true
		end
	end
	return false
end

function InventoryMath.all(d: any): { any }
	local out = {}
	if type(d.Inventory) == "table" then
		for _, it in d.Inventory.Items do
			local def = InventoryConfig.byId[it.Item]
			if def then
				table.insert(out, {
					id = "item:" .. it.Id,
					kind = def.kind,
					item = def.id,
					name = def.name,
					rarity = def.rarity,
					level = it.Level,
					icon = def.icon,
					desc = def.desc,
					order = def.order,
				})
			end
		end
	end
	if PetMath then
		for _, p in PetMath.items(d) do
			p.pet = p.item
			p.order = 1000
			table.insert(out, p)
		end
	end
	table.sort(out, function(a, b)
		local ra, rb = rarityRank(a.rarity), rarityRank(b.rarity)
		if ra ~= rb then
			return ra > rb
		end
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		return a.id < b.id
	end)
	return out
end

function InventoryMath.kinds(list: { any }): { string }
	local have = {}
	for _, it in list do
		have[it.kind] = true
	end
	local out = {}
	for _, k in InventoryConfig.kindOrder do
		if have[k] then
			table.insert(out, k)
			have[k] = nil
		end
	end
	for k in have do
		table.insert(out, k) -- (a kind the config doesn't order yet)
	end
	return out
end

function InventoryMath.filter(list: { any }, kind: string?): { any }
	if kind == nil or kind == "All" then
		return list
	end
	local out = {}
	for _, it in list do
		if it.kind == kind then
			table.insert(out, it)
		end
	end
	return out
end

return InventoryMath
