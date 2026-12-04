--!nocheck
--[[
	Shared plumbing for StudStart's commands (new, add, remove, list): arguments, copying a folder
	with {{setting}} substitution, the catalog, the game's studstart.json, running a command in a
	game folder. Everything here is deterministic file work; no judgment calls.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Gen = require("../../template/tools/lib/Gen")

local Cli = {}

Cli.ROOT = string.gsub(process.cwd, "\\", "/")
Cli.ROOT = string.gsub(Cli.ROOT, "/$", "")
Cli.CATALOG = Cli.ROOT .. "/catalog"
Cli.TEMPLATE = Cli.ROOT .. "/template"

local TEXT = { luau = true, lua = true, md = true, json = true, toml = true, txt = true }
-- Folders never copied. ROOT_SKIP only at the top of the tree being copied (Wally's Packages/,
-- build output, scratch): a NESTED folder with one of those names is real code and is copied
-- (a server/Packages folder holding ProfileStore was once skipped, so new games had no saves).
-- ANY_SKIP anywhere (reference screenshots, git). tools/check proves every template file lands.
local ROOT_SKIP = { Packages = true, build = true, [".tmp"] = true }
local ANY_SKIP = { shots = true, [".git"] = true }
Cli.ROOT_SKIP, Cli.ANY_SKIP = ROOT_SKIP, ANY_SKIP

-- --flag value / --flag / positional. Flags in `booleans` take no value.
function Cli.args(argv: { string }, booleans: { [string]: boolean }?): any
	local out = { _ = {} }
	local i = 1
	while i <= #argv do
		local a = argv[i]
		local name = string.match(a, "^%-%-(.+)$")
		if name then
			if booleans and booleans[name] then
				out[name] = true
			else
				local v = argv[i + 1]
				if name == "set" then
					out.set = out.set or {}
					local k, val = string.match(v or "", "^([%w_]+)=(.*)$")
					assert(k, "--set key=value")
					out.set[k] = val
				else
					out[name] = v
				end
				i += 1
			end
		else
			table.insert(out._, a)
		end
		i += 1
	end
	return out
end

function Cli.abs(path: string): string
	local p = string.gsub(path, "\\", "/")
	if string.match(p, "^%a:/") or string.sub(p, 1, 1) == "/" then
		return (string.gsub(p, "/$", ""))
	end
	local base = Cli.ROOT
	for part in string.gmatch(p, "[^/]+") do
		if part == ".." then
			base = string.match(base, "^(.*)/[^/]+$") or base
		elseif part ~= "." then
			base = base .. "/" .. part
		end
	end
	return base
end

function Cli.ensureDir(path: string)
	local acc = ""
	for part in string.gmatch(path, "[^/]+") do
		acc = if acc == "" then part else acc .. "/" .. part
		if string.match(acc, "^%a:$") then
			acc = acc .. "" -- (a drive letter)
		elseif not fs.isDir(acc) then
			fs.writeDir(acc)
		end
	end
end

-- Replaces {{key}} with vars[key] (unknown keys stay, so a missed setting is visible).
function Cli.substitute(text: string, vars: { [string]: string }): string
	return (string.gsub(text, "{{([%w_]+)}}", function(k)
		local v = vars[k]
		return if v ~= nil then tostring(v) else nil
	end))
end

-- Copies a folder tree; text files get {{}} substitution. Returns the files written (relative).
-- `skipTop` = folder names left out at the top of this copy (a feature's `tools/`: Install puts
-- those in the game's tools/ instead).
function Cli.copyTree(from: string, to: string, vars: { [string]: string }, rel: string?, skipTop: { [string]: boolean }?): { string }
	local written = {}
	Cli.ensureDir(to)
	local names = fs.readDir(from)
	table.sort(names)
	for _, name in names do
		local src, dst = from .. "/" .. name, to .. "/" .. name
		local r = if rel then rel .. "/" .. name else name
		if fs.isDir(src) then
			if not ANY_SKIP[name] and not (rel == nil and ROOT_SKIP[name]) and not (skipTop and skipTop[name]) then
				for _, f in Cli.copyTree(src, dst, vars, r) do
					table.insert(written, f)
				end
			end
		else
			local ext = string.match(name, "%.(%w+)$")
			if ext and TEXT[ext] then
				fs.writeFile(dst, Cli.substitute(fs.readFile(src), vars))
			else
				fs.writeFile(dst, fs.readFile(src))
			end
			table.insert(written, r)
		end
	end
	return written
end

-- Every catalog manifest: { [id] = manifest }.
function Cli.catalog(): { [string]: any }
	local out = {}
	for _, id in fs.readDir(Cli.CATALOG) do
		local path = `{Cli.CATALOG}/{id}/feature.luau`
		if fs.isFile(path) then
			out[id] = Gen.loadManifest(path)
		end
	end
	return out
end

-- The ids to install for `wanted`, needs first (only ones not installed yet unless force).
function Cli.closure(cat: { [string]: any }, wanted: { string }): ({ string }, { string })
	local out, seen, missing = {}, {}, {}
	local function visit(id: string)
		if seen[id] then
			return
		end
		seen[id] = true
		local m = cat[id]
		if not m then
			table.insert(missing, id)
			return
		end
		local needs = table.clone(m.needs or {})
		table.sort(needs)
		for _, n in needs do
			visit(n)
		end
		table.insert(out, id)
	end
	for _, id in wanted do
		visit(id)
	end
	return out, missing
end

-- The game's studstart.json (name, currency, studstart path, settings overrides).
function Cli.gameConfig(gameDir: string): any
	local path = gameDir .. "/studstart.json"
	assert(fs.isFile(path), `{gameDir} has no studstart.json: not a StudStart game (or pass --into <game>)`)
	return serde.decode("json", fs.readFile(path))
end

function Cli.vars(cfg: any): { [string]: string }
	return {
		gameName = cfg.name,
		gameSlug = string.lower((string.gsub(cfg.name, "[^%w]", ""))),
		currency = cfg.currency,
	}
end

-- Runs a command in a folder; returns (ok, combined output).
function Cli.exec(program: string, argv: { string }, cwd: string): (boolean, string)
	local ok, res = pcall(process.exec, program, argv, { cwd = cwd, shell = true })
	if not ok then
		return false, tostring(res)
	end
	return res.ok, (res.stdout or "") .. (res.stderr or "")
end

-- The first line of a command's output that starts with `prefix` (the tools' summary lines).
function Cli.summary(output: string, prefix: string): string?
	for line in string.gmatch(output, "[^\r\n]+") do
		if string.sub(line, 1, #prefix) == prefix then
			return line
		end
	end
	return nil
end

-- `TODO(agent)` markers in the given files: { "path:line  text" }.
function Cli.todos(gameDir: string, files: { string }): { string }
	local out = {}
	for _, f in files do
		local full = gameDir .. "/" .. f
		local scanned = string.sub(f, 1, 4) == "src/" or string.sub(f, 1, 5) == "docs/"
		if scanned and (string.match(f, "%.luau$") or string.match(f, "%.md$")) then
			local n = 0
			for line in string.gmatch(fs.readFile(full) .. "\n", "([^\n]*)\n") do
				n += 1
				local i = string.find(line, "TODO(agent)", 1, true)
				if i then
					table.insert(out, `{f}:{n}  {string.sub(line, i + 12)}`)
				end
			end
		end
	end
	return out
end

return Cli
