--!strict
--[[
	{{gameName}}'s trailer: the ONE shot list (the vault's Launch/Trailer.md "Config/Trailer").
	The director (server/TrailerService + client/TrailerClient) films from it, the assembler
	(tools/trailer/assemble.luau) cuts and captions from it, the checks (checks/trailer.luau)
	validate it. Pure data: no Roblox services and no requires, so Lune reads it.

	A shot:
	  id        "S01".. in order (the Dev button, the recording's file name, the cut order)
	  name      a short label for the Dev button (1-20 chars)
	  section   hook | loop | threat | climax | meta (the 40 s structure below)
	  place     (multi-place games only) a key of TrailerShots.places: the place that films it
	            (the Workspace attribute PlaceRole; a shot with no place films anywhere)
	  dur       the cut's length in seconds, 1.2-3 (the director records dur + TAIL)
	  caption   short, white, uppercase (top band); every number in it needs a `claims` entry
	  claims    { { kind, value } }: what the caption says, checked against the real configs
	            (checks/trailer computes the facts)
	  ui        full (the real HUD and the shot's windows) | popups (no HUD chrome) | clean (no UI)
	  subject   player (the local character, or TrailerSubjects.player()) | fight (the player's
	            frame, looking at the action ahead) | target (the model tagged with the Workspace
	            attribute TrailerTarget = `target`) | world (an `anchor`)
	  target    (subject target) the TrailerTarget value a Dev lever of the game sets on what it
	            spawned (a boss, a foe, a machine)
	  anchor    (subject world) a TrailerAnchor name (a part or model tagged with the Workspace
	            attribute TrailerAnchor = name) or { x, y, z, yawDegrees? }
	  focus     0..1 the 9:16 crop's centre (0.5 = the middle)
	  short     true = also in the 15 s cut
	  settle    s the setup settles under the red slate before the camera rolls (default SETTLE)
	  steadyMax s the client's steady-frame wait may add after settle (default 4): a shot timed to
	            an event (a boss's attack, a spawn) sets 0.5 so its roll lands on time
	  setup     steps the server runs under the slate, in order (after PRELUDE):
	              { "dev", action, value? }  a Dev action (the same levers as the Dev panel: real
	                                         server code, real gameplay)
	              { "currency", n }          the balance IS n (written, no "+N" pop, not "earned")
	              { "save", "Path.To", v }   a save field written as v (no events)
	              { "place", where }         the player stands there, still: "spawn", a
	                                         TrailerAnchor name, or { x, y, z, yawDegrees? }
	              { "open", windowId }       the client opens that window (ui full only)
	              { "wait", s }              a pause (0-3 s)
	              { "<custom>", ... }        a game step (customSteps below + server/TrailerSteps)
	            A setup is silent and the same on every take: no level-up, toast, banner or pop-up
	            shows, and nothing a shot before it did carries over (PRELUDE resets it).
	  beats     { { t = s, "dev", action, value? } } timed Dev actions after the camera rolls
	  pilot     { { t, gas 0..1, steer -1..1, jump? } } the player's input from t; a key with
	            t < 0 is the lead-in under the slate (moving on the first frame).
	            client/TrailerPilot drives the character (a vehicle game drives its own input)
	  cam       { kind = "chase" }  the game's own camera (subject player)
	            { kind = "dolly", from, to, look?, fov? }  offsets in the subject's frame
	            { kind = "orbit", r, h, a0, a1, look?, fov? }  degrees, 0 = behind, 90 = right
	            offsets are { right, up, back } in studs (back > 0 = behind the subject)
]]

local TrailerShots = {}

TrailerShots.FULL_SECONDS = 40
TrailerShots.SHORT_SECONDS = 15
-- the music's drop lands on the cut from S01 (the start) to S02 (the payoff): S01 lasts this long
TrailerShots.DROP_AT = 1.5
-- the title card after the hook (the Full cut only; the 15 s cut drops it)
TrailerShots.TITLE_SECONDS = 1.5
-- s recorded past each shot's cut length (the assembler's margin)
TrailerShots.TAIL = 0.4
-- s of red after a shot (the end slate)
TrailerShots.END_SLATE = 1
-- s the setup settles under the slate by default (things land, streaming catches up)
TrailerShots.SETTLE = 2
-- the pure slate colour, RGB 0..255 (the assembler finds the cuts by it)
TrailerShots.SLATE = { 255, 0, 0 }

-- TODO(agent): false once `list` is the real 12-20 shots and each section fills its slot below
-- (a draft list skips those two checks; everything else is checked already)
TrailerShots.draft = true

TrailerShots.sections = {
	{ id = "hook", name = "The hook", from = 0, to = 5 },
	{ id = "loop", name = "The loop", from = 5, to = 13 },
	{ id = "threat", name = "The threat", from = 13, to = 20 },
	{ id = "climax", name = "The climax", from = 20, to = 27 },
	{ id = "meta", name = "The meta", from = 27, to = 35 },
	{ id = "end", name = "The end card", from = 35, to = 40 },
}

-- The seed of every random roll a shot makes: the game's seed levers take it in PRELUDE, so the
-- rolls are the same take after take (setting `seed`)
TrailerShots.SEED = {{seed}}
-- The world the takes are framed in (setting `worldSeed`): Studio only and opt-in. Set the
-- Workspace attribute TrailerWorldSeed to it in the Edit datamodel before Play; a procedural
-- world reads Shared.Core.Trailer.pinnedSeed() at Start (a live server's world stays random).
TrailerShots.WORLD_SEED = {{worldSeed}}

-- The baseline every shot starts from, whatever ran before it (every take the same): each step
-- is a real Dev lever or a silent save write. TODO(agent): add the game's resets and seed levers
-- (out of a run, the boards' mock rows, gear / pets / upgrades back to a fresh save's, the random
-- rolls seeded with TrailerShots.SEED, god mode), so a retake after any shot films the same.
TrailerShots.PRELUDE = {
	{ "currency", 0 },
	{ "place", "spawn" },
}

-- Multi-place games: the places that film shots (keys = the Workspace attribute PlaceRole's
-- values; a place with no PlaceRole is "main"). nil = one place.
TrailerShots.places = nil :: { [string]: boolean }?

-- The game's own setup steps (server/TrailerSteps implements each): { [kind] = true }
TrailerShots.customSteps = {} :: { [string]: boolean }
-- More words no caption may say (unbuilt or post-launch features, modes the game doesn't have)
TrailerShots.forbidden = {} :: { string }
-- More levers / windows that are Robux-only, and setup levers that are loud (they fire a toast,
-- a reward or quest progress on their own: a setup writes the save instead)
TrailerShots.robuxActions = {} :: { [string]: boolean }
TrailerShots.robuxWindows = {} :: { [string]: boolean }
TrailerShots.loud = {} :: { [string]: string }
-- The most currency a setup may hand out (a plausible save at that point of the game); nil = any
TrailerShots.maxCurrency = nil :: number?

-- The HUD (client/TrailerHud): what each UI mode hides, by name. The core's own names are built
-- in (the DEV toggle, the Shop nav button, the currency "+", the core HUD frame in popups mode).
-- TODO(agent): the game's own guis: its HUD chrome ScreenGuis (gone in popups mode), pop-ups no
-- shot asks for (gone in every mode), and named elements to hide in every mode (Robux offers).
TrailerShots.hud = {
	-- popups mode: these ScreenGuis are the HUD's chrome (bars, minimap, dashboards)
	chrome = {} :: { [string]: boolean },
	-- every mode: these ScreenGuis are pop-ups no shot asks for (offer cards, guide arrows)
	never = {} :: { [string]: boolean },
	-- every mode: GUI objects with these names are hidden (true), or only inside an ancestor of
	-- that name (a string)
	hide = {} :: { [string]: any },
	-- every mode: BillboardGuis inside this Workspace folder are hidden (NPC labels); nil = none
	npcFolder = nil :: string?,
}

-- TODO(agent): the real shot list (12-20 shots of about 2 s, the vault's Launch/Trailer.md "The
-- structure"), then the manifest's `dev` buttons to match (checks/trailer pins them). These three
-- placeholders film in any fresh game: the character walking, the spawn from above, the Settings
-- window over the HUD.
TrailerShots.list = {
	---------------------------------------------------------------- the hook (0:00-0:05)
	{
		id = "S01",
		name = "Start",
		section = "hook",
		dur = 1.5,
		caption = "THE CORE PROMISE",
		claims = {},
		ui = "clean",
		subject = "player",
		focus = 0.5,
		short = true,
		setup = {},
		beats = {},
		pilot = {
			{ t = -1, gas = 1, steer = 0 },
			{ t = 0.8, gas = 1, steer = 0.6 },
		},
		cam = { kind = "dolly", from = { -20, 5, 8 }, to = { -18, 4, -8 }, look = { 0, 2, -6 }, fov = 62 },
	},
	{
		id = "S02",
		name = "Payoff",
		section = "hook",
		dur = 2,
		caption = "THE LATE-GAME PAYOFF",
		claims = {},
		ui = "popups",
		subject = "world",
		anchor = { 0, 4, 0, 0 },
		focus = 0.5,
		short = true,
		setup = {},
		beats = {},
		cam = { kind = "orbit", r = 80, h = 35, a0 = -40, a1 = 30, look = { 0, 0, 0 }, fov = 60 },
	},
	---------------------------------------------------------------- the loop (0:05-0:13)
	{
		id = "S03",
		name = "Settings",
		section = "loop",
		dur = 2,
		caption = "THE CORE LOOP",
		claims = {},
		ui = "full",
		subject = "player",
		focus = 0.5,
		short = false,
		setup = {
			{ "currency", 250 },
			{ "open", "settings" },
		},
		beats = {},
		pilot = {},
		cam = { kind = "chase" },
	},
}

TrailerShots.byId = {} :: { [string]: any }
for _, s in TrailerShots.list do
	TrailerShots.byId[s.id] = s
end

-- the shots a place films (multi-place games; one place: every shot)
function TrailerShots.forPlace(place: string): { any }
	local out = {}
	for _, s in TrailerShots.list do
		if s.place == nil or s.place == place then
			table.insert(out, s)
		end
	end
	return out
end

return TrailerShots
