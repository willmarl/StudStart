--[[
	The Starter Pack's save fragment (Shared/Core/Save adds it to every save):
	  d.Starter = { Bought = the pack was bought (one purchase ever), Shown = the pop-up was shown }
	Additive, no version bump.
]]

local StarterMath = require(script.Parent.StarterMath)

local StarterSave = {}

StarterSave.field = "Starter"
StarterSave.default = StarterMath.empty()

function StarterSave.sanitize(v: any, _d: any): any
	return StarterMath.clean(v)
end

return StarterSave
