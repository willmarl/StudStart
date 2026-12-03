--!strict
--[[
	Rebirth's translatable sentences (keys "rebirth.<name>"; Shared/Core/Loc, docs/localization.md).
	Only sentences with a changing part; fixed text ("Now", "Max rebirths reached!", the window's
	"Rebirth resets your ..." line, built once from the config) stays a plain string. The
	currency's name stays English as a parameter.
	After a change: `lune run tools/loc/export` (the game's CSV).
]]

return {
	mult = { s = "x{mult} {currency}", ex = "x3 Coins (the currency multiplier after that many rebirths)" },
	done = { s = "Rebirth {n}! x{mult} {currency}", ex = "Rebirth 2! x3 Coins (a toast or grant line after a rebirth)" },
	title = { s = "Rebirth {n}", ex = "Rebirth 3 (a column title: that many rebirths done)" },
	needs = { s = "Needs {amount} {currency}", ex = "Needs 10,000 Coins (a rebirth refused: its cost)" },
}
