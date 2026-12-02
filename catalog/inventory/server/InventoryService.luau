--[[
	The inventory's server. Items arrive through rewards (kind "item": Shared
	InventoryRewards) or the game's own code (Shared InventoryMath.add inside a Data.Update);
	this only registers the Dev levers. The window reads the save (no remote needed to list).
	Dev: inventoryGive (value = n random items), inventoryClear.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local InventoryConfig = require(Shared.Features.inventory.InventoryConfig)
local InventoryMath = require(Shared.Features.inventory.InventoryMath)

local InventoryService = {}

function InventoryService.Start(ctx: any)
	local rng = Random.new()
	ctx.Dev.register("inventoryGive", function(player, value)
		local n = math.clamp(math.floor(tonumber(value) or 3), 1, 50)
		ctx.Data.Update(player, function(d)
			for _ = 1, n do
				InventoryMath.add(d, InventoryConfig.items[rng:NextInteger(1, #InventoryConfig.items)].id, rng:NextInteger(1, 5))
			end
		end)
		return { Ok = true, Count = n }
	end)
	ctx.Dev.register("inventoryClear", function(player)
		ctx.Data.Update(player, function(d)
			d.Inventory = { NextId = d.Inventory.NextId, Items = {} }
		end)
		return { Ok = true }
	end)
end

return InventoryService
