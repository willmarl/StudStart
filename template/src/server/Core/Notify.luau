--[[
	Telling a player something: a toast, or the "+N" pop by the currency counter.
	  Notify.toast(player, text, kind?, icon?)   kind "info" | "success" | "error" | "levelUp"
	  Notify.gain(player, amount, kind?)          kind = what was gained (default the currency)
	Icons are StudKit icon keys (detailed icons only, never emoji).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Core.Remotes)

local Notify = {}

function Notify.toast(player: Player, text: string, kind: string?, icon: string?)
	Remotes.Event("Toast"):FireClient(player, text, kind or "info", icon)
end

function Notify.gain(player: Player, amount: number, kind: string?)
	Remotes.Event("Gain"):FireClient(player, amount, kind)
end

return Notify
