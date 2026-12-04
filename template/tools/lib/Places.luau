--!nocheck
--[[
	Places parity for the doctor (tools/lib/Doctor), for a game with several places (one Rojo
	project per place: default.project.json, the generated one, plus e.g. race.project.json;
	project.base.json is the generator's input, not a place). Vault rule: "Every place runs the
	shared code" (Engineering/Multiplayer and Places.md).

	The first place is default.project.json. Every other place must mount, at the same spot in
	the tree (the code finds them there), each of these the first place mounts:
	  core          src/shared (Config, Core, UI, Generated), src/client/Core, src/server/Core,
	                Packages
	  core-loaded   every feature's `save` fragment and `rewardKinds` modules: the core loads them
	                for every installed feature, in every place (Save waits for the fragment
	                forever; a missing reward kind breaks every grant of it)
	  every-place   the shared/ folder and the server / client entry module of each feature that
	                runs in every place: the ones in EVERY_PLACE (what players notice when it's
	                gone: sound, music, the trailer director), or with `everyPlace = true` in
	                feature.luau (`everyPlace = false` opts one of EVERY_PLACE out)
	  own shared    a feature the place runs (it mounts its client or server code) also gets its
	                shared/ folder
	And a place whose own entry script starts features from a list (`{ car = true, race = true }`)
	must list each every-place feature it mounts on that side, or the code ships but never starts.
	A mount may be the folder itself, a parent folder, or for an entry module the module file.
]]

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Places = {}

local EVERY_PLACE = { sound = true, music = true, trailer = true }
local CORE = { "src/shared", "src/client/Core", "src/server/Core", "Packages" }
local SCRIPT_EXT = { ".server.luau", ".client.luau", ".server.lua", ".client.lua", ".luau", ".lua" }

local function norm(p: string): string
	p = string.gsub(p, "\\", "/")
	p = string.gsub(p, "^%./", "")
	p = string.gsub(p, "/+$", "")
	for _, e in SCRIPT_EXT do
		if string.sub(p, -#e) == e then
			return string.sub(p, 1, -#e - 1)
		end
	end
	return p
end

-- Every $path in a project tree: { fs (normalized), raw, inst = "Service.Folder.Name" }.
function Places.mounts(project: any): { any }
	local out = {}
	local function walk(node: any, inst: string)
		local p = node["$path"]
		if type(p) == "table" then
			p = p.optional
		end
		if type(p) == "string" then
			table.insert(out, { fs = norm(p), raw = p, inst = inst })
		end
		for k, v in node do
			if type(k) == "string" and string.sub(k, 1, 1) ~= "$" and type(v) == "table" then
				walk(v, if inst == "" then k else inst .. "." .. k)
			end
		end
	end
	walk(project.tree or {}, "")
	return out
end

-- Where a file or folder lands in a place (instance path), or nil when nothing mounts it.
function Places.resolve(mounts: { any }, path: string): string?
	local best
	for _, m in mounts do
		if (path == m.fs or string.sub(path, 1, #m.fs + 1) == m.fs .. "/") and (not best or #m.fs > #best.fs) then
			best = m
		end
	end
	if not best then
		return nil
	end
	local rest = string.sub(path, #best.fs + 2)
	return if rest == "" then best.inst else best.inst .. "." .. string.gsub(rest, "/", ".")
end

-- The place files in the game folder, the first place first.
function Places.list(): { string }
	local out = {}
	for _, name in fs.readDir(".") do
		if string.match(name, "%.project%.json$") and name ~= "project.base.json" and fs.isFile(name) then
			table.insert(out, name)
		end
	end
	table.sort(out, function(a, b)
		if (a == "default.project.json") ~= (b == "default.project.json") then
			return a == "default.project.json"
		end
		return a < b
	end)
	return out
end

local function everyPlace(id: string, m: any): boolean
	if m.everyPlace ~= nil then
		return m.everyPlace == true
	end
	return EVERY_PLACE[id] == true
end

-- The module path a manifest entry ("client/SoundClient") points at.
local function entryPath(id: string, entry: any): string?
	if type(entry) ~= "string" then
		return nil
	end
	return `src/features/{id}/{entry}`
end

-- Runs the parity check; add(level, rule, where, fix) per finding. manifests = Gen.manifests(".").
function Places.run(add: (string, string, string, string) -> (), manifests: { [string]: any })
	local names = Places.list()
	if #names < 2 then
		return
	end
	local projects = {}
	for _, name in names do
		local ok, project = pcall(serde.decode, "json", fs.readFile(name))
		if not ok then
			add("fail", "places", name, `not valid JSON: {project}`)
			return
		end
		projects[name] = Places.mounts(project)
	end
	local first = names[1]
	local firstMounts = projects[first]

	-- What every place needs: { path, why }, kept when the first place mounts it.
	local required = {}
	local function need(path: string?, why: string)
		for _, r in required do
			if path == r.path or (path and string.sub(path, 1, #r.path + 1) == r.path .. "/") then
				return -- already covered by a folder required for another reason
			end
		end
		if path and Places.resolve(firstMounts, path) then
			table.insert(required, { path = path, why = why })
		end
	end
	for _, path in CORE do
		if fs.isDir(path) then
			need(path, "core")
		end
	end
	local ids = {}
	for id in manifests do
		table.insert(ids, id)
	end
	table.sort(ids)
	local every = {}
	for _, id in ids do
		local m = manifests[id]
		if everyPlace(id, m) then
			every[id] = m
			if fs.isDir(`src/features/{id}/shared`) then
				need(`src/features/{id}/shared`, `{id} runs in every place`)
			end
			need(entryPath(id, m.server), `{id} runs in every place`)
			need(entryPath(id, m.client), `{id} runs in every place`)
		end
	end
	for _, id in ids do
		local m = manifests[id]
		need(entryPath(id, m.save), `the core loads {id}'s save fragment in every place`)
		if type(m.rewardKinds) == "table" then
			for _, kinds in m.rewardKinds do
				need(entryPath(id, kinds), `the core loads {id}'s reward kinds in every place`)
			end
		end
	end

	for i = 2, #names do
		local place = names[i]
		local mounts = projects[place]
		local reported = {}
		local function compare(path: string, why: string)
			for _, r in reported do
				if string.sub(r, 1, #path + 1) == path .. "/" then
					return -- a module inside it is already reported
				end
			end
			local want = Places.resolve(firstMounts, path)
			local got = Places.resolve(mounts, path)
			if got ~= want then
				table.insert(reported, path)
			end
			if not got then
				add("fail", "places", `{place}: {path} not mounted ({why})`, `mount it at {want} as {first} does ("$path": "{path}" or a parent folder)`)
			elseif got ~= want then
				add("fail", "places", `{place}: {path} mounted at {got} ({why})`, `mount it at {want}, where the code looks for it (as {first})`)
			end
		end
		for _, r in required do
			compare(r.path, r.why)
		end
		-- A feature this place runs brings its own shared folder.
		local runs = {}
		for _, m in mounts do
			local id, side = string.match(m.fs, "^src/features/([%w_]+)/(%a+)")
			if id and (side == "client" or side == "server") then
				runs[id] = true
			end
		end
		for _, id in ids do
			local path = `src/features/{id}/shared`
			if runs[id] and not every[id] and fs.isDir(path) and Places.resolve(firstMounts, path) then
				compare(path, `the place runs {id}'s code`)
			end
		end
		-- The place's own entry scripts that start features from a list.
		for _, m in mounts do
			local side = string.match(m.raw, "%.(%a+)%.luau?$")
			if (side == "client" or side == "server") and not Places.resolve(firstMounts, m.fs) and fs.isFile(m.raw) then
				local src = fs.readFile(m.raw)
				local listed, count = {}, 0
				for id in string.gmatch(src, "([%w_]+)%s*=%s*true") do
					if manifests[id] and not listed[id] then
						listed[id] = true
						count += 1
					end
				end
				if count >= 2 then
					for _, id in ids do
						local mf = every[id]
						local entry = mf and entryPath(id, mf[side])
						if entry and Places.resolve(mounts, entry) and not listed[id] then
							add("fail", "places", `{place}: {m.raw} starts listed features only; {id} is not listed`, `add {id} = true to its list (it runs in every place)`)
						end
					end
				end
			end
		end
	end
end

return Places
