--!nocheck
--[[
	Regenerates the files built from the installed features' manifests (tools/lib/Gen): the
	Registry, default.project.json, docs/FEATURES.md, docs/loc/<Game>-source.csv. Run after
	editing any feature.luau, project.base.json or Text table:
		lune run generate
]]

local process = require("@lune/process")
local Gen = require("./lib/Gen")

local res = Gen.run(".")
local status = if #res.problems == 0 then "OK" else `{#res.problems} problems`
print(`generate: {status} ({#res.features} features, {#res.wrote} files changed)`)
for _, p in res.wrote do
	print("  wrote " .. p)
end
for _, p in res.problems do
	print("  PROBLEM " .. p)
end
process.exit(if #res.problems == 0 then 0 else 1)
