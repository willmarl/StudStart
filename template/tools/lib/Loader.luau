--[[
	Loads the game's shared ModuleScripts outside Roblox, using Lune.

	Game code requires modules the Roblox way (script.Parent:WaitForChild("X")).
	This builds a tiny fake instance tree over a src/ folder so that works
	here too, and gives modules Roblox datatypes (Vector3, CFrame, ...).
	Only pure modules (no services) can run this way.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Loader = {}

local moduleCache = {}

-- Extra globals for the modules (e.g. a fake `game` for tools/world-smoke).
Loader.globals = {}

local NodeMethods = {}
function NodeMethods.WaitForChild(self, name)
	local child = rawget(self, "__children")[name]
	assert(child, `Loader: {rawget(self, "__path")} has no child "{name}"`)
	return child
end
function NodeMethods.FindFirstChild(self, name)
	return rawget(self, "__children")[name]
end

local nodeMeta = {
	__index = function(self, key)
		return NodeMethods[key] or rawget(self, "__children")[key]
	end,
	__tostring = function(self)
		return "FakeInstance(" .. rawget(self, "__path") .. ")"
	end,
}

local function newNode(path, name, parent, file)
	return setmetatable({ __path = path, __file = file, __children = {}, Name = name, Parent = parent }, nodeMeta)
end

-- Scan a folder into nodes (done up front: Lune can't do file IO inside metatables).
local function scan(node, path)
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			local child = newNode(full, entry, node, nil)
			node.__children[entry] = child
			scan(child, full)
		else
			local name = entry:match("^(.-)%.luau?$")
			if name then
				-- Rojo naming: Foo.server.lua -> Foo, init.lua -> the folder itself
				name = name:gsub("%.server$", ""):gsub("%.client$", "")
				if name == "init" then
					node.__file = full
				else
					node.__children[name] = newNode(full, name, node, full)
				end
			end
		end
	end
end

local function fakeRequire(node)
	if type(node) == "string" then
		return require(node)
	end
	local file = type(node) == "table" and rawget(node, "__file")
	assert(file, "Loader: can only require module nodes, got " .. tostring(node))
	if moduleCache[file] ~= nil then
		return moduleCache[file]
	end
	local env = {
		script = node,
		require = fakeRequire,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		UDim2 = roblox.UDim2,
		UDim = roblox.UDim,
		Enum = roblox.Enum,
		Instance = roblox.Instance,
		PhysicalProperties = roblox.PhysicalProperties,
		ColorSequence = roblox.ColorSequence,
		NumberSequence = roblox.NumberSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		NumberRange = roblox.NumberRange,
		Vector2 = roblox.Vector2,
		Font = roblox.Font, -- (StudKit's world text: FontFace)
	}
	for key, value in pairs(Loader.globals) do
		env[key] = value
	end
	local chunk = luau.load(fs.readFile(file), { debugName = file, environment = env, injectGlobals = true })
	local result = chunk()
	moduleCache[file] = result
	return result
end

-- Fake folder for a repo path, e.g. Loader.folder("src/shared").
function Loader.folder(path)
	local root = newNode(path, path:match("[^/]+$"), newNode(path .. "/..", "Parent", nil, nil), nil)
	scan(root, path)
	return root
end

Loader.require = fakeRequire

-- An empty fake folder (e.g. Shared.Features before any feature is installed).
function Loader.empty(name)
	return newNode(name, name, nil, nil)
end

-- Puts `child` under `parent` as `name` (the project file maps folders from several places
-- into one tree: src/shared + src/game/shared + src/features/<id>/shared).
function Loader.mount(parent, name, child)
	rawset(child, "Name", name)
	rawset(child, "Parent", parent)
	rawget(parent, "__children")[name] = child
	return child
end

-- Stand in for a module (requiring `node` gives `value`).
function Loader.preload(node, value)
	moduleCache[rawget(node, "__file")] = value
end

-- Forget a loaded module, so the next require runs it again (a check that loads a server
-- service with its own fakes after another check already loaded it with theirs).
function Loader.unload(node)
	moduleCache[rawget(node, "__file")] = nil
end

return Loader
