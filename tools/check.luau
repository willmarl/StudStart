--!nocheck
--[[
	StudStart's own checks:
		lune run check
	1. Compiles every .luau in tools/, catalog/ and template/.
	2. Every catalog manifest loads, its files exist, and its needs are in the catalog.
	3. End to end: `new` makes a throwaway game (.tmp/CheckGame) with EVERY catalog feature, then
	   the game's own `check` and `doctor` must pass; `remove` + `add` of each feature leaves the
	   generated files exactly as they were (idempotent, no drift).
	First line: "check: N passed, M failed".
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Cli = require("./lib/Cli")
local Install = require("./lib/Install")
local Gen = require("../template/tools/lib/Gen")

local passes, failures = 0, 0
local log = {}
local function check(name: string, ok: any, detail: any?)
	if ok then
		passes += 1
	else
		failures += 1
		table.insert(log, "FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local function compileAll(path: string)
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			if entry ~= "Packages" and entry ~= ".tmp" then
				compileAll(full)
			end
		elseif string.match(entry, "%.luau$") then
			local src = fs.readFile(full)
			check("no BOM " .. full, string.sub(src, 1, 3) ~= "\239\187\191")
			local ok, err = pcall(luau.compile, src)
			check("compiles " .. full, ok, err)
		end
	end
end
compileAll("tools")
compileAll("catalog")
compileAll("template")

-- 2. the catalog
local cat = Cli.catalog()
local ids = {}
for id, m in cat do
	table.insert(ids, id)
	check(`{id}: has a CARD.md`, fs.isFile(`catalog/{id}/CARD.md`))
	check(`{id}: has a summary`, type(m.summary) == "string" and m.summary ~= "")
	for _, n in m.needs or {} do
		check(`{id}: needs {n} (in the catalog)`, cat[n] ~= nil)
	end
	if m.smoke then
		check(`{id}: smoke script {m.smoke}.luau`, fs.isFile(`catalog/{id}/{m.smoke}.luau`))
	end
	for _, t in m.tools or {} do
		check(`{id}: tool {t} (catalog/{id}/{t})`, type(t) == "string" and string.match(t, "^tools/.+%.luau$") ~= nil and fs.isFile(`catalog/{id}/{t}`))
	end
end
table.sort(ids)

-- 3. end to end
local dir = Cli.ROOT .. "/.tmp/CheckGame"
if fs.isDir(dir) then
	fs.removeDir(dir)
end
local ok, out = Cli.exec("lune", { "run", "new", "CheckGame", "--into", dir, "--no-install", "--no-build", "--with", table.concat(ids, ",") }, Cli.ROOT)
check("new CheckGame with every feature", ok, Cli.summary(out, "new:") or string.sub(out, 1, 400))
if not ok then
	for line in string.gmatch(out, "[^\r\n]+") do
		if string.find(line, "FAIL", 1, true) or string.find(line, "PROBLEM", 1, true) then
			table.insert(log, "      " .. line)
		end
	end
end
if fs.isDir(dir) then
	local okd, outd = Cli.exec("lune", { "run", "doctor" }, dir)
	check("doctor passes on CheckGame", okd, Cli.summary(outd, "doctor:") or string.sub(outd, 1, 400))
	-- a new game's mini games are the catalog's default look until it reskins them: the doctor says so
	check("doctor warns that CheckGame's mini games still wear the default skin (theme)",
		string.find(outd, "WARN  theme  src/features/minigames/shared/MinigameSkin.luau", 1, true) ~= nil
			and string.find(outd, "reskin the mini games to this game's theme: shared/MinigameSkin.luau", 1, true) ~= nil,
		string.sub(outd, 1, 300))
	if not okd then
		for line in string.gmatch(outd, "[^\r\n]+") do
			if string.find(line, "FAIL", 1, true) then
				table.insert(log, "      " .. line)
			end
		end
	end
	-- `new` copied EVERY template file (only the documented skips: Cli.ROOT_SKIP at the top,
	-- Cli.ANY_SKIP anywhere). Catches a folder the copy drops by name.
	local function listFiles(root: string, rel: string?, out: { string })
		for _, name in fs.readDir(root .. (if rel then "/" .. rel else "")) do
			local r = if rel then rel .. "/" .. name else name
			local full = root .. "/" .. r
			if fs.isDir(full) then
				if not Cli.ANY_SKIP[name] and not (rel == nil and Cli.ROOT_SKIP[name]) then
					listFiles(root, r, out)
				end
			else
				table.insert(out, r)
			end
		end
		return out
	end
	local missing = {}
	local templateFiles = listFiles(Cli.TEMPLATE, nil, {})
	for _, r in templateFiles do
		if not fs.isFile(dir .. "/" .. r) then
			table.insert(missing, r)
		end
	end
	check(`new copied every template file ({#templateFiles})`, #missing == 0, table.concat(missing, ", "))

	local before = Gen.render(dir)
	for _, id in ids do
		local r1 = Install.remove(dir, { id }, { force = true })
		check(`remove {id}`, #r1.removed == 1, table.concat(r1.problems, "; "))
		local r2 = Install.add(dir, { id }, { noChecks = true })
		check(`add {id} back`, table.find(r2.added, id) ~= nil, table.concat(r2.problems, "; "))
		local r3 = Install.add(dir, { id }, { noChecks = true })
		check(`add {id} again is a no-op`, #r3.added == 0 and table.find(r3.kept, id) ~= nil)
	end
	local after = Gen.render(dir)
	for path, text in before do
		check(`no drift after remove + add: {path}`, after[path] == text)
	end
end

print(`check: {passes} passed, {failures} failed`)
for _, l in log do
	print(l)
end
process.exit(if failures == 0 then 0 else 1)
