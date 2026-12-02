--[[
	The Mini Games' one place to require StudKit (DigPower's UI/Kit, cut down to what these files
	use), so the ported game files keep their `Kit.Button` / `Kit.e` calls unchanged.

	  Kit.useAttributes({ "MinigameBestSpikeDash", ... })  LocalPlayer attributes; re-renders only
	                                                       when one of these changes
	  Kit.call(remote, ...) -> table                       a RemoteFunction call that never throws
	  Kit.icon(name)                                       a StudKit icon key (detailed icons only)
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local Packages = require(StudKit.Packages)
local Remotes = require(Shared.Core.Remotes)

local Kit = {}

Kit.React = Packages.React
Kit.e = Packages.React.createElement

Kit.Provider = require(StudKit.Core.Provider)
Kit.Sound = require(StudKit.Core.Sound)
Kit.MenuLayout = require(StudKit.Core.MenuLayout)
Kit.Surface = require(StudKit.Primitives.Surface)
Kit.StrokedText = require(StudKit.Primitives.StrokedText)
Kit.Icon = require(StudKit.Primitives.Icon)
Kit.Button = require(StudKit.Components.Button)
Kit.Window = require(StudKit.Components.Window)

local React = Kit.React

function Kit.useAttributes(names: { string }): { [string]: any }
	local player = Players.LocalPlayer
	local function read()
		local out = {}
		for _, name in names do
			out[name] = if player then player:GetAttribute(name) else nil
		end
		return out
	end
	local values, setValues = React.useState(read)
	React.useEffect(function()
		if not player then
			return nil
		end
		local conns = {}
		for _, name in names do
			table.insert(conns, player:GetAttributeChangedSignal(name):Connect(function()
				setValues(read())
			end))
		end
		setValues(read())
		return function()
			for _, c in conns do
				c:Disconnect()
			end
		end
	end, { table.concat(names, ",") })
	return values
end

function Kit.call(remote: string, ...): any
	local ok, result = pcall(function(...)
		return Remotes.Function(remote):InvokeServer(...)
	end, ...)
	if not ok or type(result) ~= "table" then
		return { Ok = false, Reason = "Connection problem, try again" }
	end
	return result
end

-- (StudKit icon keys go straight into Kit.Icon / Window; a name kept for the ported calls)
function Kit.icon(name: string): string
	return name
end

-- The window's size (a class or Vector2) and its body regions (StudKit MenuLayout).
function Kit.useRegions(size: any, opts: any?): (Vector2, any)
	local theme = Kit.Provider.useTheme()
	local sc = Kit.Provider.useScale()
	local v = Kit.MenuLayout.windowSize(theme.layout.window or theme.layout, size, sc.device, sc.design)
	return v, Kit.MenuLayout.windowRegions(v, theme.preset.window, opts)
end

return Kit
