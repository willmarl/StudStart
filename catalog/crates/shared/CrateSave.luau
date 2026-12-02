--[[
	Crates' save fragment: d.Crates = { Pity, Free, Opened }.
	  Pity    { [tierId] = opens in a row without the tier's top rarity } (the pity counter)
	  Free    { [tierId] = free crates held } (reward kind "crate": opened at the station, free)
	  Opened  crates ever opened
	Unknown tiers and junk are dropped; counts are whole and never negative.
]]

local CrateConfig = require(script.Parent.CrateConfig)

local CrateSave = {}

CrateSave.field = "Crates"
CrateSave.default = { Pity = {}, Free = {}, Opened = 0 }
CrateSave.MAX_FREE = 999

local function int(v: any): number
	local n = tonumber(v)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return math.max(0, math.floor(n))
end

function CrateSave.sanitize(v: any, _d: any): any
	if type(v) ~= "table" then
		return { Pity = {}, Free = {}, Opened = 0 }
	end
	local pity, free = {}, {}
	local P = if type(v.Pity) == "table" then v.Pity else {}
	local F = if type(v.Free) == "table" then v.Free else {}
	for _, t in CrateConfig.tiers do
		local p = int(P[t.id])
		if p > 0 then
			pity[t.id] = math.min(p, t.pity)
		end
		local f = math.min(int(F[t.id]), CrateSave.MAX_FREE)
		if f > 0 then
			free[t.id] = f
		end
	end
	return { Pity = pity, Free = free, Opened = int(v.Opened) }
end

return CrateSave
