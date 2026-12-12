-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
-- Ported from BuildMarbleRun's devgallery (round 9: the owner asked for a dev area to see and QA
-- every piece), made generic: a game registers its items (models + icons) in shared/GalleryItems.
return {
	id = "devgallery",
	name = "Dev Gallery",
	summary = "Dev only: every item's 3D model beside its icon, far off the map (Dev panel: go / back / give one of every item), and a filmed tour cut into contact sheets for a reviewer (lune run tools/gallery/sheet)",
	needs = {},
	settings = { originX = "4000", cell = "24" },
	server = "server/GalleryService",
	client = "client/GalleryClient",
	remotes = { functions = {}, events = {} },
	hud = {},
	windows = {},
	dev = {
		{ label = "Gallery: go", action = "galleryGo" },
		{ label = "Gallery: back", action = "galleryBack" },
		{ label = "Gallery: give one of every item", action = "galleryGiveAll" },
		{ label = "Gallery: tour (contact sheet)", action = "galleryTour" },
	},
	products = {},
	analytics = { events = {}, sources = {} },
	counters = {},
	checks = { "checks/devgallery" },
	smoke = "smoke",
	tools = { "tools/gallery/sheet.luau" },
}
