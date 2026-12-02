--!nocheck
--[[
	Takes features out of a game (deletes src/features/<id>, regenerates). Refuses while another
	installed feature needs one (--force overrides). Old saves keep the feature's save field
	(harmless: nothing reads it; it comes back if the feature is added again).
		lune run remove quests --into ../MyGame [--force]
]]

local process = require("@lune/process")
local Cli = require("./lib/Cli")
local Install = require("./lib/Install")

local a = Cli.args(process.args, { force = true })
local gameDir = Cli.abs(a.into or ".")
if #a._ == 0 then
	print("usage: lune run remove <id...> --into <game> [--force]")
	process.exit(1)
end
local r = Install.remove(gameDir, a._, { force = a.force })
if #r.blocked > 0 and not a.force then
	print(`remove: FAILED (still needed: {table.concat(r.blocked, "; ")}; --force to remove anyway)`)
	process.exit(1)
end
local failed = #r.problems > 0
print(`remove: {if failed then "FAILED" else "OK"} ({#r.removed} removed, {#r.absent} weren't installed)`)
for _, id in r.removed do
	print(`  {id}  deleted src/features/{id}; regenerated`)
end
for _, p in r.problems do
	print("  PROBLEM " .. p)
end
process.exit(if failed then 1 else 0)
