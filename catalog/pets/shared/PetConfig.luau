--[[
	The pets: every kind a player can own, how they look (Shared/Features/pets/PetBuilder builds
	them from parts, so there's no art to upload) and what each adds to the currency multiplier.
	Rarities follow StudKit's ladder (the cards colour by it). Ids are saved: never rename one in a
	live game (add a new pet instead). Crates (catalog `crates`) list which pets each tier rolls.

	-- TODO(agent): this game's pets: names, looks (shape, colours, ears) and boosts. The
	-- placeholders below are three sets of four (one set per crate tier) on a rising ladder.

	look:
	  shape   "pup" (a four-legged critter) | "bird" (a round bird with a beak and wings)
	  color, accent   hex colours (body, ears / beak / tail tip)
	  ears    "tall" | "round" | "floppy" | "none"   (pup only)
	  size    scale (1 = a knee-high pet)
	boost = +share of currency while equipped (0.10 = +10%); equipped pets add up.
]]

local PetConfig = {}

PetConfig.slots = 3 -- pets out at once (+ the PetSlots pass)
PetConfig.slotsPass = 2
PetConfig.storage = 50 -- pets kept (+ the PetStorage pass); a crate refuses when they don't fit
PetConfig.storagePass = 50

-- StudKit's rarity ladder, the part a pet can have (rank = position).
PetConfig.LADDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

PetConfig.pets = {
	-- the first set (the bronze crate)
	{ id = "foo_pup", name = "Foo Pup", rarity = "Common", boost = 0.05, look = { shape = "pup", color = "#C9A27A", accent = "#7A4E2D", ears = "floppy" } },
	{ id = "foo_kitty", name = "Foo Kitty", rarity = "Uncommon", boost = 0.10, look = { shape = "pup", color = "#F2A65A", accent = "#FFF1DC", ears = "tall" } },
	{ id = "foo_bunny", name = "Foo Bunny", rarity = "Rare", boost = 0.20, look = { shape = "pup", color = "#F4F1EC", accent = "#FF9BB8", ears = "tall", size = 0.9 } },
	{ id = "foo_chick", name = "Foo Chick", rarity = "Epic", boost = 0.35, look = { shape = "bird", color = "#FFD84A", accent = "#FF8A1A", size = 0.9 } },
	-- the second set (the silver crate)
	{ id = "bar_piglet", name = "Bar Piglet", rarity = "Uncommon", boost = 0.12, look = { shape = "pup", color = "#FFB3C1", accent = "#E0708A", ears = "round" } },
	{ id = "bar_lamb", name = "Bar Lamb", rarity = "Rare", boost = 0.22, look = { shape = "pup", color = "#FFFFFF", accent = "#3A3A44", ears = "round" } },
	{ id = "bar_owl", name = "Bar Owl", rarity = "Epic", boost = 0.40, look = { shape = "bird", color = "#9B6B43", accent = "#FFC83D" } },
	{ id = "bar_fox", name = "Bar Fox", rarity = "Legendary", boost = 0.65, look = { shape = "pup", color = "#FF7A2F", accent = "#FFFFFF", ears = "tall", size = 1.1 } },
	-- the third set (the gold crate)
	{ id = "baz_calf", name = "Baz Calf", rarity = "Rare", boost = 0.25, look = { shape = "pup", color = "#FFFFFF", accent = "#2D2D33", ears = "round", size = 1.1 } },
	{ id = "baz_parrot", name = "Baz Parrot", rarity = "Epic", boost = 0.45, look = { shape = "bird", color = "#3DCF6A", accent = "#FF3D4F", size = 1.1 } },
	{ id = "baz_wolf", name = "Baz Wolf", rarity = "Legendary", boost = 0.75, look = { shape = "pup", color = "#8E9AAF", accent = "#E9EEF6", ears = "tall", size = 1.2 } },
	{ id = "baz_dragon", name = "Baz Dragon", rarity = "Mythic", boost = 1.20, look = { shape = "pup", color = "#B45DFF", accent = "#FFD23F", ears = "tall", size = 1.3 } },
}

PetConfig.byId = {}
for i, p in PetConfig.pets do
	p.order = i
	PetConfig.byId[p.id] = p
end

return PetConfig
