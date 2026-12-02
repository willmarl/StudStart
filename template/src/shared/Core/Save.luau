--[[
	The save: its template and its repair (sanitize). PURE (no services): the server's
	Core/Data runs it on every load, and the checks run it in Lune.

	The save = the core fields below + one field per installed feature (its save fragment: a
	shared module named in its manifest `save`, returning { field, default, sanitize? }).
	Adding a feature adds its field; old saves get it filled in from `default` on their next
	load (additive, no version bump). Web analogy: a DB row whose columns are the core's plus
	each plugin's own JSON column, migrated lazily on read.

	Core fields:
	  Version      the save format (bump + migrate only when a core field changes meaning)
	  <currency>   the soft currency (Config/Game.currency.key, "Coins" by default)
	  Counters     { [key] = number }: lifetime totals any feature adds to and quests / boards read
	  Passes       { [passKey] = true }: game passes owned (Robux)
	  Purchases    { [purchaseId] = os.time() }: ProcessReceipt idempotency (the last 50 kept)
	  Robux        Robux spent here (analytics, spender boards)
	  Settings     { Music, Sfx } booleans
	  Timed        { [boostKey] = os.time() it ends }: timed multipliers (Core/Boosts)
]]

local Game = require(script.Parent.Parent.Config.Game)
local Features = require(script.Parent.Features)

local Save = {}

Save.VERSION = 1
Save.PURCHASES_KEPT = 50

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end
Save.deepCopy = deepCopy

local function num(v: any, default: number, min: number?): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return default
	end
	if min and v < min then
		return min
	end
	return v
end
Save.num = num

-- Every installed feature's save fragment, in start order: { { feature, field, default, sanitize? } }.
-- `featuresFolder` defaults to ReplicatedStorage.Shared.Features (the checks pass their own).
function Save.fragments(featuresFolder: any?): { any }
	local folder = featuresFolder or script.Parent.Parent:FindFirstChild("Features")
	local out = {}
	for _, id in Features.list() do
		local entry = Features.get(id)
		if entry.save then
			local mod = require(folder:WaitForChild(id):WaitForChild(entry.save))
			assert(type(mod.field) == "string", `feature {id}: its save fragment needs a field name`)
			table.insert(out, { feature = id, field = mod.field, default = mod.default, sanitize = mod.sanitize })
		end
	end
	return out
end

function Save.template(fragments: { any }?): any
	local d = {
		Version = Save.VERSION,
		[Game.currency.key] = 0,
		Counters = {},
		Passes = {},
		Purchases = {},
		Robux = 0,
		Settings = { Music = true, Sfx = true },
		Timed = {},
	}
	for _, f in fragments or {} do
		d[f.field] = deepCopy(f.default)
	end
	return d
end

-- Repairs a loaded save in place: wrong types back to defaults, missing fields filled in, then
-- each feature's own sanitize. Never throws on junk (a corrupt save must still load).
function Save.sanitize(d: any, fragments: { any }?): any
	local cur = Game.currency.key
	d.Version = num(d.Version, Save.VERSION, 1)
	d[cur] = math.floor(num(d[cur], 0, 0))
	d.Robux = num(d.Robux, 0, 0)
	for _, key in { "Counters", "Passes", "Purchases", "Timed" } do
		if type(d[key]) ~= "table" then
			d[key] = {}
		end
	end
	for k, v in d.Counters do
		if type(k) ~= "string" then
			d.Counters[k] = nil
		else
			d.Counters[k] = num(v, 0, 0)
		end
	end
	for k, v in d.Passes do
		if v ~= true then
			d.Passes[k] = nil
		end
	end
	for k, v in d.Timed do
		if type(v) ~= "number" then
			d.Timed[k] = nil
		end
	end
	-- receipts: keep the newest PURCHASES_KEPT (idempotency only needs recent ones)
	local ids = {}
	for id, at in d.Purchases do
		if type(at) ~= "number" then
			d.Purchases[id] = nil
		else
			table.insert(ids, id)
		end
	end
	if #ids > Save.PURCHASES_KEPT then
		table.sort(ids, function(a, b)
			return d.Purchases[a] > d.Purchases[b]
		end)
		for i = Save.PURCHASES_KEPT + 1, #ids do
			d.Purchases[ids[i]] = nil
		end
	end
	if type(d.Settings) ~= "table" then
		d.Settings = {}
	end
	for _, key in { "Music", "Sfx" } do
		if type(d.Settings[key]) ~= "boolean" then
			d.Settings[key] = true
		end
	end
	for _, f in fragments or {} do
		if d[f.field] == nil then
			d[f.field] = deepCopy(f.default)
		end
		if f.sanitize then
			local ok, fixed = pcall(f.sanitize, d[f.field], d)
			if ok and fixed ~= nil then
				d[f.field] = fixed
			elseif not ok then
				d[f.field] = deepCopy(f.default) -- (a sanitize that throws: the default, never a broken save)
			end
		end
	end
	return d
end

return Save
