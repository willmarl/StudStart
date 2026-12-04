--!nocheck
--[[
	add / remove, the shared work (tools/add, tools/remove, tools/new):
	  Install.add(gameDir, ids, { force?, set?, noChecks? }) -> report
	  Install.remove(gameDir, ids, { force? }) -> report
	Copies catalog/<id> into <game>/src/features/<id> (needs first; settings substituted), and
	the tools it brings (manifest `tools`: catalog/<id>/tools/... -> <game>/tools/..., e.g. the
	trailer's tools/trailer/assemble.luau, run in the game as `lune run tools/trailer/assemble`),
	regenerates (Registry, project file, FEATURES.md), runs that feature's checks in the game,
	and collects the `TODO(agent)` markers left for the agent.
]]

local fs = require("@lune/fs")
local Cli = require("./Cli")
local Gen = require("../../template/tools/lib/Gen")

local Install = {}

local function wiring(m: any): string
	local parts = {}
	if m.save then
		table.insert(parts, "save " .. m.save)
	end
	local r = m.remotes or {}
	local nr = #(r.functions or {}) + #(r.events or {})
	if nr > 0 then
		table.insert(parts, `remotes x{nr}`)
	end
	if m.server then
		table.insert(parts, "server " .. m.server)
	end
	if m.client then
		table.insert(parts, "client " .. m.client)
	end
	for _, h in m.hud or {} do
		table.insert(parts, `hud {h.slot}:{h.id}`)
	end
	local nw = 0
	for _ in m.windows or {} do
		nw += 1
	end
	if nw > 0 then
		table.insert(parts, `windows x{nw}`)
	end
	if m.dev and #m.dev > 0 then
		table.insert(parts, `dev x{#m.dev}`)
	end
	if m.products and #m.products > 0 then
		table.insert(parts, `products x{#m.products}`)
	end
	for _, t in m.tools or {} do
		table.insert(parts, "tool " .. t)
	end
	return table.concat(parts, ", ")
end

local function settingsVars(base: { [string]: string }, m: any, cfg: any, set: any?): { [string]: string }
	local vars = table.clone(base)
	for k, v in m.settings or {} do
		vars[k] = Cli.substitute(tostring(v), base)
	end
	for k, v in (cfg.settings and cfg.settings[m.id]) or {} do
		vars[k] = tostring(v)
	end
	for k, v in set or {} do
		vars[k] = v
	end
	return vars
end

function Install.add(gameDir: string, ids: { string }, opts: any?): any
	local o = opts or {}
	local cfg = Cli.gameConfig(gameDir)
	local cat = Cli.catalog()
	local order, missing = Cli.closure(cat, ids)
	local report = { added = {}, kept = {}, lines = {}, todos = {}, missing = missing, problems = {} }
	if #missing > 0 then
		return report
	end
	local base = Cli.vars(cfg)
	for _, id in order do
		local dest = `{gameDir}/src/features/{id}`
		if fs.isFile(dest .. "/feature.luau") and not o.force then
			table.insert(report.kept, id)
		else
			if fs.isDir(dest) then
				fs.removeDir(dest)
			end
			local m = cat[id]
			local vars = settingsVars(base, m, cfg, o.set)
			local files = Cli.copyTree(`{Cli.CATALOG}/{id}`, dest, vars, `src/features/{id}`, { tools = true })
			-- the feature's own tools land in the game's tools/ (`lune run tools/<...>` there)
			for _, t in m.tools or {} do
				local to = `{gameDir}/{t}`
				Cli.ensureDir(string.match(to, "^(.*)/[^/]+$"))
				fs.writeFile(to, Cli.substitute(fs.readFile(`{Cli.CATALOG}/{id}/{t}`), vars))
				table.insert(files, t)
			end
			table.insert(report.added, id)
			table.insert(report.lines, `  {id}  {#files} files -> src/features/{id}`)
			table.insert(report.lines, `        wired: {wiring(m)}`)
			for _, t in Cli.todos(gameDir, files) do
				table.insert(report.todos, t)
			end
		end
	end
	local gen = Gen.run(gameDir)
	report.problems = gen.problems
	if not o.noChecks and #report.added > 0 then
		local ok, out = Cli.exec("lune", { "run", "check-one", table.unpack(report.added) }, gameDir)
		report.checksOk = ok
		report.checks = Cli.summary(out, "check-one:") or out
	end
	return report
end

-- Installed features that need any of `ids` (and aren't being removed too).
local function dependents(gameDir: string, ids: { string }): { string }
	local out = {}
	for id, m in Gen.manifests(gameDir) do
		if not table.find(ids, id) then
			for _, n in m.needs or {} do
				if table.find(ids, n) then
					table.insert(out, `{id} needs {n}`)
				end
			end
		end
	end
	table.sort(out)
	return out
end

function Install.remove(gameDir: string, ids: { string }, opts: any?): any
	local o = opts or {}
	Cli.gameConfig(gameDir)
	local report = { removed = {}, absent = {}, blocked = dependents(gameDir, ids), problems = {} }
	if #report.blocked > 0 and not o.force then
		return report
	end
	local installed = Gen.manifests(gameDir)
	for _, id in ids do
		local dir = `{gameDir}/src/features/{id}`
		if fs.isDir(dir) then
			-- the tools it brought (then their folder, once empty)
			for _, t in (installed[id] and installed[id].tools) or {} do
				local path = `{gameDir}/{t}`
				if fs.isFile(path) then
					fs.removeFile(path)
				end
				local folder = string.match(path, "^(.*)/[^/]+$")
				if folder and fs.isDir(folder) and #fs.readDir(folder) == 0 and folder ~= `{gameDir}/tools` then
					fs.removeDir(folder)
				end
			end
			fs.removeDir(dir)
			table.insert(report.removed, id)
		else
			table.insert(report.absent, id)
		end
	end
	report.problems = Gen.run(gameDir).problems
	return report
end

return Install
