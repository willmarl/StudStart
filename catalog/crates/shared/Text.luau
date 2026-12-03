--!strict
--[[
	Crates' translatable sentences (keys "crates.<name>"; Shared/Core/Loc, docs/localization.md).
	Only sentences with a changing part; fixed text ("Open Free", "Auto stopped", "1 free crate to
	open!") stays a plain string. Crate, pet, rarity and currency names stay English as parameters.
	After a change: `lune run tools/loc/export` (the game's CSV).
]]

return {
	crateOne = { s = "+1 {crate}", ex = "+1 Gold Crate (a free crate reward; {crate} is the crate's name)" },
	crateMany = { s = "+{n} {crate}s", ex = "+2 Gold Crates (free crates as a reward; {crate} is the crate's name, plural as your language needs)" },
	pityNext = { s = "{rarity} on the next open", ex = "Legendary on the next open (the pity bar: the next crate is sure to be this rarity)" },
	pityIn = { s = "{rarity} in {n} opens", ex = "Epic in 12 opens (the pity bar: opens left until this rarity is sure)" },
	revealLine = { s = "{rarity}  +{pct}% {currency}", ex = "Epic  +20% Coins (under a hatched pet's name: its rarity, then its boost)" },
	autoStoppedMany = { s = "Auto stopped after {n} crates", ex = "Auto stopped after 12 crates (a toast)" },
	autoOpened = { s = "Auto: {n} opened", ex = "Auto: 7 opened (the crate window's line while Auto runs)" },
	freeMany = { s = "{n} free crates to open!", ex = "3 free crates to open! (the crate window's line)" },
	more = { s = "+{n} more", ex = "+4 more (the last row of the Open x10 results: the pets not listed)" },
	gotPets = { s = "You got {n} pets! Best: {pet}", ex = "You got 10 pets! Best: Baz Dragon (a toast after Open x10)" },
}
