--!strict
--[[
	The inventory's translatable sentences (keys "inventory.<name>"; Shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part; fixed text ("Inventory full",
	"Open Pets") stays a plain string. Item names stay English as parameters.
	After a change: `lune run tools/loc/export` (the game's CSV).
]]

return {
	gain = { s = "+{n} {item}", ex = "+2 Baz Potion (an item reward line; {item} is the item's name)" },
	lv = { s = "Lv {n}", ex = "Lv 3 (an item's level, on its small grid cell)" },
	level = { s = "Level {n}", ex = "Level 3 (an item's level, in its detail panel)" },
}
