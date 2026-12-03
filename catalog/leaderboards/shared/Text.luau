--!strict
--[[
	The leaderboards' translatable sentences (keys "leaderboards.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part: the board titles, "Your rank: -",
	"Your rank: hidden" and "Not ranked yet" are fixed text. The rank line is per player: the
	server builds it in that player's language (BoardMath.youLine with the player) into the
	player's BoardYou<id> attribute, and the client shows it as is.
]]

return {
	yourRank = { s = "Your rank: #{1}", ex = "Your rank: #1,204 (or #1,001+ past the boards' reach)" },
}
