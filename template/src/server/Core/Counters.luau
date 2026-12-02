--[[
	Lifetime counters in the save (d.Counters): how many plates stepped on, coins earned, eggs
	hatched... Gameplay adds to them; quests, boards and achievements read them, so a quest
	about anything new is just a new counter key. Saved, never reset.

	  Counters.add(player, key, n?)   n defaults to 1; returns the new total
	  Counters.get(player, key) -> number
	  Counters.changed: Signal(player, key, total)   (boards, quests: react without polling)
]]

local Data = require(script.Parent.Data)

local Counters = {}

local changed = Instance.new("BindableEvent")
Counters.changed = changed.Event

function Counters.add(player: Player, key: string, n: number?): number
	local total = Data.Update(player, function(d)
		d.Counters[key] = (d.Counters[key] or 0) + (n or 1)
		return d.Counters[key]
	end)
	if total then
		changed:Fire(player, key, total)
	end
	return total or 0
end

function Counters.get(player: Player, key: string): number
	local d = Data.Get(player)
	return if d then d.Counters[key] or 0 else 0
end

return Counters
