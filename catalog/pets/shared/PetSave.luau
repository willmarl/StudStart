--[[
	Pets' save fragment (Shared/Core/Save adds it to every save): d.Pets = { NextId, List, Equipped, Manual }.
	  NextId    the next pet's id (ids are never reused)
	  List      { { Id = number, Kind = PetConfig id } }: every pet owned, one entry per copy
	  Equipped  { Id }: the pets out, in slot order (always ids from List)
	  Manual    true once the player equips / unequips by hand (new pets then only fill free slots);
	            false = automatic: new pets keep the best set out (Equip Best turns it back on)
	Repair: junk entries and kinds this game no longer has are dropped (a removed pet must not
	break a save); Equipped keeps only owned ids, no duplicates, at most the slots.
]]

local PetConfig = require(script.Parent.PetConfig)

local PetSave = {}

PetSave.field = "Pets"
PetSave.default = { NextId = 1, List = {}, Equipped = {}, Manual = false }

function PetSave.sanitize(v: any, d: any): any
	if type(v) ~= "table" then
		return { NextId = 1, List = {}, Equipped = {}, Manual = false }
	end
	local list, ids, maxId = {}, {}, 0
	for _, p in (if type(v.List) == "table" then v.List else {}) do
		if type(p) == "table" and type(p.Id) == "number" and p.Id == p.Id and PetConfig.byId[p.Kind] and not ids[p.Id] then
			local id = math.floor(p.Id)
			ids[id] = true
			maxId = math.max(maxId, id)
			table.insert(list, { Id = id, Kind = p.Kind })
		end
	end
	local slots = PetConfig.slots + (if type(d) == "table" and type(d.Passes) == "table" and d.Passes.PetSlots then PetConfig.slotsPass else 0)
	local equipped, seen = {}, {}
	for _, id in (if type(v.Equipped) == "table" then v.Equipped else {}) do
		if type(id) == "number" and ids[id] and not seen[id] and #equipped < slots then
			seen[id] = true
			table.insert(equipped, id)
		end
	end
	local nextId = if type(v.NextId) == "number" and v.NextId == v.NextId then math.floor(v.NextId) else 1
	return { NextId = math.max(nextId, maxId + 1, 1), List = list, Equipped = equipped, Manual = v.Manual == true }
end

return PetSave
