--[[
	Window id -> React component. The core's windows are listed here; each feature's come from its
	manifest `windows` (window id -> a module in its client folder), required on first open.
	`lune run add` never edits this file.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Features = require(Shared.Core.Features)
local Placeholder = require(script.Parent.PlaceholderWindow)

local Windows = {}

local core: { [string]: any } = {
	shop = require(script.Parent.ShopWindow),
	settings = require(script.Parent.SettingsWindow),
	dev = require(script.Parent.DevPanel),
	-- TODO(agent): the left nav's placeholder windows (Config/Hud): swap each for a real window
	foo = Placeholder.make("Foo", "inventory", "cyan"),
	bar = Placeholder.make("Bar", "star", "pink"),
	baz = Placeholder.make("Baz", "rocket", "green"),
}

local loaded: { [string]: any } = {}

function Windows.get(id: string): any?
	if core[id] then
		return core[id]
	end
	if loaded[id] then
		return loaded[id]
	end
	local w = Features.windows()[id]
	if not w then
		warn(`[UI] no window "{id}"`)
		return nil
	end
	local client = script.Parent.Parent.Parent:FindFirstChild("Features")
	local ok, mod = pcall(function()
		return require(client:WaitForChild(w.feature):WaitForChild(w.module))
	end)
	if not ok then
		warn(`[UI] window "{id}" failed to load: {mod}`)
		return nil
	end
	loaded[id] = mod
	return mod
end

-- The settings of the feature that owns a window (or {}).
function Windows.settingsOf(id: string): any
	local w = Features.windows()[id]
	return if w then (Features.get(w.feature).settings or {}) else {}
end

return Windows
