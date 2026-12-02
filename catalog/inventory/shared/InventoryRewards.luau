--[[
	The inventory's reward kind (manifest `rewardKinds`):
	  { kind = "item", item = "<InventoryConfig id>", amount = n?, level = n? }
]]

local InventoryConfig = require(script.Parent.InventoryConfig)
local InventoryMath = require(script.Parent.InventoryMath)

local function label(r: any): string
	local def = InventoryConfig.byId[r.item or ""]
	local n = math.max(1, math.floor(tonumber(r.amount) or 1))
	return `+{n} {if def then def.name else "Item"}`
end

return {
	item = {
		apply = function(d, r, _ctx)
			if not InventoryConfig.byId[r.item or ""] then
				return nil
			end
			local n = math.clamp(math.floor(tonumber(r.amount) or 1), 1, 100)
			local got = 0
			for _ = 1, n do
				if InventoryMath.add(d, r.item, tonumber(r.level)) then
					got += 1
				end
			end
			if got == 0 then
				return "Inventory full"
			end
			return label({ item = r.item, amount = got })
		end,
		text = label,
	},
}
