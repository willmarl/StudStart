--[[
	The game's own world footprints (data only: `lune run generate` reads this file, and the
	game reads the result through Shared/Core/World). Features' footprints are placed AROUND
	these by the generator's layout (rows behind, columns beside), so nothing overlaps.

	A footprint: { id, x, z, w, d } on the floor (studs; w along X, d along Z). The spawn sits at
	+Z and everything's front faces it.
	bounds   the baseplate's side (src/game/server/GameServer builds it this big)
	margin   the least gap between two footprints (and from the baseplate's edge)
	walkway  the gap between rows and columns the layout leaves to walk through
	-- TODO(agent): this game's own fixed things (its core loop's area replaces the Foo plate).
]]

return {
	bounds = 256,
	margin = 4,
	walkway = 8,
	fixed = {
		{ id = "spawn", x = 0, z = 20, w = 12, d = 12 },
		{ id = "fooPlate", x = 0, z = -10, w = 16, d = 16 },
	},
}
