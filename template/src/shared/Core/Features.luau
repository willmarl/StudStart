--[[
	Read access to the installed features (Shared/Generated/Registry, written by
	`lune run generate`). The core asks this module, never the Registry directly, so the
	Registry's shape can grow without touching every caller.

	Web analogy: the plugin manifest a framework reads at boot (like Next.js reading its
	routes folder): the core never imports a feature by name.
]]

local Registry = require(script.Parent.Parent.Generated.Registry)

local Features = {}

-- Feature ids in start order (a feature's `needs` come before it).
function Features.list(): { string }
	return Registry.features
end

-- The registry entry of one installed feature, or nil.
function Features.get(id: string): any?
	return Registry.byId[id]
end

function Features.has(id: string): boolean
	return Registry.byId[id] ~= nil
end

-- Every installed feature's entries of one kind, in start order, each tagged with its feature id.
-- e.g. Features.collect("dev") -> { { feature = "hello", label = ..., action = ... }, ... }
function Features.collect(kind: string): { any }
	local out = {}
	for _, id in Registry.features do
		local list = Registry.byId[id][kind]
		if type(list) == "table" then
			for _, item in list do
				local copy = table.clone(item)
				copy.feature = id
				table.insert(out, copy)
			end
		end
	end
	return out
end

-- The HUD entries of one slot ("nav" | "liveops" | "bottom" | "currency"), sorted by order.
function Features.hud(slot: string): { any }
	local out = {}
	for _, item in Features.collect("hud") do
		if item.slot == slot then
			table.insert(out, item)
		end
	end
	table.sort(out, function(a, b)
		local oa, ob = a.order or 100, b.order or 100
		if oa ~= ob then
			return oa < ob
		end
		return a.id < b.id
	end)
	return out
end

-- window id -> { feature, module } for every feature window.
function Features.windows(): { [string]: { feature: string, module: string } }
	local out = {}
	for _, id in Registry.features do
		for windowId, module in Registry.byId[id].windows or {} do
			out[windowId] = { feature = id, module = module }
		end
	end
	return out
end

-- Remote names every feature declared: (functions, events).
function Features.remotes(): ({ string }, { string })
	local fns, evs = {}, {}
	for _, id in Registry.features do
		local r = Registry.byId[id].remotes or {}
		for _, n in r.functions or {} do
			table.insert(fns, n)
		end
		for _, n in r.events or {} do
			table.insert(evs, n)
		end
	end
	return fns, evs
end

return Features
