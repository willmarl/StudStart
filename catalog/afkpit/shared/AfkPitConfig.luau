--[[
	The AFK Pit's numbers (ported from DigPower's Config/Practice: the Practice Pit, where you
	park and train while AFK). Here a spot is a pad: stand on it and it pays {{currency}} every
	second, rate x its Mult x your multiplier stack (Core/Boosts). AFK pays; active play should pay
	more (DigPower tuned the Pit to ~50-70% of digging's rate with its pacing bot).

	  Mult      the spot's multiplier on `rate`
	  Rebirths  rebirths needed (d.Counters.Rebirths, which the rebirth feature writes; 0 = open)
	  Pass      a game pass key (the manifest's `passes`): locked until bought (Studio: buy free)
	  Color     the pad's colour (a StudKit hue / rarity name)
	-- TODO(agent): the tiers and the rate from this game's income (pacing), the pit's look.
]]

local AfkPitConfig = {}

-- "x, y, z" -> Vector3 (the manifest's settings are strings)
local function vec(s: string, default: Vector3): Vector3
	local x, y, z = string.match(s, "^%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*$")
	if not x then
		return default
	end
	return Vector3.new(tonumber(x), tonumber(y), tonumber(z))
end

-- the pit's centre on the ground: the setting `origin` if set, else the generated world layout's
-- "pit" place (Shared/Core/World: clear of every other footprint)
local World = require(script.Parent.Parent.Parent.Core.World)
AfkPitConfig.origin = vec("{{origin}}", World.placeOr("afkpit", "pit", 48, -48).center)
-- {{currency}} a second on a x1 spot (setting `rate`)
AfkPitConfig.rate = tonumber("{{rate}}") or 1

AfkPitConfig.Tick = 1 -- seconds between payouts
AfkPitConfig.Floor = Vector3.new(48, 1, 40) -- the sand floor (studs)
AfkPitConfig.SpotSize = 9 -- a spot pad's side (studs)
AfkPitConfig.AnalyticsEvery = 60 -- seconds of pay summed into one economy event (no per-tick spam)

AfkPitConfig.Tiers = {
	{ Name = "Copper Spot", Mult = 1, Rebirths = 0, Color = "orange" },
	{ Name = "Silver Spot", Mult = 1.5, Rebirths = 1, Color = "silver" },
	{ Name = "Gold Spot", Mult = 2, Rebirths = 3, Color = "gold" },
	{ Name = "Ruby Spot", Mult = 3, Rebirths = 6, Color = "pink" },
	{ Name = "Emerald Spot", Mult = 9, Pass = "AfkEmerald", Color = "lime" },
	{ Name = "Prism Spot", Mult = 36, Pass = "AfkPrism", Color = "purple" },
}

return AfkPitConfig
