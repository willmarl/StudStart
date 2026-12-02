--[[
	The inventory's own items (the things a player owns that aren't pets: gems, keys, potions,
	tools...). Pets list in the inventory too (catalog `pets`, read from their save), so a game
	that only has pets can still use the window.

	-- TODO(agent): this game's items (ids are saved: never rename one in a live game). icon = a
	-- StudKit icon key or an uploaded image id (detailed icons only, never a flat image).
]]

local InventoryConfig = {}

InventoryConfig.kindOrder = { "Items", "Pets" } -- the window's tabs, after "All"
InventoryConfig.maxItems = 500 -- items kept (a reward past it is dropped with a warning line)

InventoryConfig.items = {
	{ id = "foo_gem", name = "Foo Gem", kind = "Items", rarity = "Rare", icon = "gem", desc = "A shiny placeholder gem." },
	{ id = "bar_key", name = "Bar Key", kind = "Items", rarity = "Uncommon", icon = "key", desc = "Opens a placeholder door." },
	{ id = "baz_potion", name = "Baz Potion", kind = "Items", rarity = "Epic", icon = "potion", desc = "A placeholder potion." },
}

InventoryConfig.byId = {}
for i, it in InventoryConfig.items do
	it.order = i
	InventoryConfig.byId[it.id] = it
end

return InventoryConfig
