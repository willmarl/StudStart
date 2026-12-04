--!strict
--[[
	The friend boost's translatable sentences (keys "friendboost.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part; the percent ("+20%") and the rule
	(built from the settings, never changing) need none.
]]

return {
	bonus = { s = "{currency} bonus", ex = "Coins bonus (under the +N% card; {currency} is the currency's name)" },
	here = { s = "{1} friends here", ex = "3 friends here (0, or 2 or more)" },
}
