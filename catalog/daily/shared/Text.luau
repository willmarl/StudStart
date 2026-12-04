--!strict
--[[
	The daily calendar's translatable sentences (keys "daily.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part; a card's "2.5K Coins" / "x2 Coins"
	(a number and the currency's name, no words) needs none.
]]

return {
	day = { s = "Day {1}", ex = "Day 3 (a calendar card's label)" },
	round = { s = "Round {1}", ex = "Round 2 (every 7 days claimed is a round)" },
	daysTag = { s = "{1} DAYS!", ex = "4 DAYS! (a tag on the Unlock All button: the days it unlocks)" },
	nextIn = { s = "Next reward in {1}", ex = "Next reward in 23:59:59 (a live countdown)" },
	newRoundIn = { s = "New round in {1}", ex = "New round in 23:59:59 (a live countdown)" },
	dayUnlocked = { s = "Day {1} unlocked!", ex = "Day 5 unlocked! (a bought day's popup)" },
	daysUnlocked = { s = "Days {1}-{2} unlocked!", ex = "Days 4-7 unlocked! (the first and last day bought)" },
	boughtDay = { s = "{item}: Day {day} unlocked!", ex = "Skip Day: Day 5 unlocked! (a purchase toast; {item} is the product's name)" },
	boughtDays = {
		s = "{item}: Days {first}-{last} unlocked!",
		ex = "Unlock All: Days 4-7 unlocked! (a purchase toast; {item} is the product's name)",
	},
}
