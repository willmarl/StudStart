--!nocheck
--[[
	Reads every Text table (shared/Core/Loc's sources) straight from the files, for the loc
	check, the CSV export and the generator: src/shared/Config/Text.luau (prefix "core") and
	src/features/<id>/shared/Text.luau (prefix <id>). `root` = the game folder (default ".").
	LocTables.all(root?) -> { { key, name, source, example, file } } sorted by key, plus load errors.
	LocTables.uses(root?) -> { { key, file, line } } for every Loc.t("...") / Loc.forPlayer(p, "...") in src.
	LocTables.csvPath(root?) -> "docs/loc/<Game>-source.csv" (the name from project.base.json).
	LocTables.csv(entries) -> the CSV text the cloud localization table takes.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local LocTables = {}

local function load(path: string)
	local ok, t = pcall(function()
		return luau.load(fs.readFile(path), { debugName = path })()
	end)
	return ok, t
end

function LocTables.files(root: string?): { { prefix: string, file: string } }
	local r = root or "."
	local out = {}
	if fs.isFile(r .. "/src/shared/Config/Text.luau") then
		table.insert(out, { prefix = "core", file = "src/shared/Config/Text.luau" })
	end
	if fs.isDir(r .. "/src/features") then
		local ids = fs.readDir(r .. "/src/features")
		table.sort(ids)
		for _, id in ids do
			local f = `src/features/{id}/shared/Text.luau`
			if fs.isFile(r .. "/" .. f) then
				table.insert(out, { prefix = id, file = f })
			end
		end
	end
	return out
end

function LocTables.all(root: string?)
	local r = root or "."
	local entries, errors = {}, {}
	for _, f in LocTables.files(r) do
		local ok, t = load(r .. "/" .. f.file)
		if not ok or type(t) ~= "table" then
			table.insert(errors, `{f.file}: {tostring(t)}`)
		else
			for name, e in t do
				local src, ex = e, nil
				if type(e) == "table" then
					src, ex = e.s, e.ex
				end
				table.insert(entries, { key = `{f.prefix}.{name}`, name = name, source = src, example = ex, file = f.file })
			end
		end
	end
	table.sort(entries, function(a, b)
		return a.key < b.key
	end)
	return entries, errors
end

local function walk(path: string, out: { string })
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			walk(full, out)
		elseif string.match(entry, "%.luau$") then
			table.insert(out, full)
		end
	end
end

function LocTables.uses(root: string?)
	local r = root or "."
	local files = {}
	if fs.isDir(r .. "/src") then
		walk(r .. "/src", files)
	end
	table.sort(files)
	local out = {}
	local cut = #r + 2
	for _, full in files do
		local file = string.sub(full, cut)
		if not string.find(file, "/checks/") then
			local n = 0
			local inBlock = false -- (a --[[ ]] comment: examples in headers aren't uses)
			for raw in string.gmatch(fs.readFile(full) .. "\n", "([^\n]*)\n") do
				n += 1
				local line = raw
				if inBlock then
					local close = string.find(line, "]]", 1, true)
					line = if close then string.sub(line, close + 2) else ""
					inBlock = close == nil
				end
				local open = string.find(line, "--[[", 1, true)
				if open then
					local close = string.find(line, "]]", open + 4, true)
					inBlock = close == nil
					line = string.sub(line, 1, open - 1) .. (if close then string.sub(line, close + 2) else "")
				end
				line = string.gsub(line, "%-%-.*$", "")
				for key in string.gmatch(line, "Loc%.t%(%s*\"([^\"]+)\"") do
					table.insert(out, { key = key, file = file, line = n })
				end
				for key in string.gmatch(line, "Loc%.forPlayer%([^,]+,%s*\"([^\"]+)\"") do
					table.insert(out, { key = key, file = file, line = n })
				end
			end
		end
	end
	return out
end

function LocTables.csvPath(root: string?): string
	local r = root or "."
	local name = "Game"
	local ok, base = pcall(function()
		return serde.decode("json", fs.readFile(r .. "/project.base.json"))
	end)
	if ok and type(base) == "table" and type(base.name) == "string" and string.match(base.name, "^[%w_%-]+$") then
		name = base.name
	end
	return `docs/loc/{name}-source.csv`
end

-- the CSV the cloud localization table takes (Creator Hub > Localization > Table management >
-- Upload CSV): Key, Context, Example, Source. Context = the key too: the table refuses two entries
-- with the same Source + Context, and two features may both say "Lv {1}".
local function cell(s: string?): string
	s = s or ""
	if string.find(s, "[,\"\n]") then
		return '"' .. string.gsub(s, '"', '""') .. '"'
	end
	return s
end

function LocTables.csv(entries): string
	local lines = { "Key,Context,Example,Source" }
	for _, e in entries do
		table.insert(lines, table.concat({ cell(e.key), cell(e.key), cell(e.example), cell(tostring(e.source)) }, ","))
	end
	return table.concat(lines, "\n") .. "\n"
end

return LocTables
