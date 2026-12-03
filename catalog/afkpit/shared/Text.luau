--!strict
--[[
	The AFK Pit's translatable sentences (keys "afkpit.<name>"; Shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part: the locked-spot toasts. The pit's
	world labels and sign are built once from the config (fixed text: automatic capture handles
	them), as is "Needs 1 Rebirth". Spot names stay English as parameters.
	After a change: `lune run tools/loc/export` (the game's CSV).
]]

return {
	needsRebirths = { s = "Needs {n} Rebirths", ex = "Needs 3 Rebirths (a toast on a locked AFK spot)" },
	unlockInShop = { s = "Unlock the {spot} in the Shop", ex = "Unlock the Emerald Spot in the Shop (a toast on a Robux AFK spot; {spot} is its name)" },
}
