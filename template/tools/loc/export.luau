--!nocheck
--[[
	Writes docs/loc/<Game>-source.csv from every Text table (shared/Core/Loc):
		lune run tools/loc/export
	(`lune run generate`, add and remove write it too.) Upload it in Creator Hub > the game >
	Localization > Table management > Upload CSV (it adds and updates keyed entries; automatic
	translation fills the other languages). Re-upload after any Text change. docs/localization.md
	has the whole flow; the vault's /roblox-localize skill drives the Creator Hub side.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local LocTables = require("../lib/LocTables")

local entries, errors = LocTables.all()
if #errors > 0 then
	print("loc export: FAILED\n" .. table.concat(errors, "\n"))
	process.exit(1)
end
local path = LocTables.csvPath()
fs.writeDir("docs/loc")
fs.writeFile(path, LocTables.csv(entries))
print(`loc export: {#entries} keyed entries -> {path}`)
