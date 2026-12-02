--[[
	Playtime gifts' save fragment (Shared/Core/Save adds it to every save):
	  d.Gifts = { Day = the UTC day, Seconds = seconds played that day, Claimed = { ["3"] = true } }
	Additive (old saves get the default on their next load), no version bump. The lifetime play
	time is the core counter d.Counters.PlaySeconds (the same tick adds to it; quests read it).
]]

local PlaytimeMath = require(script.Parent.PlaytimeMath)

local PlaytimeSave = {}

PlaytimeSave.field = "Gifts"
PlaytimeSave.default = PlaytimeMath.empty()

function PlaytimeSave.sanitize(v: any, _d: any): any
	return PlaytimeMath.clean(v)
end

return PlaytimeSave
