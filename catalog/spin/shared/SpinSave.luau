--[[
	The wheel's save fragment: d.Spin = { NextFree, Banked, Spun, SinceMega }.
	  NextFree   os.time the free spin is ready (0 = now)
	  Banked     spins kept for later (rewards, the Robux packs), capped at SpinConfig.maxBanked
	  Spun       spins ever
	  SinceMega  spins since the MEGA prize last came up (the pity counter)
]]

local SpinSave = {}

SpinSave.field = "Spin"
SpinSave.default = { NextFree = 0, Banked = 0, Spun = 0, SinceMega = 0 }

local function int(v: any): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return 0
	end
	return math.max(0, math.floor(v))
end

function SpinSave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { NextFree = 0, Banked = 0, Spun = 0, SinceMega = 0 }
	end
	return { NextFree = int(v.NextFree), Banked = int(v.Banked), Spun = int(v.Spun), SinceMega = int(v.SinceMega) }
end

return SpinSave
