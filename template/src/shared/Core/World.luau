--[[
	Where things stand in the world. The generator's layout (tools/lib/Gen.layout) gives every
	world footprint a place (from features' manifests `world = {...}` and src/game/world.luau),
	written into Shared/Generated/Registry; this module reads it. Nothing overlaps, and a game
	can hand-place any footprint in studstart.json ("world") and regenerate.

	  World.place(owner, id) -> Place?   owner = a feature id, or "game" for src/game/world.luau
	    Place = { x, z, w, d, center: Vector3 (on the floor), cframe: CFrame }
	  World.at(place, lx, ly, lz) -> Vector3   a point in the place's local frame (axis-aligned:
	                                            local +Z = world +Z = toward the spawn)
	  World.floorY   the ground's top (the template's baseplate)
	  World.bounds   the baseplate's side

	Every footprint is axis-aligned and its front faces +Z (the spawn side), so a feature lays
	its parts out with plain offsets from the centre.
	Web analogy: a layout engine handing each component its box; components only draw inside.
]]

local Registry = require(script.Parent.Parent.Generated.Registry)

local World = {}

World.floorY = 0
World.bounds = (Registry.world and Registry.world.bounds) or 256

export type Place = { x: number, z: number, w: number, d: number, center: Vector3, cframe: CFrame }

function World.place(owner: string, id: string): Place?
	local byOwner = Registry.world and Registry.world[owner]
	local p = byOwner and byOwner[id]
	if type(p) ~= "table" then
		return nil
	end
	local center = Vector3.new(p.x, World.floorY, p.z)
	return { x = p.x, z = p.z, w = p.w, d = p.d, center = center, cframe = CFrame.new(center) }
end

-- The place, or a stand-in at (x, z) when the layout has none (a feature tested outside a
-- generated game).
function World.placeOr(owner: string, id: string, x: number, z: number, w: number?, d: number?): Place
	local p = World.place(owner, id)
	if p then
		return p
	end
	local center = Vector3.new(x, World.floorY, z)
	return { x = x, z = z, w = w or 0, d = d or 0, center = center, cframe = CFrame.new(center) }
end

function World.at(place: Place, lx: number, ly: number, lz: number): Vector3
	return place.center + Vector3.new(lx, ly, lz)
end

return World
