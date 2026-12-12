--[[
	Feature sets for `lune run new <Name> --preset <name>`. An id not in the catalog yet is
	skipped with a note (the catalog grows; presets list what each kind of game should get).
	`none` = just the core and the Foo plate.
]]

-- the universal live-ops every game keeps, whatever the genre, and the dev-only QA gallery
-- (every model beside its icon; its contact sheet runs before every owner playtest)
local base = { "daily", "spin", "freerewards", "friendboost", "playtime", "quests", "leaderboards", "starterpack", "devgallery" }

-- base + the simulator set (collect pets from crates, rebirth for a multiplier, an AFK area with
-- mini games)
local simulator = table.clone(base)
for _, id in { "pets", "crates", "inventory", "rebirth", "afkpit", "minigames" } do
	table.insert(simulator, id)
end

return {
	none = {},
	base = base,
	simulator = simulator,
	-- the example feature only (proves the plug-in points)
	demo = { "hello" },
}
