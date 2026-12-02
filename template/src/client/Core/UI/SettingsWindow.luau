--[[
	Settings: StudKit's SettingsMenu block with the core rows (Music, Sfx). Saved on the server
	(the "Setting" remote -> the save's Settings), so they follow the player.
	-- TODO(agent): a game setting (a camera mode, a hint toggle) is one more row here.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local SettingsMenu = require(StudKit.Blocks.SettingsMenu)
local Remotes = require(Shared.Core.Remotes)

local e = React.createElement

return function(props: any)
	local s = (props.save and props.save.Settings) or { Music = true, Sfx = true }
	local function set(key: string)
		return function(value: boolean)
			Remotes.Event("Setting"):FireServer(key, value)
		end
	end
	return e(SettingsMenu.Block, {
		onClose = props.onClose,
		rows = {
			{ id = "music", icon = "music", title = "Music", sub = "The background music", on = s.Music, onChange = set("Music") },
			{ id = "sfx", icon = "sfx", title = "Sounds", sub = "Button and reward sounds", on = s.Sfx, onChange = set("Sfx") },
		},
	})
end
