--[[
	The inventory's save fragment: d.Inventory = { NextId, Items }.
	  Items  { { Id = number, Item = InventoryConfig id, Level = number } }: one entry per copy
	Items this game no longer has, and junk, are dropped (a removed item must not break a save).
]]

local InventoryConfig = require(script.Parent.InventoryConfig)

local InventorySave = {}

InventorySave.field = "Inventory"
InventorySave.default = { NextId = 1, Items = {} }

function InventorySave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { NextId = 1, Items = {} }
	end
	local items, seen, maxId = {}, {}, 0
	for _, it in (if type(v.Items) == "table" then v.Items else {}) do
		if type(it) == "table" and type(it.Id) == "number" and it.Id == it.Id and InventoryConfig.byId[it.Item] and not seen[it.Id] and #items < InventoryConfig.maxItems then
			local id = math.floor(it.Id)
			seen[id] = true
			maxId = math.max(maxId, id)
			local level = if type(it.Level) == "number" and it.Level == it.Level then math.max(1, math.floor(it.Level)) else 1
			table.insert(items, { Id = id, Item = it.Item, Level = level })
		end
	end
	local nextId = if type(v.NextId) == "number" and v.NextId == v.NextId then math.floor(v.NextId) else 1
	return { NextId = math.max(nextId, maxId + 1, 1), Items = items }
end

return InventorySave
