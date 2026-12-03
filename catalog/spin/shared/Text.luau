--!strict
--[[
	The spin wheel's translatable sentences (keys "spin.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part; prize names stay English as
	parameters. The odds ("12.5%") and lines built from SpinConfig constants need no key.
]]

return {
	button = { s = "Spin ({1})", ex = "Spin (3) (the button: spins you can use now)" },
	banked = { s = "{1} banked", ex = "4 banked (the header chip: spins saved for later)" },
	plus = { s = "+{1} Spins", ex = "+3 Spins (a reward line; 2 or more)" },
	won = { s = "You won: {1}!", ex = "You won: Big Bag! (a prize's name)" },
	freeIn = { s = "Free spin in {1}", ex = "Free spin in 14:59 (a live countdown)" },
}
