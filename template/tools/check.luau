--!nocheck
--[[
	The game's checks (like `pnpm test`), from the game folder:
		lune run check
	1. Compiles every script under src/ and tools/ (and refuses BOMs).
	2. The core's checks (tools/checks/*.luau).
	3. Every installed feature's checks (src/features/<id>/checks/*.luau).
	The first line printed is the summary: "check: N passed, M failed".
	Faster loop on one area: `lune run check-one core hello`.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local Checks = require("./lib/Checks")

local c = Checks.new()

local function compileAll(path: string)
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			compileAll(full)
		elseif string.match(entry, "%.luau?$") then
			local source = fs.readFile(full)
			c.check("no BOM in " .. full, string.sub(source, 1, 3) ~= "\239\187\191")
			local ok, err = pcall(luau.compile, source)
			c.check("compiles " .. full, ok, err)
		end
	end
end
compileAll("src")
compileAll("tools")

local shared = Checks.sharedTree()
for _, name in fs.readDir("tools/checks") do
	if string.match(name, "%.luau$") then
		Checks.runFile(c, "tools/checks/" .. name, Checks.ctx(c, shared, nil))
	end
end
if fs.isDir("src/features") then
	local ids = fs.readDir("src/features")
	table.sort(ids)
	for _, id in ids do
		for _, path in Checks.featureFiles(id) do
			Checks.runFile(c, path, Checks.ctx(c, shared, id))
		end
	end
end

print(`check: {c.passes} passed, {c.failures} failed`)
process.exit(if c.failures == 0 then 0 else 1)
