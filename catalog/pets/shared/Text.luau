--!strict
--[[
	Pets' translatable sentences (keys "pets.<name>"; Shared/Core/Loc, docs/localization.md).
	Only sentences with a changing part; fixed text ("Pet storage full", "Room for 1 more pet")
	stays a plain string. Pet names and the currency's name stay English as parameters.
	After a change: `lune run tools/loc/export` (the game's CSV).
]]

return {
	gain = { s = "+{amount} {pet}", ex = "+2 Bar Owl (a pet reward line; {pet} is the pet's name)" },
	boost = { s = "+{pct}% {currency}", ex = "+10% Coins (a pet's boost; {currency} is the currency's name)" },
	roomMany = { s = "Room for {n} more pets", ex = "Room for 5 more pets (a crate refused: not enough pet storage)" },
	slotsFull = { s = "{out}/{slots} OUT", ex = "3/3 OUT (under a darkened Equip button: every pet slot is in use)" },
	deleteConfirm = { s = "Delete {pet}?", ex = "Delete Lava Pup? (the confirm before deleting a pet)" },
}
