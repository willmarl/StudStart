--[[
	The Foo plate's numbers (src/game/server/GameServer). Placeholder gameplay.
	-- TODO(agent): this game's core-loop numbers go in a config like this one.
]]

-- (its place comes from src/game/world.luau via the generated layout: Shared/Core/World)
local World = require(script.Parent.Parent.Core.World)
local place = World.placeOr("game", "fooPlate", 0, -10)

return {
	reward = 1, -- currency per step onto the plate (x Core/Boosts)
	cooldown = 0.5, -- seconds between two paid steps (no jitter farming at the edge)
	pollSeconds = 0.1,
	platePosition = place.center + Vector3.new(0, 0.2, 0),
	plateSize = Vector3.new(12, 0.4, 12),
}
