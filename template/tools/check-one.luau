--!nocheck
--[[
	Runs only some checks, for a quick loop: `lune run check-one core hello`.
	A name is "core" (tools/checks/*), a core check file's name (tools/checks/<name>.luau), or an
	installed feature id (its src/features/<id>/checks/*). `lune run check` stays the gate.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local Checks = require("./lib/Checks")

local c = Checks.new()
local shared = Checks.sharedTree()

for _, name in process.args do
	if name == "core" then
		for _, file in fs.readDir("tools/checks") do
			if string.match(file, "%.luau$") then
				Checks.runFile(c, "tools/checks/" .. file, Checks.ctx(c, shared, nil))
			end
		end
	elseif fs.isFile(`tools/checks/{name}.luau`) then
		Checks.runFile(c, `tools/checks/{name}.luau`, Checks.ctx(c, shared, nil))
	elseif fs.isDir(`src/features/{name}`) then
		for _, path in Checks.featureFiles(name) do
			Checks.runFile(c, path, Checks.ctx(c, shared, name))
		end
	else
		c.check(`{name}: a core check or an installed feature`, false)
	end
end

print(`check-one: {c.passes} passed, {c.failures} failed`)
process.exit(if c.failures == 0 then 0 else 1)
