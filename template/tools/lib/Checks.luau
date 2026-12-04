--!nocheck
--[[
	The check harness shared by tools/check and tools/check-one: a counter, the fake Roblox tree
	the pure modules load in (Loader), and the runner for each check file.

	A check file returns function(ctx). ctx = {
	  check(name, ok, detail?)   one assertion
	  Loader, fs, Gen            Loader.require(ctx.shared.Core.Save) ...; Gen = tools/lib/Gen; UiRender = tools/lib/UiRender;
	                             LocTables = tools/lib/LocTables (the Text tables, the loc CSV)
	  shared                     the fake ReplicatedStorage.Shared (with Game and Features mounted
	                             like the project file maps them)
	  feature, dir               the feature id and its folder (feature checks only)
	}
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Loader = require("./Loader")

local Checks = {}

function Checks.new()
	local self = { passes = 0, failures = 0 }
	function self.check(name: string, ok: any, detail: any?)
		if ok then
			self.passes += 1
		else
			self.failures += 1
			print("FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
		end
	end
	return self
end

-- The fake ReplicatedStorage.Shared: src/shared + Game (src/game/shared) + Features.<id>
-- (src/features/<id>/shared), as default.project.json maps them.
function Checks.sharedTree(): any
	local shared = Loader.folder("src/shared")
	if fs.isDir("src/game/shared") then
		Loader.mount(shared, "Game", Loader.folder("src/game/shared"))
	end
	local features = Loader.empty("Features")
	Loader.mount(shared, "Features", features)
	if fs.isDir("src/features") then
		for _, id in fs.readDir("src/features") do
			local dir = `src/features/{id}/shared`
			if fs.isDir(dir) then
				Loader.mount(features, id, Loader.folder(dir))
			end
		end
	end
	return shared
end

-- Runs one check file with ctx; a file that fails to load or throws is one failure.
function Checks.runFile(c: any, path: string, ctx: any)
	local ok, fn = pcall(function()
		return luau.load(fs.readFile(path), { debugName = path })()
	end)
	if not ok or type(fn) ~= "function" then
		c.check(path .. " loads", false, fn)
		return
	end
	local ok2, err = pcall(fn, ctx)
	c.check(path .. " ran", ok2, err)
end

-- Every check file of an installed feature (its manifest `checks`, else checks/*.luau).
function Checks.featureFiles(id: string): { string }
	local dir = `src/features/{id}/checks`
	local out = {}
	if fs.isDir(dir) then
		for _, name in fs.readDir(dir) do
			if string.match(name, "%.luau$") then
				table.insert(out, `{dir}/{name}`)
			end
		end
	end
	table.sort(out)
	return out
end

function Checks.ctx(c: any, shared: any, feature: string?): any
	return {
		check = c.check,
		Loader = Loader,
		Gen = require("./Gen"),
		UiRender = require("./UiRender"),
		LocTables = require("./LocTables"),
		fs = fs,
		shared = shared,
		feature = feature,
		dir = if feature then `src/features/{feature}` else nil,
	}
end

return Checks
