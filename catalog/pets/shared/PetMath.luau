--[[
	Pets' rules, PURE (the server decides with them, the windows preview with them, the checks
	test them). Everything changes the save table it's given; the server runs it inside
	Data.Update.

	  PetMath.def(kind), .rank(kind)       a pet's config, its sort rank (rarity, then order)
	  PetMath.slots(d), .storage(d)         pets out at once / pets kept (passes included)
	  PetMath.count(d), .room(d), .canAdd(d, n)
	  PetMath.add(d, kind) -> pet           stores a pet, then autoFill (the best set out, or free slots
	                                      only after the player picked by hand: d.Pets.Manual)
	                                        No storage check: a crate checks canAdd first, and a
	                                        free reward always lands (a reward is never lost).
	  PetMath.toggle(d, id) -> (ok, why?)   equip / unequip one pet
	  PetMath.equipBest(d), .unequipAll(d)
	  PetMath.delete(d, ids) -> (ok, why?, n)   delete pets by id (the request is checked here)
	  PetMath.boost(d, kind) -> x           the Boosts source: 1 + the equipped pets' boosts
	  PetMath.outKinds(d) -> { kind }       the equipped kinds in slot order (followers, attribute)
	  PetMath.items(d) -> { item }          every pet as a generic item (catalog `inventory`)
]]

local PetConfig = require(script.Parent.PetConfig)
local Game = require(script.Parent.Parent.Parent.Config.Game)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local PetMath = {}

PetMath.MAX_DELETE = 100 -- most pets one delete request may take

function PetMath.def(kind: string): any?
	return PetConfig.byId[kind]
end

function PetMath.rarityRank(rarity: string?): number
	return table.find(PetConfig.LADDER, rarity or "") or 0
end

-- Rarest first, then the later pet in the config (its sets climb), as Equip Best picks.
function PetMath.rank(kind: string): number
	local p = PetConfig.byId[kind]
	if not p then
		return 0
	end
	return PetMath.rarityRank(p.rarity) * 1000 + p.order
end

function PetMath.slots(d: any): number
	return PetConfig.slots + (if d.Passes and d.Passes.PetSlots then PetConfig.slotsPass else 0)
end

function PetMath.storage(d: any): number
	return PetConfig.storage + (if d.Passes and d.Passes.PetStorage then PetConfig.storagePass else 0)
end

function PetMath.count(d: any): number
	return #d.Pets.List
end

function PetMath.room(d: any): number
	return math.max(0, PetMath.storage(d) - PetMath.count(d))
end

function PetMath.canAdd(d: any, n: number): boolean
	return n <= PetMath.room(d)
end

-- The refusal when `n` new pets don't fit. `player` (the server): in that player's language
-- (Loc.forPlayer: the client shows the reason as is); else the client's own (Loc.t).
function PetMath.roomText(d: any, n: number, player: any?): string
	local room = PetMath.room(d)
	if room <= 0 then
		return "Pet storage full"
	elseif room == 1 then
		return "Room for 1 more pet"
	end
	local args = { n = tostring(room) }
	return if player then Loc.forPlayer(player, "pets.roomMany", args) else Loc.t("pets.roomMany", args)
end

function PetMath.add(d: any, kind: string): any
	assert(PetConfig.byId[kind], `unknown pet {tostring(kind)}`)
	local P = d.Pets
	local pet = { Id = P.NextId, Kind = kind }
	P.NextId += 1
	table.insert(P.List, pet)
	PetMath.autoFill(d)
	return pet
end

local function owns(d: any, id: any): boolean
	if type(id) ~= "number" then
		return false
	end
	for _, p in d.Pets.List do
		if p.Id == id then
			return true
		end
	end
	return false
end

function PetMath.toggle(d: any, id: unknown): (boolean, string?)
	if not owns(d, id) then
		return false, "No such pet"
	end
	local E = d.Pets.Equipped
	local i = table.find(E, id)
	if i then
		table.remove(E, i)
		d.Pets.Manual = true -- (the player chose: new pets stop reshuffling the slots)
		return true, nil
	elseif #E >= PetMath.slots(d) then
		return false, "All pet slots are full"
	end
	table.insert(E, id :: number)
	d.Pets.Manual = true
	return true, nil
end

function PetMath.equipBest(d: any)
	local list = table.clone(d.Pets.List)
	table.sort(list, function(a, b)
		local ra, rb = PetMath.rank(a.Kind), PetMath.rank(b.Kind)
		return if ra ~= rb then ra > rb else a.Id < b.Id
	end)
	d.Pets.Equipped = {}
	for i = 1, math.min(#list, PetMath.slots(d)) do
		table.insert(d.Pets.Equipped, list[i].Id)
	end
	d.Pets.Manual = false -- (back to automatic: new pets keep the best set out)
end

-- After a new pet: automatic (the player never picked by hand, or pressed Equip Best) keeps the
-- BEST set out; after a manual equip / unequip, only free slots fill, with the best unequipped pets.
-- (Studio run 2026-11-30: pets went out in hatch order, two +5% pups out while a +20% bunny sat.)
function PetMath.autoFill(d: any)
	if not d.Pets.Manual then
		PetMath.equipBest(d)
		return
	end
	local E = d.Pets.Equipped
	if #E >= PetMath.slots(d) then
		return
	end
	local free = {}
	for _, p in d.Pets.List do
		if not table.find(E, p.Id) then
			table.insert(free, p)
		end
	end
	table.sort(free, function(a, b)
		local ra, rb = PetMath.rank(a.Kind), PetMath.rank(b.Kind)
		return if ra ~= rb then ra > rb else a.Id < b.Id
	end)
	for _, p in free do
		if #E >= PetMath.slots(d) then
			break
		end
		table.insert(E, p.Id)
	end
end

function PetMath.unequipAll(d: any)
	d.Pets.Equipped = {}
	d.Pets.Manual = true -- (an empty set the player chose stays empty)
end

-- A delete request (a public endpoint: `ids` is checked). Equipped pets may be deleted too.
function PetMath.delete(d: any, ids: unknown): (boolean, string?, number)
	if type(ids) ~= "table" or #ids == 0 or #ids > PetMath.MAX_DELETE then
		return false, "Bad request", 0
	end
	local want = {}
	for _, id in ids :: { any } do
		if not owns(d, id) or want[id] then
			return false, "No such pet", 0
		end
		want[id] = true
	end
	local keep = {}
	for _, p in d.Pets.List do
		if not want[p.Id] then
			table.insert(keep, p)
		end
	end
	d.Pets.List = keep
	local eq = {}
	for _, id in d.Pets.Equipped do
		if not want[id] then
			table.insert(eq, id)
		end
	end
	d.Pets.Equipped = eq
	return true, nil, #ids :: { any }
end

-- The Boosts source (Shared/Core/Boosts): equipped pets add their boosts to the currency.
function PetMath.boost(d: any, kind: string): number
	if kind ~= Game.currency.key or type(d.Pets) ~= "table" then
		return 1
	end
	local kinds = {}
	for _, p in d.Pets.List do
		kinds[p.Id] = p.Kind
	end
	local add = 0
	for _, id in d.Pets.Equipped do
		local p = PetConfig.byId[kinds[id] or ""]
		if p then
			add += p.boost or 0
		end
	end
	return 1 + add
end

function PetMath.outKinds(d: any): { string }
	local kinds = {}
	for _, p in d.Pets.List do
		kinds[p.Id] = p.Kind
	end
	local out = {}
	for _, id in d.Pets.Equipped do
		if kinds[id] then
			table.insert(out, kinds[id])
		end
	end
	return out
end

-- "10" for a boost share of 0.1 (the percent, formatted).
function PetMath.boostPct(share: number): string
	return tostring(math.floor(share * 100 + 0.5))
end

-- "+10% Coins" for a boost share (a keyed sentence: the client's language).
function PetMath.boostText(share: number): string
	return Loc.t("pets.boost", { pct = PetMath.boostPct(share), currency = Game.currency.name })
end

-- Every pet as a generic inventory item (catalog `inventory` lists them under "Pets").
function PetMath.items(d: any): { any }
	local out = {}
	if type(d.Pets) ~= "table" then
		return out
	end
	for _, p in d.Pets.List do
		local def = PetConfig.byId[p.Kind]
		if def then
			table.insert(out, {
				id = "pet:" .. p.Id,
				kind = "Pets",
				item = p.Kind,
				name = def.name,
				rarity = def.rarity,
				level = 1,
				equipped = table.find(d.Pets.Equipped, p.Id) ~= nil,
				stat = PetMath.boostText(def.boost or 0),
			})
		end
	end
	return out
end

return PetMath
