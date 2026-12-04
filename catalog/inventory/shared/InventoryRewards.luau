--[[
	The inventory's reward kind (manifest `rewardKinds`):
	  { kind = "item", item = "<InventoryConfig id>", amount = n?, level = n? }
	The line is keyed (shared/Text "inventory.gain"): with a player (the server's grant,
	ctx.player) in that player's language, else the client's own; name(r) is the item's bare name.
]]

local InventoryConfig = require(script.Parent.InventoryConfig)
local InventoryMath = require(script.Parent.InventoryMath)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local function name(r: any): string
	local def = InventoryConfig.byId[r.item or ""]
	return if def then def.name else "Item"
end

local function label(r: any, player: any?): string
	local args = { n = tostring(math.max(1, math.floor(tonumber(r.amount) or 1))), item = name(r) }
	return if player then Loc.forPlayer(player, "inventory.gain", args) else Loc.t("inventory.gain", args)
end

return {
	item = {
		apply = function(d, r, ctx)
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
			return label({ item = r.item, amount = got }, ctx and ctx.player)
		end,
		text = label,
		name = name,
	},
}
