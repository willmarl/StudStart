--!strict
--[[
	The core's translatable sentences (keys "core.<name>"; shared/Core/Loc, docs/localization.md).
	Only sentences with a changing part (a number, a name) go here; plain fixed text stays a
	plain string, which Roblox's automatic translation handles by itself.
	name -> English source, or { s = source, ex = "an example for translators" }.
	After any change: `lune run tools/loc/export` (the CSV), then upload it (the /roblox-localize skill).
]]

return {
	-- rewards and purchases (Shared/Core/RewardMath, server/Core/Store); {currency} = the game's
	-- currency name (Config/Game), kept in English
	currencyGain = { s = "+{amount} {currency}", ex = "+1,500 Coins (a reward or purchase; {currency} is the currency's name)" },
	boostForHours = { s = "x2 {boost} for {n} h", ex = "x2 Coins for 1 h (a timed double reward; {boost} is what it doubles)" },
	boostForMinutes = { s = "x2 {boost} for {n} min", ex = "x2 Coins for 30 min (a timed double reward; {boost} is what it doubles)" },
	counterGain = { s = "+{amount} {counter}", ex = "+5 PlateSteps (a counter given as a reward)" },
}
