--[[
	Hello's window (manifest `windows.hello`; the core mounts it). Props (docs/CONTRACT.md
	"Windows"): { onClose, open, push, save, settings, arg }. A StudKit Window with the wave
	count, today's state and one Wave button.
	Localization (docs/localization.md): "Waves: 12" has a changing part, so it is KEYED (shared/Text,
	Loc.t); fixed text ("Hello", "Wave") stays a plain string. The toast's lines come from the server
	already in this player's language (the reward kind's text, shared/HelloRewards).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local Button = require(StudKit.Components.Button)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local HelloMath = require(Shared.Features.hello.HelloMath)

local e = React.createElement

return function(props: any)
	local h = (props.save and props.save.Hello) or { Waves = 0, Day = 0 }
	local ready = HelloMath.ready(h, os.time())
	local busy, setBusy = React.useState(false)
	return e(Window, {
		title = "Hello",
		icon = props.settings.icon or "star",
		headerVariant = "cyan",
		size = "S",
		onClose = props.onClose,
		line = if ready then { text = `Today's wave pays {HelloMath.REWARD}!`, style = "lime" } else nil,
	}, {
		Count = e(StrokedText, {
			Text = Loc.t("hello.waves", { tostring(h.Waves) }),
			TextSize = 48,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			AutomaticSize = Enum.AutomaticSize.XY,
		}),
		Wave = e(Button, {
			text = "Wave",
			variant = if ready then "success" else "info",
			size = "lg",
			disabled = busy,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			onActivated = function()
				setBusy(true)
				task.spawn(function()
					local res = Remotes.Function("HelloWave"):InvokeServer()
					setBusy(false)
					if type(res) ~= "table" or not res.Ok then
						props.push({ kind = "error", text = (res and res.Reason) or "Try again" })
					elseif res.Paid then
						props.push({ kind = "success", text = table.concat(res.Lines, ", "), icon = "coin" })
					end
				end)
			end,
		}),
	})
end
