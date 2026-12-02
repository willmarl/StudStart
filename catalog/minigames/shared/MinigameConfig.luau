--[[
	The AFK Pit's Mini Games (ported from DigPower's Config/Minigames; client in client/, server
	in server/MinigameService, rules in shared/MinigameMath): three small 2D games you play from
	the arcade in the AFK Pit while your character stands there (the afkpit feature). The window
	opens from the arcade pad; the server checks the same area before it starts a run.

	Every number a game plays by lives here, and both sides read it: the client's games move by
	these curves, and the server clamps a finished run's score to the most these curves allow in
	the time that really passed (MinigameMath.maxScore). Units: the play field is 100 units tall
	(its width follows the screen), speeds in units per second.

	  Spike Dash    an endless runner: your avatar runs; jump the spikes and bombs (twice in the
	                air), roll under the flying drills (S / Ctrl: a dash down in the air, a roll on
	                the ground). 3 hearts: a hit costs one (then a moment of flashing safety).
	                Score = distance (Points per unit run).
	  Drone Flight  a flappy game: a drone flies up through gaps in pillars (S / Ctrl dives). One
	                crash ends it. Score = pillars passed. Pillars stand at fixed distances
	                (FirstAt, Spacing), so the score per second never depends on the screen width.
	  Gem Catch     gems fall (worth more the rarer they are) and bombs; move left / right (keys
	                or drag) to catch them. 3 hearts, a bomb takes one. Score = gem points.

	Each game speeds up: Speed (or Fall) = Start + Accel x seconds, up to Max, then (Late) more
	slowly up to Late.Max, so a long run keeps getting harder for 3-4 minutes instead of levelling
	off after the first one (DigPower's owner: "more difficulty as the game gets longer"). None of
	the extra moves (double jump, roll, dive, hearts) changes how fast the score can grow: the run's
	speed and the drops' schedule are time-only curves, so maxScore stays the clamp.

	A run starts on your first input ("Tap to start!"): that input calls StartMinigame, so the
	server's clock and the run's clock start together (no countdown is left out).

	Rewards (MinigameMath.reward): a finished run pays its score's tier's Amount of {{currency}}
	(Core/Rewards "currency"). Only DailyRewards runs a UTC day pay. The checks keep the best any
	tier pays under RewardPerMinuteMax a minute of play, so the arcade never out-earns the game.
	-- TODO(agent): Amount from this game's income (DigPower scaled it by the player's progress:
	-- this life's deepest zone), the drone's image, the art's theme (client/Art: a blocky quarry).
]]

local Minigames = {}

Minigames.DailyRewards = 15 -- rewarded runs per UTC day (more runs still count for the best and the boards)
Minigames.Overhead = 5 -- seconds a run costs besides playing (the game-over panel, Play Again, the tap to start)
Minigames.RewardPerMinuteMax = 300 -- the most any tier may pay, in {{currency}} per minute of play + Overhead

-- The drone's picture (Drone Flight): a detailed icon (no flat images). DigPower's Drill Drone.
Minigames.DroneImage = "rbxassetid://139559888392824"

--[[
	The server's checks on a run (MinigameService, MinigameMath.finish):
	  MinStartGap   seconds between two StartMinigame calls (a new Start replaces the old run)
	  MaxRunSeconds a run older than this can't be finished (its token expired)
	  Grace         seconds of play time the clamp allows on top of the real time since Start
	  Slack         the clamp's share on top (x1.05): the client's frame steps round up
	  AbsurdFactor / AbsurdPlus   a score over AbsurdFactor x the clamp + AbsurdPlus is rejected
	                outright (no best, no reward); one between the clamp and that is cut to it
	  PitMargin     studs the server allows past the AFK Pit's floor (lag at its edge)
	  MaxScore      the most any best can be (the save's sanitize)
]]
Minigames.Server = {
	MinStartGap = 1,
	MaxRunSeconds = 20 * 60,
	Grace = 1.5,
	Slack = 1.05,
	AbsurdFactor = 1.5,
	AbsurdPlus = 20,
	PitMargin = 8,
	MaxScore = 1e9,
}

--[[
	The global Top 10 per game (server/MinigameBoards; the vault's Leaderboards rules): an
	OrderedDataStore per game (Store), keyed by UserId, the value = that player's best. A new best
	is written WriteDelay seconds after it lands (later bests in that window go in the same
	write), retried with a backoff on errors, and once more when the player leaves; the owner
	(ctx.Owner.id, user or group owner) is never written and their old entries are removed. The top 10 is read at
	once on a new server and then every ReadEvery seconds (ReadDepth entries, so 10 remain after
	skipping hidden ones). Only Studio falls back to an in-memory board with no DataStore access.
]]
Minigames.Board = {
	Top = 10,
	ReadDepth = 25,
	ReadEvery = 180,
	WriteDelay = 3,
	MaxBackoff = 600,
}

-- The games, in the window's order. Store names are saved data: never rename them.
Minigames.Games = {
	{
		Id = "SpikeDash",
		Name = "Spike Dash",
		Description = "Jump the spikes, roll under the drills!",
		Store = "Mini_SpikeDash_v1",
		Color = Color3.fromHex("#FF6715"), -- (StudKit orange)
		-- the run
		Speed = { Start = 48, Accel = 1.1, Max = 115, Late = { Accel = 0.85, Max = 270 } }, -- (115 at 61 s, ~210 at 3 min, 270 at ~4 min)
		Points = 1 / 8, -- score per unit run (a run at full speed: 14 a second)
		Ground = 78, -- the ground's top, from the field's top
		Gravity = 300,
		Jump = 104, -- the jump's speed up: 18 units high, 0.69 s in the air
		DoubleJump = 92, -- a second jump in the air (once until you land): its speed up
		DashFall = 230, -- S / Ctrl in the air: straight down at this speed (and a roll on landing)
		RollTime = 0.55, -- S / Ctrl on the ground: a roll this long ...
		RollScale = 0.45, -- ... at this share of your height (under the flying drills)
		Player = { X = 20, W = 13, H = 19 }, -- your avatar's box (its hitbox is Hitbox of it)
		Hitbox = 0.7,
		Lives = 3, -- hearts: a spike, bomb or drill costs one
		Invulnerable = 1.2, -- seconds of flashing safety after a hit
		-- obstacles: each is 1-3 spikes, a bomb, or (from FlyerFrom seconds) a flying drill at head
		-- height; a gap of the jump's air time (or the roll, the longer) + Reaction (+ up to Spread
		-- more) apart, so every one can be cleared
		FirstAt = 2, -- seconds before the first obstacle reaches you
		Reaction = 0.32,
		Spread = 0.9, -- (random extra spacing, s) shrinking to SpreadMin over the run
		SpreadShrink = 0.0055,
		SpreadMin = 0.08,
		SpikeW = 9,
		BombSize = 10,
		BombShare = 0.3, -- growing to BombMax
		BombGrow = 0.0022,
		BombMax = 0.55,
		FlyerFrom = 6,
		FlyerShare = 0.22, -- (from FlyerFrom) growing to FlyerMax
		FlyerGrow = 0.002,
		FlyerMax = 0.45,
		Flyer = { W = 15, H = 9, Y = 13 }, -- its box; Y = its centre's height over the ground
		Tiers = {
			{ Score = 60, Amount = 10 },
			{ Score = 190, Amount = 25 },
			{ Score = 400, Amount = 50 },
			{ Score = 850, Amount = 100 },
			{ Score = 1300, Amount = 150 },
		},
	},
	{
		Id = "DroneFlight",
		Name = "Drone Flight",
		Description = "Fly the drone between the pillars!",
		Store = "Mini_DroneFlight_v1",
		Color = Color3.fromHex("#2FCCFF"), -- (StudKit cyan)
		Speed = { Start = 36, Accel = 0.45, Max = 58, Late = { Accel = 0.25, Max = 105 } }, -- (58 at 49 s, ~90 at 3 min, 105 at ~3m 57s)
		Gravity = 230,
		Flap = 74, -- a flap's speed up (12 units of climb)
		Dive = 110, -- S / Ctrl: a quick push down (straight to this falling speed)
		MaxFall = 110,
		Drone = { X = 26, W = 12, H = 10 },
		Hitbox = 0.72,
		FirstAt = 90, -- units to the first pillar
		Spacing = 60, -- units between pillars
		PillarW = 13,
		Gap = { Start = 36, Min = 27, Shrink = 0.12, Late = { Per = -0.055, To = 18.5 } }, -- the gap's height (units), narrowing a second (27 at 75 s, ~21 at 3 min, 18.5 at ~3m 50s)
		GapRange = { 24, 72 }, -- where a gap's middle may be (from the top)
		GapStep = 24, -- the most a gap's middle moves from the last one, growing to GapStepMax
		GapStepGrow = 0.1,
		GapStepMax = 42,
		Ceiling = 2, -- the drone can't climb past this (it isn't a death)
		Ground = 92, -- touching the ground is
		Tiers = {
			{ Score = 3, Amount = 10 },
			{ Score = 10, Amount = 25 },
			{ Score = 20, Amount = 50 },
			{ Score = 35, Amount = 100 },
			{ Score = 60, Amount = 150 },
		},
	},
	{
		Id = "GemCatch",
		Name = "Gem Catch",
		Description = "Catch the falling gems, dodge the bombs!",
		Store = "Mini_GemCatch_v1",
		Color = Color3.fromHex("#9D2BFF"), -- (StudKit purple)
		Fall = { Start = 26, Accel = 0.35, Max = 52, Late = { Accel = 0.3, Max = 100 } }, -- (52 at 74 s, ~84 at 3 min, 100 at ~4m 14s)
		Spawn = { Start = 0.95, Min = 0.42, Faster = 0.008, Late = { Per = -0.0011, To = 0.22 } }, -- seconds between drops (0.42 at 66 s, ~0.29 at 3 min, 0.22 at ~4 min)
		BombShare = { Start = 0.14, Max = 0.36, Grow = 0.0035, Late = { Per = 0.0012, To = 0.58 } }, -- (0.36 at 63 s, ~0.5 at 3 min, 0.58 at ~4m 06s)
		FirstAt = 1, -- seconds to the first drop
		Lives = 3,
		Invulnerable = 1, -- seconds after a bomb hit
		MoveSpeed = 100,
		DragSpeed = 150, -- a drag (touch / mouse) walks to the finger at up to this
		Player = { Y = 88, W = 15, H = 19 }, -- your avatar (Y = its feet); it catches with its top half
		Hitbox = 0.8,
		ItemSize = 9,
		-- the gems, rarer = worth more
		Gems = {
			{ Id = "Copper", Value = 1, Weight = 40, Color = Color3.fromHex("#e0561c") },
			{ Id = "Tin", Value = 2, Weight = 25, Color = Color3.fromHex("#dfe8f0") },
			{ Id = "Gold", Value = 3, Weight = 16, Color = Color3.fromHex("#ffcf2e") },
			{ Id = "Emerald", Value = 5, Weight = 10, Color = Color3.fromHex("#2ee87a") },
			{ Id = "Ruby", Value = 8, Weight = 6, Color = Color3.fromHex("#ff2e55") },
			{ Id = "Prism", Value = 15, Weight = 3, Color = Color3.fromHex("#7ff3ff"), Rainbow = true },
		},
		Tiers = {
			{ Score = 25, Amount = 10 },
			{ Score = 60, Amount = 25 },
			{ Score = 120, Amount = 50 },
			{ Score = 220, Amount = 100 },
			{ Score = 350, Amount = 150 },
		},
	},
}

return Minigames
