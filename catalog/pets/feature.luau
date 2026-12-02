-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
return {
	id = "pets",
	name = "Pets",
	summary = "A pet collection: pets follow you and each equipped pet adds to the {{currency}} multiplier; equip best, delete, slots and storage",
	needs = {},
	settings = {},
	save = "shared/PetSave",
	server = "server/PetService",
	client = "client/PetsClient",
	remotes = { functions = { "EquipPet", "EquipBestPets", "UnequipPets", "DeletePets" }, events = {} },
	hud = {
		{ slot = "nav", id = "pets", label = "Pets", icon = "pets", variant = "purple", window = "pets", order = 15 },
	},
	windows = { pets = "client/PetsWindow" },
	dev = {
		{ label = "Pets: +3 random", action = "petsGive", value = 3 },
		{ label = "Pets: one of each", action = "petsAll" },
		{ label = "Pets: clear", action = "petsClear" },
	},
	rewardKinds = { "shared/PetRewards" },
	passes = {
		{ key = "PetSlots", name = "+2 Pet Slots", price = 99, icon = "pets", desc = "Two more pets out at once." },
		{ key = "PetStorage", name = "+50 Pet Storage", price = 49, icon = "inventory", desc = "Keep 50 more pets." },
	},
	analytics = { events = { "PetDelete" }, sources = {} },
	counters = { writes = { "PetsGot" } },
	checks = { "checks/pets" },
	smoke = "smoke",
}
