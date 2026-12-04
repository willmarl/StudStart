--!strict
--[[
	The mini games' translatable sentences (keys "minigames.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part: game names, descriptions, the
	controls lines, "Tap to start!", "Game Over" and the server's reasons are fixed text, and a
	bare score ("1,234", "#3", "12/15") needs no key. Numbers come formatted ("1,234").
	The game-over reward line: one key per variant, with the rewarded runs left today or without.
]]

return {
	bestColon = { s = "Best: {1}", ex = "Best: 290 (a game card: your best score)" },
	best = { s = "Best {1}", ex = "Best 1,290 (your best score, in a small box beside the score)" },
	reward = { s = "Reward: {1}", ex = "Reward: +50 Coins (a run's reward)" },
	rewardLeft = { s = "Reward: {1}  ({2}/{3} rewards left today)", ex = "Reward: +50 Coins  (12/15 rewards left today)" },
	capped = { s = "Today's {1} rewards are used up: back at midnight UTC", ex = "Today's 15 rewards are used up: back at midnight UTC" },
	higherLeft = { s = "Score higher for a bigger reward  ({1}/{2} rewards left today)", ex = "Score higher for a bigger reward  (12/15 rewards left today)" },
	scoreFor = { s = "Score {1} for a reward", ex = "Score 20 for a reward (the lowest paying score)" },
	scoreForLeft = { s = "Score {1} for a reward  ({2}/{3} rewards left today)", ex = "Score 20 for a reward  (12/15 rewards left today)" },
	capTip = { s = "Each run that scores a reward pays, {1} a day (UTC). Bests and the Top 10 count every run.", ex = "Each run that scores a reward pays, 15 a day (UTC). Bests and the Top 10 count every run. (a tooltip)" },
}
