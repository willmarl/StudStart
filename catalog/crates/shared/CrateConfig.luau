--[[
	The crate tiers: what each costs (the soft currency only: never Robux, so no paid random
	item), which pets it rolls and how likely (real odds, shown on the crate's cards; each pool
	adds up to 100), its pity (every N-th open without its top rarity gives the top rarity), and
	where its station stands. One station per tier: a vehicle presenting the crate
	(Shared CrateStationBuilder: 1 forklift + wooden-look crate, 2 wheel loader + steel crate,
	3 dump truck + golden crate) and a pad in front of it; standing on the pad opens that tier.

	-- TODO(agent): this game's crate names, prices and pools (PetConfig ids).

	Where: the generated world layout gives the crates one footprint, "stations" (the manifest's
	world: rows behind the spawn, clear of everything else; Shared/Core/World). The tiers'
	places below are LOCAL offsets from that footprint's centre (+Z = its front, the spawn side);
	the module turns them into world positions at the end, so the builder and the client read
	world x / z as before.
	station = { x, z, yaw }   the vehicle's origin on the floor and its turn (degrees; 180 = its
	                          front faces +Z, the spawn side)
	pad = { x, z }            the pad's centre (a PAD x PAD square on the floor)
]]

local CrateConfig = {}

CrateConfig.many = 10 -- the window's Open x10 (all ten or none, one call)
CrateConfig.gap = 0.3 -- seconds between two opens per player (Auto opens one at a time)
CrateConfig.floorY = 0 -- the floor's top (the template's ground)
CrateConfig.pad = 10 -- pad size (studs)
CrateConfig.near = 110 -- the opening plays only while the camera is this close to the station

CrateConfig.tiers = {
	{
		id = "bronze",
		name = "Bronze Crate",
		cost = 100,
		pity = 20,
		style = "orange", -- the pad title's StudKit text style
		hue = "orange", -- the pad's and the window header's colour (a StudKit hue)
		pool = {
			{ pet = "foo_pup", odds = 50 },
			{ pet = "foo_kitty", odds = 30 },
			{ pet = "foo_bunny", odds = 15 },
			{ pet = "foo_chick", odds = 5 },
		},
		station = { x = -36, z = -10, yaw = 180 },
		pad = { x = -36, z = 10 },
	},
	{
		id = "silver",
		name = "Silver Crate",
		cost = 1000,
		pity = 25,
		style = "silver",
		hue = "cyan",
		pool = {
			{ pet = "bar_piglet", odds = 45 },
			{ pet = "bar_lamb", odds = 33 },
			{ pet = "bar_owl", odds = 17 },
			{ pet = "bar_fox", odds = 5 },
		},
		station = { x = 0, z = -10, yaw = 180 },
		pad = { x = 0, z = 10 },
	},
	{
		id = "gold",
		name = "Gold Crate",
		cost = 10000,
		pity = 30,
		style = "gold",
		hue = "gold",
		pool = {
			{ pet = "baz_calf", odds = 50 },
			{ pet = "baz_parrot", odds = 32 },
			{ pet = "baz_wolf", odds = 15 },
			{ pet = "baz_dragon", odds = 3 },
		},
		station = { x = 36, z = -8, yaw = 90 },
		pad = { x = 38, z = 10 },
	},
}

-- local offsets -> world (the footprint's centre; a stand-in at (0, -40) outside a generated game)
local World = require(script.Parent.Parent.Parent.Core.World)
CrateConfig.place = World.placeOr("crates", "stations", 0, -40, 108, 48)
local cx, cz = CrateConfig.place.x, CrateConfig.place.z

CrateConfig.byId = {}
for i, t in CrateConfig.tiers do
	t.index = i
	t.station = { x = cx + t.station.x, z = cz + t.station.z, yaw = t.station.yaw }
	t.pad = { x = cx + t.pad.x, z = cz + t.pad.z }
	CrateConfig.byId[t.id] = t
end

return CrateConfig
