--[[
	Hello's save fragment (Shared/Core/Save adds it to every save): d.Hello = { Waves, Day }.
	  Waves  waves ever (also the "waves" reward kind's target)
	  Day    the UTC day of the last paid wave (one paid wave a day)
]]

local HelloSave = {}

HelloSave.field = "Hello"
HelloSave.default = { Waves = 0, Day = 0 }

function HelloSave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { Waves = 0, Day = 0 }
	end
	v.Waves = if type(v.Waves) == "number" and v.Waves >= 0 then math.floor(v.Waves) else 0
	v.Day = if type(v.Day) == "number" then math.floor(v.Day) else 0
	return v
end

return HelloSave
