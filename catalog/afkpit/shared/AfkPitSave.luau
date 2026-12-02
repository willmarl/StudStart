--[[
	The AFK Pit's save fragment: d.AfkPit = { Seconds, Earned }.
	  Seconds  seconds spent earning on a spot (ever)
	  Earned   {{currency}} the pit paid (ever, before any reset)
	Quests and boards read the counters (AfkSeconds, CurrencyEarned) instead.
]]

local AfkPitSave = {}

AfkPitSave.field = "AfkPit"
AfkPitSave.default = { Seconds = 0, Earned = 0 }

local function whole(v: any): number
	local n = tonumber(v)
	return if n and n == n and n >= 0 and n < math.huge then math.floor(n) else 0
end

function AfkPitSave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { Seconds = 0, Earned = 0 }
	end
	v.Seconds = whole(v.Seconds)
	v.Earned = whole(v.Earned)
	return v
end

return AfkPitSave
