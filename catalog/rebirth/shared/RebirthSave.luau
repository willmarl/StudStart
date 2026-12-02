--[[
	Rebirth's save fragment (Shared/Core/Save adds it to every save): d.Rebirth = { Count }.
	  Count  rebirths done (the multiplier and the next cost come from it)
	The counter d.Counters.Rebirths mirrors it for quests and boards.
]]

local RebirthSave = {}

RebirthSave.field = "Rebirth"
RebirthSave.default = { Count = 0 }

function RebirthSave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { Count = 0 }
	end
	local n = tonumber(v.Count)
	v.Count = if n and n == n and n >= 0 and n < math.huge then math.floor(n) else 0
	return v
end

return RebirthSave
