--!strict
--[[
	Hello's translatable sentences (keys "hello.<name>"; shared/Core/Loc, docs/localization.md).
	Every feature with a sentence that has a changing part (a number, a name, a time) keeps them
	here: name -> "source with {1}" or { s = source, ex = "an example for translators" }. Fixed text
	("Wave") stays a plain string in the code. Shown with Loc.t("hello.<name>", args) on the client,
	Loc.forPlayer(player, ...) for text the server shows as is.
]]

return {
	waves = { s = "Waves: {1}", ex = "Waves: 12 (the window's count of waves ever)" },
	plusWaves = { s = "+{1} Waves", ex = "+10 Waves (a reward line: waves granted)" },
}
