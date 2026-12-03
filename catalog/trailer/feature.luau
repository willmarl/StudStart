-- The manifest (docs/CONTRACT.md "The manifest"). Data only: tools read it without running game code.
-- The trailer director (the vault's Launch/Trailer.md): a Dev button per shot of
-- shared/TrailerShots. A shot sets up the save under a pure red slate (the same baseline on every
-- take, silently: no toast or pop-up), rolls a scripted camera (and the player's input), then a
-- 1 s red end slate; the assembler (tools/trailer/assemble.luau, brought into the game's tools/)
-- cuts the recordings at the slates. Studio only, with Studio API access OFF.
return {
	id = "trailer",
	name = "Trailer director",
	summary = "Dev-only trailer director: a Dev button per shot (shared/TrailerShots), red slates, scripted camera and input, UI modes, and the assembler (lune run tools/trailer/assemble)",
	needs = {},
	-- seed: every random roll a shot makes (the game's seed levers take it); worldSeed: the world
	-- the takes are framed in (Workspace TrailerWorldSeed, Studio only: Shared.Core.Trailer.pinnedSeed)
	settings = { seed = "20261202", worldSeed = "12345" },
	server = "server/TrailerService",
	client = "client/TrailerClient",
	-- Trailer: server -> client { kind = "slate" | "open" | "roll" | "stop" | "slateTest", ... };
	-- client -> server { kind = "rolled" | "done" | "stop", id } (only from the player filming that shot)
	remotes = { functions = {}, events = { "Trailer" } },
	hud = {},
	windows = {},
	-- one button per shot, the same order and ids as shared/TrailerShots (checks/trailer pins it),
	-- then the director's own. TODO(agent): one line per real shot once the list is final.
	dev = {
		{ label = "Trailer S01: Start", action = "trailerPlay", value = "S01" },
		{ label = "Trailer S02: Payoff", action = "trailerPlay", value = "S02" },
		{ label = "Trailer S03: Settings", action = "trailerPlay", value = "S03" },
		{ label = "Trailer: all shots (one reel)", action = "trailerReel", value = "all" },
		{ label = "Trailer: stop the shot", action = "trailerStop" },
		{ label = "Trailer: music back (trailer mode off)", action = "trailerMode", value = false },
		{ label = "Trailer: slate test (red 2 s)", action = "trailerSlate" },
	},
	-- copied into the game's tools/ by `add` (run there: lune run tools/trailer/assemble -- --help)
	tools = { "tools/trailer/assemble.luau" },
	analytics = { events = {}, sources = {} },
	counters = {},
	checks = { "checks/trailer" },
	smoke = "smoke",
}
