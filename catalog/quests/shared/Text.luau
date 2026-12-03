--!strict
--[[
	The quests' translatable sentences (keys "quests.<name>"; shared/Core/Loc,
	docs/localization.md). Only sentences with a changing part: a quest whose target is 1 uses its
	kind's fixed `One` text (shared/QuestConfig), "Play for 1 minute" is fixed, and a bare
	"12 / 40" needs no key. A quest line's {n} is the target, already formatted ("40", "1.2K").
	A game's own quest kinds add their lines here (see QuestConfig's agent marker).
]]

return {
	plate = { s = "Step on the plate {n} times", ex = "Step on the plate 40 times (a quest)" },
	earn = { s = "Earn {n} {currency}", ex = "Earn 1.2K Coins (a quest; {currency} = the currency's name)" },
	spins = { s = "Spin the wheel {n} times", ex = "Spin the wheel 5 times (a quest)" },
	crates = { s = "Open {n} crates", ex = "Open 3 crates (a quest)" },
	rebirths = { s = "Rebirth {n} times", ex = "Rebirth 3 times (a quest)" },
	play = { s = "Play for {1} minutes", ex = "Play for 15 minutes (a quest)" },
	minutesOf = { s = "{1} / {2} min", ex = "7 / 15 min (a quest's progress: minutes played of the goal)" },
	claimedOf = { s = "{1} / {2} claimed", ex = "2 / 3 claimed (daily quests claimed of the set)" },
	finishAll = { s = "Finish all {1} dailies", ex = "Finish all 3 dailies (the daily set's bonus)" },
	allDone = { s = "All dailies done! {1}", ex = "All dailies done! +250 Coins, x2 Coins for 10 min (the bonus rewards)" },
	newIn = { s = "New quests in {1}", ex = "New quests in 5:12:09 (a live countdown)" },
	newWeeklyIn = { s = "New weekly quests in {1}", ex = "New weekly quests in 3d 4h (a live countdown)" },
	daysHours = { s = "{1}d {2}h", ex = "3d 4h (days and hours left)" },
	tabDaily = { s = "Daily {1}", ex = "Daily 2 (a tab: quests ready to claim)" },
	tabWeekly = { s = "Weekly {1}", ex = "Weekly 1 (a tab: quests ready to claim)" },
}
