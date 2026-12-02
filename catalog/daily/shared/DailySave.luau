--[[
	The calendar's save fragment: d.Daily = { Day, Last, Rounds }.
	  Day     the calendar day (1-7) claimed last, 0 = none yet
	  Last    the UTC day number of that claim (0 = never)
	  Rounds  full rounds done (day-7 claims)
]]

local DailySave = {}

DailySave.field = "Daily"
DailySave.default = { Day = 0, Last = 0, Rounds = 0 }

local function int(v: any, lo: number, hi: number?): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return lo
	end
	local n = math.max(lo, math.floor(v))
	return if hi then math.min(hi, n) else n
end

function DailySave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { Day = 0, Last = 0, Rounds = 0 }
	end
	return { Day = int(v.Day, 0, 7), Last = int(v.Last, 0), Rounds = int(v.Rounds, 0) }
end

return DailySave
