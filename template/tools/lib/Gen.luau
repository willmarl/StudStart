--!nocheck
--[[
	The generator: reads every installed feature's manifest (src/features/<id>/feature.luau) and
	writes the files the core reads, so adding or removing a feature never edits shared code:
	  src/shared/Generated/Registry.luau   the features in `needs` order + what each plugs in
	  default.project.json                 project.base.json + each feature's server / client /
	                                       shared folder and the game's src/game folders mapped in
	  docs/FEATURES.md                     one line per installed feature (agents read this)
	  docs/loc/<Game>-source.csv           every Text table's keyed sentences, for the cloud
	                                       localization table (tools/lib/LocTables, docs/localization.md)
	Deterministic: the same features always give byte-identical files (sorted keys).

	Used by the game's `lune run generate` and by StudStart's new / add / remove.
	  Gen.run(gameDir) -> { features = { id }, wrote = { path }, problems = { string } }
	  Gen.manifests(gameDir) -> { [id] = manifest }, Gen.order(manifests) -> { id }
	  Gen.loadManifest(path) -> manifest
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local LocTables = require("./LocTables")

local Gen = {}

local SIDES = { "server", "client", "shared" }

function Gen.loadManifest(path: string): any
	local chunk = luau.load(fs.readFile(path), { debugName = path, environment = {} })
	local m = chunk()
	assert(type(m) == "table" and type(m.id) == "string", `{path}: a manifest returns a table with an id`)
	return m
end

function Gen.manifests(gameDir: string): { [string]: any }
	local out = {}
	local dir = gameDir .. "/src/features"
	if not fs.isDir(dir) then
		return out
	end
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}/feature.luau`
		if fs.isFile(path) then
			local m = Gen.loadManifest(path)
			assert(m.id == name, `{path}: id "{m.id}" must match its folder "{name}"`)
			out[name] = m
		end
	end
	return out
end

-- Start order: every feature after the ones it needs; ties alphabetical (deterministic).
function Gen.order(ms: { [string]: any }): ({ string }, { string })
	local problems, out, state = {}, {}, {}
	local ids = {}
	for id in ms do
		table.insert(ids, id)
	end
	table.sort(ids)
	local function visit(id: string, from: string?)
		if state[id] == "done" then
			return
		elseif state[id] == "busy" then
			table.insert(problems, `needs cycle through {id}`)
			return
		elseif not ms[id] then
			table.insert(problems, `{from} needs "{id}", which isn't installed`)
			return
		end
		state[id] = "busy"
		local needs = table.clone(ms[id].needs or {})
		table.sort(needs)
		for _, n in needs do
			visit(n, id)
		end
		state[id] = "done"
		table.insert(out, id)
	end
	for _, id in ids do
		visit(id, nil)
	end
	return out, problems
end

-- "server/QuestService" -> ("server", "QuestService")
local function split(path: string?): (string?, string?)
	if type(path) ~= "string" then
		return nil, nil
	end
	return string.match(path, "^(%a+)/([%w_]+)$")
end

-- The registry entry of one manifest, and the problems found (missing files, bad paths).
function Gen.entry(gameDir: string, m: any): (any, { string })
	local problems = {}
	local base = `{gameDir}/src/features/{m.id}`
	local function module(path: string?, want: string?): string?
		if path == nil then
			return nil
		end
		local side, name = split(path)
		if not side or (want and side ~= want) then
			table.insert(problems, `{m.id}: "{path}" must be "{want or "side"}/Module"`)
			return nil
		end
		if not fs.isFile(`{base}/{side}/{name}.luau`) then
			table.insert(problems, `{m.id}: {side}/{name}.luau is missing`)
		end
		return name
	end
	local e = {
		id = m.id,
		name = m.name or m.id,
		needs = m.needs or {},
		settings = m.settings or {},
		save = module(m.save, "shared"),
		server = module(m.server, "server"),
		client = module(m.client, "client"),
		windows = {},
		hud = m.hud or {},
		dev = m.dev or {},
		remotes = { functions = (m.remotes and m.remotes.functions) or {}, events = (m.remotes and m.remotes.events) or {} },
		rewardKinds = {},
		products = m.products or {},
		passes = m.passes or {},
		analytics = m.analytics or {},
		counters = m.counters or {},
	}
	for windowId, path in m.windows or {} do
		e.windows[windowId] = module(path, "client")
	end
	for _, path in m.rewardKinds or {} do
		table.insert(e.rewardKinds, module(path, "shared"))
	end
	module(m.skin, "shared") -- (the look a game reskins: validated here, read by the doctor, not registered)
	for _, c in m.checks or {} do
		if not fs.isFile(`{base}/{c}.luau`) then
			table.insert(problems, `{m.id}: check {c}.luau is missing`)
		end
	end
	for _, h in e.hud do
		if type(h.slot) ~= "string" or type(h.id) ~= "string" then
			table.insert(problems, `{m.id}: a hud entry needs slot and id`)
		end
		if h.window and not (m.windows and m.windows[h.window]) then
			table.insert(problems, `{m.id}: hud {h.id} opens window "{h.window}", not in its windows`)
		end
	end
	for _, p in e.products do
		if type(p.key) ~= "string" or type(p.price) ~= "number" or type(p.name) ~= "string" then
			table.insert(problems, `{m.id}: a product needs key, name and price`)
		end
	end
	-- the tools a feature brought into the game's tools/ (`add` copies them; manifest `tools`)
	for _, t in m.tools or {} do
		if type(t) ~= "string" or not string.match(t, "^tools/.+%.luau$") then
			table.insert(problems, `{m.id}: tool "{tostring(t)}" must be "tools/<path>.luau"`)
		elseif not fs.isFile(`{gameDir}/{t}`) then
			table.insert(problems, `{m.id}: {t} is missing (lune run add {m.id} --force, from StudStart)`)
		end
	end
	return e, problems
end

--[[
	The world layout: every feature that builds things in the world declares footprints in its
	manifest (`world = { { id, w, d, zone, order? } }`, w along X, d along Z, studs), and the game
	declares its own fixed ones in src/game/world.luau (the spawn, the core loop's plate). This
	allocator gives each footprint a place so nothing overlaps, deterministically:
	  zone "front"  rows behind the game's fixed area (the spawn is at +Z, rows go toward -Z),
	                each row centred on X = 0, a walkway between rows
	  zone "back"   the same rows, after every front item (a new row)
	  zone "left" / "right"   columns beside everything placed so far, from the spawn's side back
	Every footprint is axis-aligned and its FRONT faces +Z (the spawn side). A feature lays its
	parts out in local offsets from its place's centre (Shared/Core/World).
	A game that wants a hand-made layout overrides a place in studstart.json:
	  "world": { "<feature>": { "<footprint>": { "x": 0, "z": -40 } } }
	Problems: two footprints closer than `margin`, or one off the baseplate (`bounds`).
	Web analogy: a CSS flex-wrap row of cards, with the page's header (spawn) fixed.
]]
local ZONES = { front = 1, back = 2, left = 3, right = 4 }

local function readJson(path: string): any?
	if not fs.isFile(path) then
		return nil
	end
	local ok, v = pcall(serde.decode, "json", fs.readFile(path))
	return if ok then v else nil
end

local function gameWorld(gameDir: string): any
	local path = gameDir .. "/src/game/world.luau"
	local w = if fs.isFile(path) then luau.load(fs.readFile(path), { debugName = path, environment = {} })() else {}
	return {
		bounds = w.bounds or 256,
		margin = w.margin or 4,
		walkway = w.walkway or 8,
		fixed = w.fixed or {},
	}
end

-- -> world = { [owner] = { [footprintId] = { x, z, w, d } } } (owner "game" = the fixed ones),
--    problems
function Gen.layout(gameDir: string, ms: { [string]: any }, order: { string }): (any, { string })
	local cfg = gameWorld(gameDir)
	local overrides = ((readJson(gameDir .. "/studstart.json") or {}).world) or {}
	local world, problems, rects = {}, {}, {}
	local function put(owner: string, id: string, x: number, z: number, w: number, d: number)
		world[owner] = world[owner] or {}
		world[owner][id] = { x = x, z = z, w = w, d = d }
		table.insert(rects, { label = `{owner}.{id}`, x0 = x - w / 2, x1 = x + w / 2, z0 = z - d / 2, z1 = z + d / 2 })
	end
	for _, f in cfg.fixed do
		put("game", f.id, f.x, f.z, f.w, f.d)
	end
	-- the footprints to place, in a stable order
	local items = {}
	for _, owner in order do
		for _, f in (ms[owner].world or {}) do
			local o = overrides[owner] and overrides[owner][f.id]
			if type(f.id) ~= "string" or type(f.w) ~= "number" or type(f.d) ~= "number" then
				table.insert(problems, `{owner}: a world footprint needs id, w and d`)
			elseif type(o) == "table" and type(o.x) == "number" and type(o.z) == "number" then
				put(owner, f.id, o.x, o.z, f.w, f.d) -- (hand-placed: an obstacle for the rest)
			else
				table.insert(items, { owner = owner, id = f.id, w = f.w, d = f.d, zone = ZONES[f.zone or "front"] or 1, order = f.order or 50 })
			end
		end
	end
	table.sort(items, function(a, b)
		if a.zone ~= b.zone then
			return a.zone < b.zone
		elseif a.order ~= b.order then
			return a.order < b.order
		elseif a.owner ~= b.owner then
			return a.owner < b.owner
		end
		return a.id < b.id
	end)
	local usable = cfg.bounds - 2 * cfg.margin
	local gap, walk = cfg.walkway, cfg.walkway
	local zEdge = 0 -- the next row's front edge: behind everything fixed
	for _, r in rects do
		zEdge = math.min(zEdge, r.z0)
	end
	zEdge -= walk
	local row = {}
	local function flush()
		if #row == 0 then
			return
		end
		local width, depth = -gap, 0
		for _, it in row do
			width += it.w + gap
			depth = math.max(depth, it.d)
		end
		local x = -width / 2
		for _, it in row do
			-- (each item's FRONT on the row's front edge: shallow ones don't float mid-row)
			put(it.owner, it.id, x + it.w / 2, zEdge - it.d / 2, it.w, it.d)
			x += it.w + gap
		end
		zEdge -= depth + walk
		row = {}
	end
	local lastZone = nil
	local sides = { [3] = {}, [4] = {} }
	for _, it in items do
		if it.zone >= 3 then
			table.insert(sides[it.zone], it)
		else
			if lastZone and it.zone ~= lastZone then
				flush() -- (back items start their own row)
			end
			lastZone = it.zone
			local width = -gap
			for _, r in row do
				width += r.w + gap
			end
			if #row > 0 and width + gap + it.w > usable then
				flush()
			end
			table.insert(row, it)
		end
	end
	flush()
	-- the side columns clear everything placed so far on X
	local sideX = 0
	for _, r in rects do
		sideX = math.max(sideX, math.abs(r.x0), math.abs(r.x1))
	end
	local zTop = -math.huge
	for _, r in rects do
		if r.label:sub(1, 5) == "game." then
			zTop = math.max(zTop, r.z1)
		end
	end
	if zTop == -math.huge then
		zTop = 0
	end
	for zone, list in sides do
		local sign = if zone == 3 then -1 else 1
		local z = zTop
		for _, it in list do
			put(it.owner, it.id, sign * (sideX + walk + it.w / 2), z - it.d / 2, it.w, it.d)
			z -= it.d + walk
		end
	end
	-- the checks: no two footprints closer than `margin`, all on the baseplate
	local half = cfg.bounds / 2
	for i, a in rects do
		if a.x0 < -half or a.x1 > half or a.z0 < -half or a.z1 > half then
			table.insert(problems, `world: {a.label} is off the baseplate ({cfg.bounds} studs)`)
		end
		for j = i + 1, #rects do
			local b = rects[j]
			local m = cfg.margin
			if a.x0 < b.x1 + m and b.x0 < a.x1 + m and a.z0 < b.z1 + m and b.z0 < a.z1 + m then
				table.insert(problems, `world: {a.label} overlaps {b.label} (or is under {m} studs from it)`)
			end
		end
	end
	world.bounds = cfg.bounds
	return world, problems
end

-- Luau literal writer: sorted keys, tabs, so output is stable.
local function isArray(t: any): boolean
	local n = 0
	for k in t do
		if type(k) ~= "number" then
			return false
		end
		n += 1
	end
	for i = 1, n do
		if t[i] == nil then
			return false
		end
	end
	return true
end

local function key(k: any): string
	if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then
		return k
	end
	return "[" .. (if type(k) == "string" then string.format("%q", k) else tostring(k)) .. "]"
end

function Gen.luau(v: any, indent: string?): string
	local ind = indent or ""
	local t = type(v)
	if t == "string" then
		return string.format("%q", v)
	elseif t == "number" or t == "boolean" or t == "nil" then
		return tostring(v)
	elseif t ~= "table" then
		error(`Gen.luau: can't write a {t}`)
	end
	if next(v) == nil then
		return "{}"
	end
	local inner = ind .. "\t"
	local parts = {}
	if isArray(v) then
		for _, x in v do
			table.insert(parts, inner .. Gen.luau(x, inner) .. ",")
		end
	else
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		for _, k in keys do
			table.insert(parts, `{inner}{key(k)} = {Gen.luau(v[k], inner)},`)
		end
	end
	return "{\n" .. table.concat(parts, "\n") .. "\n" .. ind .. "}"
end

-- JSON writer: sorted keys, 2-space indent ("$"-keys first, as Rojo files usually read).
function Gen.json(v: any, indent: string?): string
	local ind = indent or ""
	local t = type(v)
	if t == "string" then
		return serde.encode("json", v)
	elseif t ~= "table" then
		return tostring(v)
	end
	local inner = ind .. "  "
	if isArray(v) and next(v) ~= nil then
		local parts = {}
		for _, x in v do
			table.insert(parts, inner .. Gen.json(x, inner))
		end
		return "[\n" .. table.concat(parts, ",\n") .. "\n" .. ind .. "]"
	end
	if next(v) == nil then
		return "{}"
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		local da, db = string.sub(a, 1, 1) == "$", string.sub(b, 1, 1) == "$"
		if da ~= db then
			return da
		end
		return a < b
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, `{inner}{serde.encode("json", k)}: {Gen.json(v[k], inner)}`)
	end
	return "{\n" .. table.concat(parts, ",\n") .. "\n" .. ind .. "}"
end

-- The project file: project.base.json + the game's and every feature's folders.
function Gen.project(gameDir: string, order: { string }): any
	local base = serde.decode("json", fs.readFile(gameDir .. "/project.base.json"))
	local tree = base.tree
	local roots = {
		shared = tree.ReplicatedStorage.Shared,
		server = tree.ServerScriptService.Server,
		client = tree.StarterPlayer.StarterPlayerScripts.Client,
	}
	for _, side in SIDES do
		local node = roots[side]
		if fs.isDir(`{gameDir}/src/game/{side}`) then
			node.Game = { ["$path"] = `src/game/{side}` }
		end
		local folder = { ["$className"] = "Folder" }
		for _, id in order do
			if fs.isDir(`{gameDir}/src/features/{id}/{side}`) then
				folder[id] = { ["$path"] = `src/features/{id}/{side}` }
			end
		end
		node.Features = folder
	end
	-- The smoke runner (Studio): ServerStorage.Smoke.<id> = each installed feature's smoke.luau
	-- as a ModuleScript (it returns "PASS ..." / "FAIL ..."), plus RunAll. Inert on a live server:
	-- nothing requires them; the main use is `return require(game.ServerStorage.Smoke.RunAll:Clone())`
	-- pasted into Studio's execute_luau (Server) while Playing.
	local smoke = { ["$className"] = "Folder" }
	if fs.isFile(`{gameDir}/src/smoke/RunAll.luau`) then
		smoke.RunAll = { ["$path"] = "src/smoke/RunAll.luau" }
	end
	local ms = Gen.manifests(gameDir)
	for _, id in order do
		local m = ms[id]
		if m and type(m.smoke) == "string" and fs.isFile(`{gameDir}/src/features/{id}/{m.smoke}.luau`) then
			smoke[id] = { ["$path"] = `src/features/{id}/{m.smoke}.luau` }
		end
	end
	tree.ServerStorage = tree.ServerStorage or {}
	tree.ServerStorage.Smoke = smoke
	return base
end

local function writeIfChanged(path: string, text: string, wrote: { string })
	if fs.isFile(path) and fs.readFile(path) == text then
		return
	end
	fs.writeFile(path, text)
	table.insert(wrote, path)
end

-- Everything the generator writes, as { path = text } (doctor compares, run writes).
function Gen.render(gameDir: string): ({ [string]: string }, { string }, { string })
	local ms = Gen.manifests(gameDir)
	local order, problems = Gen.order(ms)
	local byId = {}
	for _, id in order do
		local e, p = Gen.entry(gameDir, ms[id])
		byId[id] = e
		for _, x in p do
			table.insert(problems, x)
		end
	end
	local world, wp = Gen.layout(gameDir, ms, order)
	for _, x in wp do
		table.insert(problems, x)
	end
	local files = {}
	files["src/shared/Generated/Registry.luau"] = "-- GENERATED by `lune run generate` from src/features/*/feature.luau and src/game/world.luau. Do not edit by hand.\nreturn "
		.. Gen.luau({ features = order, byId = byId, world = world })
		.. "\n"
	files["default.project.json"] = Gen.json(Gen.project(gameDir, order)) .. "\n"
	local lines = { "# Installed features", "", "GENERATED by `lune run generate`. Each feature's card: src/features/<id>/CARD.md.", "" }
	if #order == 0 then
		table.insert(lines, "(none yet: `lune run add <id> --into <this game>` from StudStart)")
	end
	for _, id in order do
		local m = ms[id]
		local needs = if m.needs and #m.needs > 0 then ` (needs {table.concat(m.needs, ", ")})` else ""
		table.insert(lines, `- **{id}**: {m.summary or m.name or ""}{needs}`)
	end
	files["docs/FEATURES.md"] = table.concat(lines, "\n") .. "\n"
	-- the localization CSV: a feature brings its Text table, so add / remove change it
	local entries, locErrors = LocTables.all(gameDir)
	for _, x in locErrors do
		table.insert(problems, "loc: " .. x)
	end
	files[LocTables.csvPath(gameDir)] = LocTables.csv(entries)
	return files, order, problems
end

function Gen.run(gameDir: string): any
	local files, order, problems = Gen.render(gameDir)
	local wrote = {}
	if not fs.isDir(gameDir .. "/src/shared/Generated") then
		fs.writeDir(gameDir .. "/src/shared/Generated")
	end
	if not fs.isDir(gameDir .. "/docs/loc") then
		fs.writeDir(gameDir .. "/docs/loc")
	end
	local paths = {}
	for p in files do
		table.insert(paths, p)
	end
	table.sort(paths)
	for _, p in paths do
		writeIfChanged(`{gameDir}/{p}`, files[p], wrote)
	end
	return { features = order, wrote = wrote, problems = problems }
end

-- True when the generated files on disk match the manifests (doctor).
function Gen.fresh(gameDir: string): (boolean, { string })
	local files = Gen.render(gameDir)
	local stale = {}
	for p, text in files do
		local full = `{gameDir}/{p}`
		if not fs.isFile(full) or fs.readFile(full) ~= text then
			table.insert(stale, p)
		end
	end
	table.sort(stale)
	return #stale == 0, stale
end

return Gen
