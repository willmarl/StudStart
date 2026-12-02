--[[
	The Mini Games' save fragment: d.Minigames = { Best = { [gameId] = score }, Runs, Day, DayRuns }.
	  Best     your best score per game (the Top 10s are written from it)
	  Runs     finished runs, ever (also the counter MinigameRuns, which quests read)
	  Day      the UTC day of DayRuns; DayRuns = rewarded runs that day (the daily cap)
	Repair: shared/MinigameMath.sanitize (unknown games and junk dropped).
]]

local MinigameMath = require(script.Parent.MinigameMath)

local MinigameSave = {}

MinigameSave.field = "Minigames"
MinigameSave.default = { Best = {}, Runs = 0, Day = 0, DayRuns = 0 }

function MinigameSave.sanitize(v: any, _d: any): any
	return MinigameMath.sanitize(v)
end

return MinigameSave
