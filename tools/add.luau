--!nocheck
--[[
	Copies features from the catalog into a game and wires them in (no shared file is edited:
	the Registry and project file are regenerated). Needs come along. Idempotent: an installed
	feature is kept (--force recopies it, losing the game's edits to it).
		lune run add quests daily --into ../MyGame [--set key=value] [--force]
	Without --into: the game in the current folder (a game's own `lune run add` forwards here).
	First line: "add: OK ..." or "add: FAILED ...", then each feature, then "TODO for the agent".
]]

local process = require("@lune/process")
local Cli = require("./lib/Cli")
local Install = require("./lib/Install")

local a = Cli.args(process.args, { force = true })
local gameDir = Cli.abs(a.into or ".")
if #a._ == 0 then
	print("usage: lune run add <id...> --into <game> [--set key=value] [--force]   (lune run list: the catalog)")
	process.exit(1)
end
local r = Install.add(gameDir, a._, { force = a.force, set = a.set })
if #r.missing > 0 then
	print(`add: FAILED (not in the catalog: {table.concat(r.missing, ", ")}; lune run list)`)
	process.exit(1)
end
local failed = #r.problems > 0 or r.checksOk == false
local checks = if r.checks then `; {r.checks}` else ""
print(`add: {if failed then "FAILED" else "OK"} ({#r.added} added, {#r.kept} already there{checks})`)
for _, l in r.lines do
	print(l)
end
if #r.kept > 0 then
	print("  kept (already installed): " .. table.concat(r.kept, ", "))
end
for _, p in r.problems do
	print("  PROBLEM " .. p)
end
print(if #r.todos > 0 then "TODO for the agent:" else "TODO for the agent: none")
for _, t in r.todos do
	print("  " .. t)
end
process.exit(if failed then 1 else 0)
