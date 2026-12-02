--[[
	The Dev panel (Studio, or Config/Game.admins live): one button per dev action, the core's
	(Config/Hud.dev) then each feature's (manifest `dev`). Each calls the "Dev" remote, which
	runs the same action as game.ServerStorage.DevHook (Server/Core/Dev).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local Button = require(StudKit.Components.Button)
local ScrollGrid = require(StudKit.Components.ScrollGrid)
local HudConfig = require(Shared.Config.Hud)
local Features = require(Shared.Core.Features)
local Remotes = require(Shared.Core.Remotes)

local e = React.createElement

return function(props: any)
	local buttons = table.clone(HudConfig.dev)
	for _, b in Features.collect("dev") do
		table.insert(buttons, b)
	end
	local items = {}
	for i, b in buttons do
		items[i] = e(Button, {
			key = `{i}`,
			text = b.label,
			variant = if b.feature then "info" else "neutral",
			size = "sm",
			fitText = true,
			Size = UDim2.fromScale(1, 1),
			onActivated = function()
				task.spawn(function()
					local res = Remotes.Function("Dev"):InvokeServer(b.action, b.value)
					if type(res) == "table" and res.Ok == false then
						props.push({ kind = "error", text = res.Reason or "Failed" })
					else
						props.push({ kind = "success", text = b.label })
					end
				end)
			end,
		})
	end
	return e(Window, { title = "Dev", icon = "settings", headerVariant = "grey", size = "M", onClose = props.onClose }, {
		Grid = e(ScrollGrid, { items = items, cell = Vector2.new(250, 64), gap = 10, Size = UDim2.fromScale(1, 1) }),
	})
end
