--!nocheck
--[[
	The Mini Games' checks (ported from DigPower's tools/lib/MinigameChecks; run by the game's
	`lune run check`; ctx: docs/CONTRACT.md "Checks"):
	  - the config: three games, their saved store names, tiers that rise
	  - the skin (shared/MinigameSkin): complete for every game, every kind and scene layer it
	    names has an Art draw, every palette has every colour Art reads, and the window, the
	    games and the arcade take every themed name and colour from it
	  - the score clamp per game: zero before play, rising, never below what the client's games
	    can really score in that time (their own stepping, replayed), the finish rules
	  - the moves are fair and never raise the score rate (the score lines are the time-only
	    curves the clamp replays); harder the longer you last
	  - rewards: tiers in the currency, the best a minute under RewardPerMinuteMax; the daily cap
	  - the area: the AFK Pit (afkpit's floor) and its arcade, not the spawn or the Foo plate
	  - the save; the Top 10s (written within seconds, coalesced, retried, the owner off)
	  - the wiring: remotes, server checks, analytics, the input sink, the avatar's joints
]]

local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

return function(ctx)
	local check, Loader, shared, fs = ctx.check, ctx.Loader, ctx.shared, ctx.fs
	local M = Loader.require(shared.Features.minigames.MinigameMath)
	local C = Loader.require(shared.Features.minigames.MinigameConfig)
	local Save = Loader.require(shared.Core.Save)
	local AfkPitMath = Loader.require(shared.Features.afkpit.AfkPitMath)
	local P = "minigames: "

	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-6)
	end
	local function src(rel: string): string
		return (string.gsub(fs.readFile(ctx.dir .. "/" .. rel), "\r\n", "\n"))
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end

	--[[ 1. the config ]]
	check(P .. "three games", #C.Games == 3)
	local ids = {}
	for _, g in C.Games do
		ids[g.Id] = true
		check(P .. `{g.Id}: its own store ("Mini_{g.Id}_v1"); no looks in the config (names and colours are the skin's)`, g.Store == `Mini_{g.Id}_v1` and g.Name == nil and g.Description == nil and g.Color == nil)
		local rising = true
		for i = 2, #g.Tiers do
			local a, b = g.Tiers[i - 1], g.Tiers[i]
			if not (b.Score > a.Score and b.Amount >= a.Amount) then
				rising = false
			end
		end
		check(P .. `{g.Id}: reward tiers rise (score, amount)`, rising and #g.Tiers >= 3)
		check(P .. `{g.Id}: M.game finds it`, M.game(g.Id) == g)
	end
	check(P .. "Spike Dash, Drone Flight, Gem Catch", ids.SpikeDash and ids.DroneFlight and ids.GemCatch)
	check(P .. "unknown ids are refused", M.game("Nope") == nil and M.game(5) == nil and M.game(nil) == nil)
	check(P .. "a daily cap of rewarded runs", C.DailyRewards == 15)

	--[[ 1b. the skin ]]
	local Skin = Loader.require(shared.Features.minigames.MinigameSkin)
	local art = src("client/Art.luau")
	local drawn, layered, palKeys = {}, {}, {}
	for k in art:gmatch("function Art%.draw%.([%w_]+)%(") do
		drawn[k] = true
	end
	for k in art:gmatch("function Art%.layers%.([%w_]+)%(") do
		layered[k] = true
	end
	for k in art:gmatch("pal%.([%w_]+)") do
		palKeys[k] = true
	end
	local function hex(s: any): boolean
		return type(s) == "string" and string.match(s, "^#%x%x%x%x%x%x$") ~= nil
	end
	local function words(s: any): boolean
		return type(s) == "string" and string.match(s, "%S") ~= nil
	end
	check(P .. "skin: `themed` is a true / false switch (the doctor warns while it's false)", type(Skin.themed) == "boolean")
	local T, L = Skin.text or {}, Skin.look or {}
	check(P .. "skin: the window's and the arcade's words (title, subtitle, notAtPit, arcade, arcadeSub)",
		words(T.title) and words(T.subtitle) and words(T.notAtPit) and words(T.arcade) and words(T.arcadeSub))
	check(P .. "skin: the look (icon, header, arcade, backdrop top / bottom, box, ink) and the newBest sound",
		words(L.icon) and words(L.header) and words(L.arcade) and type(L.backdrop) == "table" and hex(L.backdrop[1]) and hex(L.backdrop[2]) and hex(L.box) and hex(L.ink) and words(Skin.sounds and Skin.sounds.newBest))
	check(P .. "skin: Art draws its default kinds and layers", drawn.spikes and drawn.bomb and drawn.rocket and drawn.pillar and drawn.copter and drawn.image and drawn.crystal and layered.ground)
	local OPTIONAL = { stars = true, moon = true, sunLow = true }
	for name, pal in Skin.palettes or {} do
		local missing = {}
		for k in palKeys do
			if not OPTIONAL[k] then
				local v = pal[k]
				local ok = hex(v)
				if k == "sky" then
					ok = type(v) == "table" and #v >= 2
					for _, c in (if type(v) == "table" then v else {}) do
						ok = ok and hex(c)
					end
				end
				if not ok then
					table.insert(missing, k)
				end
			end
		end
		table.sort(missing)
		check(P .. `skin: palette "{name}" has every colour Art reads`, #missing == 0, table.concat(missing, ", "))
	end
	local ROLES = { SpikeDash = { "row", "ball", "flyer" }, DroneFlight = { "pillar" }, GemCatch = { "drop" } }
	local BUTTON = { SpikeDash = true, DroneFlight = true }
	for _, g in C.Games do
		local s = Skin.of(g.Id)
		check(P .. `skin {g.Id}: a name, a blurb, a card colour, a palette it has, a scene and the controls lines`,
			s ~= nil and words(s.name) and words(s.blurb) and hex(s.color) and Skin.palettes[s.palette] ~= nil and type(s.scene) == "table" and #s.scene > 0
				and type(s.controls) == "table" and words(s.controls.keys) and words(s.controls.touch) and (not BUTTON[g.Id] or words(s.controls.button)))
		if s then
			local bad, ground = {}, false
			for _, kind in s.scene or {} do
				if not layered[kind] then
					table.insert(bad, kind)
				end
				ground = ground or kind == "ground"
			end
			check(P .. `skin {g.Id}: every scene layer is an Art.layers kind, the ground among them`, #bad == 0 and ground, table.concat(bad, ", "))
			local missing = {}
			for _, role in ROLES[g.Id] or {} do
				local kind = s.hazards and s.hazards[role]
				if not (type(kind) == "string" and drawn[kind]) then
					table.insert(missing, `{role} = {tostring(kind)}`)
				end
			end
			check(P .. `skin {g.Id}: every hazard role has a kind Art draws ({table.concat(ROLES[g.Id] or {}, ", ")})`, #missing == 0, table.concat(missing, "; "))
		end
	end
	local df = Skin.of("DroneFlight") or {}
	check(P .. "skin DroneFlight: the flyer is a kind Art draws (\"image\": an uploaded detailed icon, rbxassetid://...)",
		type(df.player) == "string" and drawn[df.player] and (df.player ~= "image" or (type(df.image) == "string" and string.match(df.image, "^rbxassetid://%d+$") ~= nil)))
	do
		local gc = Skin.of("GemCatch") or {}
		local pickups = gc.pickups or {}
		local missing, known = {}, {}
		for _, gem in M.game("GemCatch").Gems do
			known[gem.Id] = true
			local p = pickups[gem.Id]
			if not (type(p) == "table" and type(p.kind) == "string" and drawn[p.kind] and hex(p.color)) then
				table.insert(missing, gem.Id)
			end
		end
		for id in pickups do
			if not known[id] then
				table.insert(missing, `{id} (not a gem in the config)`)
			end
		end
		check(P .. "skin GemCatch: every gem has a pickup kind Art draws and a colour (and no stray ones)", #missing == 0, table.concat(missing, ", "))
	end
	do
		-- the window, the games and the arcade take every themed name and colour from the skin
		local ui = src("client/MinigamesWindow.luau")
		local literal = {}
		for _, s in { T.title, T.subtitle, T.notAtPit, T.arcade } do
			if type(s) == "string" and has(ui, `"{s}"`) then
				table.insert(literal, s)
			end
		end
		for _, g in C.Games do
			local s = Skin.of(g.Id)
			for _, v in { s and s.name, s and s.blurb, s and s.controls and s.controls.keys } do
				if type(v) == "string" and has(ui, `"{v}"`) then
					table.insert(literal, v)
				end
			end
		end
		check(P .. "skin: the window shows no themed name of its own (none of the skin's words are written in it)", #literal == 0, table.concat(literal, " | "))
		check(P .. "skin: the window's title, subtitle, cards, tabs, play header, controls, pit message, icon, header, colours and sound come from the skin",
			has(ui, "Skin.text.title") and has(ui, "Skin.text.subtitle") and has(ui, "Text = look.name") and has(ui, "Text = look.blurb") and has(ui, "variant = Skin.color(look.color)")
				and has(ui, "text = skinOf(g.Id).name") and has(ui, "skinOf(mode.id).name") and has(ui, "HOW[g.Id] = skinOf(g.Id).controls") and has(ui, "setFailure(Skin.text.notAtPit)")
				and has(ui, "Kit.icon(Skin.look.icon)") and has(ui, "headerVariant = Skin.look.header") and has(ui, "Skin.look.backdrop") and has(ui, "Kit.Sound.play(Skin.sounds.newBest)"))
		local svc0 = src("server/MinigameService.luau")
		check(P .. "skin: the arcade's sign and colour come from the skin", has(svc0, "title = Skin.text.arcade") and has(svc0, "sub = Skin.text.arcadeSub") and has(svc0, "variant = Skin.look.arcade"))
		local scenes = true
		for id, file in { SpikeDash = "SpikeDash", DroneFlight = "DroneFlight", GemCatch = "GemCatch" } do
			local text = src(`client/{file}.luau`)
			if not (has(text, `Skin.of("{id}")`) and has(text, "Art.scene(world, self.field, skin,") and has(text, "Art.make(")) then
				scenes = false
			end
		end
		check(P .. "skin: each game draws its scene and kinds from its skin (Art.scene, Art.make)", scenes and has(art, "Art.scene(frame, field, skin,") and not has(art, "Art.Palettes"))
	end

	--[[ 2. the clamp ]]
	local dt = 1 / 60
	-- the client's own stepping (speed at the step's start, dt <= 1/20), replayed
	local function clientScore(id: string, seconds: number, step: number): number
		local g = M.game(id)
		local t, dist = 0, 0
		if id == "GemCatch" then
			local maxValue = 0
			for _, gem in g.Gems do
				maxValue = math.max(maxValue, gem.Value)
			end
			local nextDrop, drops = g.FirstAt, 0
			while t + step <= seconds + 1e-9 do
				t += step
				while nextDrop <= t do
					drops += 1
					nextDrop += M.spawnEvery(g, nextDrop)
				end
			end
			return drops * maxValue -- (every drop a Prism, every one caught)
		end
		while t + step <= seconds + 1e-9 do
			dist += M.speedAt(g.Speed, t) * step
			t += step
		end
		if id == "SpikeDash" then
			return math.floor(dist * g.Points)
		end
		return if dist >= g.FirstAt then math.floor((dist - g.FirstAt) / g.Spacing) + 1 else 0
	end
	for _, g in C.Games do
		check(P .. `clamp {g.Id}: nothing at 0 s`, M.maxScore(g.Id, 0) == 0)
		local rises, covers = true, true
		local last = -1
		for s = 0, 300, 5 do
			local v = M.maxScore(g.Id, s)
			if v < last then
				rises = false
			end
			last = v
			for _, step in { dt, 1 / 20, 1 / 144 } do
				if clientScore(g.Id, s, step) > v + 1e-6 then
					covers = false
				end
			end
		end
		check(P .. `clamp {g.Id}: never falls with time`, rises)
		check(P .. `clamp {g.Id}: never below what the client's game can score in that time (60 / 20 / 144 fps)`, covers)
		check(P .. `clamp {g.Id}: a perfect player's score is within the clamp`, M.bestScore(g.Id, 90) <= M.maxScore(g.Id, 90) + 1e-6)
	end
	local sp = C.Games[1].Speed
	local tMax = (sp.Max - sp.Start) / sp.Accel
	local integralOk = true
	for _, g in C.Games do
		local c = g.Speed or g.Fall
		local sum, step = 0, 0.001
		for i = 0, 400000 - 1 do
			sum += M.speedAt(c, (i + 0.5) * step) * step
			if i % 50000 == 49999 and not near(sum, M.distance(c, (i + 1) * step), 0.05) then
				integralOk = false
			end
		end
	end
	local lateEnd = tMax + (sp.Late.Max - sp.Max) / sp.Late.Accel
	check(P .. "clamp: each game's distance is its speed's integral, early ramp, late ramp and the top speed after",
		integralOk and near(M.distance(sp, 10), sp.Start * 10 + sp.Accel * 50, 1e-6) and near(M.speedAt(sp, tMax), sp.Max, 1e-6) and near(M.speedAt(sp, 10000), sp.Late.Max))

	-- harder the longer you last: every knob keeps moving past the first minute
	do
		local sd, df, gc = C.Games[1], C.Games[2], C.Games[3]
		local function harder(a: number, b: number, more: boolean): boolean
			return if more then b > a + 1e-9 else b < a - 1e-9
		end
		local s60, b60, f60 = M.spikeMix(sd, 60)
		local s150, b150, f150 = M.spikeMix(sd, 150)
		check(P .. "difficulty: Spike Dash still speeds up, tightens and adds bombs and flyers from 1 to 2.5 minutes",
			harder(M.speedAt(sd.Speed, 60), M.speedAt(sd.Speed, 150), true) and harder(s60, s150, false) and harder(b60, b150, true) and harder(f60, f150, true) and lateEnd >= 180 and sd.SpreadMin >= 0 and sd.Reaction >= 0.25)
		check(P .. "difficulty: Drone Flight still speeds up, narrows its gaps and moves them further from 1 to 2.5 minutes",
			harder(M.speedAt(df.Speed, 60), M.speedAt(df.Speed, 150), true) and harder(M.gapAt(df, 90), M.gapAt(df, 150), false) and harder(M.gapStepAt(df, 60), M.gapStepAt(df, 150), true) and M.gapAt(df, 10000) >= df.Drone.H * df.Hitbox * 2.5)
		check(P .. "difficulty: Gem Catch's drops still fall faster, come sooner and hold more bombs from 1.5 to 2.5 minutes",
			harder(M.speedAt(gc.Fall, 90), M.speedAt(gc.Fall, 150), true) and harder(M.spawnEvery(gc, 90), M.spawnEvery(gc, 150), false) and harder(M.bombShare(gc, 90), M.bombShare(gc, 150), true))
	end

	local S = C.Server
	local run = { Game = "SpikeDash", StartedAt = 1000 }
	local ok1, why1 = M.finish(run, 1000 - 0.5, 0)
	check(P .. "finish: a clock that ran backwards is refused", ok1 == false and why1 == "early")
	local ok0, s0 = M.finish(run, 1000, 1e6)
	check(P .. "finish: a Finish the moment it started can score only what Grace allows", ok0 == false and s0 == "impossible" and M.finish(run, 1000, math.floor(M.maxScore("SpikeDash", S.Grace))) == true)
	local ok2, why2 = M.finish(run, 1000 + S.MaxRunSeconds + 1, 10)
	check(P .. "finish: an old token has expired", ok2 == false and why2 == "expired")
	local at = 1000 + 30
	local cap = math.floor(M.maxScore("SpikeDash", 30 + S.Grace) * S.Slack)
	local ok3, s3, c3 = M.finish(run, at, 120)
	check(P .. "finish: a fair score is kept", ok3 and s3 == 120 and c3 == false)
	local ok4, s4, c4 = M.finish(run, at, cap + 5)
	check(P .. "finish: a score a bit past the clamp is cut to it", ok4 and s4 == cap and c4 == true, `{s4} vs {cap}`)
	local ok5, why5 = M.finish(run, at, cap * 10)
	check(P .. "finish: an absurd score is rejected", ok5 == false and why5 == "impossible")
	local junk = true
	for _, bad in { -1, 0 / 0, math.huge, "100", {} } do
		if M.finish(run, at, bad) ~= false then
			junk = false
		end
	end
	check(P .. "finish: junk scores (negative, NaN, inf, strings, tables) are refused", junk)
	check(P .. "finish: an unknown game is refused", M.finish({ Game = "X", StartedAt = 0 }, 100, 1) == false)
	check(P .. "finish: Drone Flight can't pass a pillar in its first seconds", M.maxScore("DroneFlight", 1) == 0 and M.finish({ Game = "DroneFlight", StartedAt = 0 }, 0.5, 50) == false)

	--[[ 2b. the moves and hearts ]]
	local sd, df, gc = M.game("SpikeDash"), M.game("DroneFlight"), M.game("GemCatch")
	check(P .. "moves: Spike Dash and Gem Catch have 3 hearts, Drone Flight none (one crash ends it)", sd.Lives == 3 and gc.Lives == 3 and df.Lives == nil and sd.Invulnerable > 0.5)
	local fl = sd.Flyer
	local standTop, rollTop = sd.Player.H * sd.Hitbox, sd.Player.H * sd.RollScale * sd.Hitbox
	local flyLo, flyHi = fl.Y - fl.H * sd.Hitbox / 2, fl.Y + fl.H * sd.Hitbox / 2
	check(P .. "moves: a standing runner meets the flyer, a rolling one passes under it", standTop > flyLo + 1 and rollTop < flyLo - 1)
	local apex1 = sd.Jump ^ 2 / (2 * sd.Gravity)
	local apex2 = apex1 + sd.DoubleJump ^ 2 / (2 * sd.Gravity)
	check(P .. "moves: a single jump clears spikes and bombs; a double jump clears the flyer", apex1 > sd.BombSize * sd.Hitbox + 2 and apex1 > (sd.SpikeW * 0.7 + 1.4) * 0.85 + 2 and apex2 > flyHi + 2)
	local slowest = sd.Flyer.W * sd.Hitbox + sd.Player.W * sd.Hitbox
	check(P .. "moves: a roll lasts longer than the flyer takes to pass at the slowest speed", sd.RollTime > slowest / sd.Speed.Start + 0.1)
	check(P .. "moves: Drone Flight's dive is a push down within its fall cap, Gem Catch's drag is a walk (capped)", df.Dive > 0 and df.Dive <= df.MaxFall and gc.DragSpeed >= gc.MoveSpeed and gc.DragSpeed <= 2 * gc.MoveSpeed)
	local dash = src("client/SpikeDash.luau")
	local flight = src("client/DroneFlight.luau")
	local catch = src("client/GemCatch.luau")
	check(P .. "moves: the score lines are the clamp's time-only curves (jumps, rolls, dives, drags never touch them)",
		has(dash, "self.dist += speed * dt") and has(dash, "self.score = math.floor(self.dist * g.Points)") and has(dash, "return MinigameMath.speedAt(self.g.Speed, self.t)")
			and has(flight, "self.dist += MinigameMath.speedAt(g.Speed, self.t) * dt") and has(flight, "math.floor((self.dist - g.FirstAt) / g.Spacing) + 1")
			and has(catch, "self.nextDrop += MinigameMath.spawnEvery(g, self.nextDrop)") and has(catch, "self.score += it.gem.Value"))
	check(P .. "moves: nothing is created while a game runs (pools, sliding layers)", has(dash, "self.pool:get(o.key)") and has(flight, 'self.pool:get("up")') and has(catch, "self.pool:get(item.key)"))

	--[[ 3. rewards and the daily cap ]]
	check(P .. "reward: nothing below the first tier", #M.reward("SpikeDash", 10) == 0)
	local tierOne = C.Games[1].Tiers[1]
	local r1 = M.reward("SpikeDash", tierOne.Score)
	check(P .. "reward: the tier's Amount of the currency (a Core/Rewards list)", #r1 == 1 and r1[1].kind == "currency" and r1[1].amount == tierOne.Amount)
	local top = C.Games[1].Tiers[#C.Games[1].Tiers]
	check(P .. "reward: the top tier pays the most", M.reward("SpikeDash", top.Score)[1].amount > r1[1].amount)
	for _, g in C.Games do
		local rpm = M.rewardPerMinute(g.Id)
		check(P .. `reward {g.Id}: the best tier pays at most {C.RewardPerMinuteMax} a minute of play`, rpm > 0 and rpm <= C.RewardPerMinuteMax, string.format("%.1f", rpm))
	end
	check(P .. "reward: tiers by score", M.tier("GemCatch", 0) == nil and M.tier("GemCatch", C.Games[3].Tiers[2].Score) == 2 and M.tier("GemCatch", 1e9) == #C.Games[3].Tiers)

	local day = 20000 * 86400
	local m = { Best = {}, Runs = 0, Day = 0, DayRuns = 0 }
	check(P .. "cap: a fresh save has the whole day", M.left(m, day + 10) == C.DailyRewards)
	for _ = 1, C.DailyRewards do
		M.countRun(m, day + 100, true)
	end
	check(P .. "cap: 15 rewarded runs use the day up", M.left(m, day + 200) == 0 and m.Runs == C.DailyRewards)
	M.countRun(m, day + 300, false)
	check(P .. "cap: an unrewarded run counts as a run, not against the cap", m.Runs == C.DailyRewards + 1 and m.DayRuns == C.DailyRewards)
	check(P .. "cap: the next UTC day has the whole cap again", M.left(m, day + 86400 + 5) == C.DailyRewards)
	M.countRun(m, day + 86400 + 5, true)
	check(P .. "cap: a new day's first run starts its count over", m.DayRuns == 1 and m.Day == day // 86400 + 1)
	check(P .. "cap: resets at the next UTC midnight", M.resetAt(day + 500) == day + 86400)

	--[[ 4. the area: the AFK Pit ]]
	local L = AfkPitMath.layout()
	local o = AfkPitMath.Config.origin
	check(P .. "area: the AFK Pit's middle is in", M.atPit(o + Vector3.new(0, 3, 0)) == true)
	check(P .. "area: the arcade pad is in the pit (you play standing there)", M.atPit(L.arcade.center + Vector3.new(0, 3, 0)) == true)
	local allSpots = true
	for _, s in L.spots do
		if not M.atPit(s.center + Vector3.new(0, 3, 0)) then
			allSpots = false
		end
	end
	check(P .. "area: every AFK spot is in the pit (play while you earn)", allSpots)
	local outside = o + Vector3.new(AfkPitMath.Config.Floor.X / 2 + 4, 3, 0)
	check(P .. "area: 4 studs past the floor is out, within the server's margin is in", M.atPit(outside) == nil and M.atPit(outside, C.Server.PitMargin) == true)
	check(P .. "area: the spawn is not the pit", M.atPit(Vector3.new(0, 3, 20)) == nil)
	check(P .. "area: high above the pit is not the pit", M.atPit(o + Vector3.new(0, 80, 0)) == nil)

	--[[ 5. the save ]]
	local d = Save.template(Save.fragments(shared.Features))
	check(P .. "save field in the template", type(d.Minigames) == "table" and next(d.Minigames.Best) == nil and d.Minigames.Runs == 0)
	local messy = M.sanitize({ Best = { SpikeDash = 290.7, Nope = 5, GemCatch = -3, DroneFlight = "12" }, Runs = "7", Day = 0 / 0, DayRuns = -2 })
	check(P .. "save: bests repaired (whole, known games, junk dropped)", messy.Best.SpikeDash == 290 and messy.Best.Nope == nil and messy.Best.GemCatch == nil and messy.Best.DroneFlight == 12)
	check(P .. "save: counters repaired (whole, never negative)", messy.Runs == 7 and messy.Day == 0 and messy.DayRuns == 0)
	local again = M.sanitize(messy)
	check(P .. "save: sanitize is idempotent", again.Runs == messy.Runs and again.Best.SpikeDash == 290)
	check(P .. "save: junk becomes the default", M.sanitize("x").Runs == 0 and next(M.sanitize(nil).Best) == nil)

	--[[ 6. the Top 10s ]]
	local server = Loader.folder(ctx.dir .. "/server")
	local Boards = Loader.require(server.MinigameBoards)
	local OWNER = 42
	local function fakeStore(fail: () -> boolean)
		local store = { data = {}, sets = 0, removes = 0, reads = 0 }
		function store:SetAsync(key, value)
			self.sets += 1
			if fail() then
				error("DataStore request failed")
			end
			self.data[key] = value
		end
		function store:RemoveAsync(key)
			self.removes += 1
			if fail() then
				error("DataStore request failed")
			end
			self.data[key] = nil
		end
		function store:GetSortedAsync(_asc, n)
			self.reads += 1
			if fail() then
				error("DataStore request failed")
			end
			local rows = {}
			for k, v in self.data do
				table.insert(rows, { key = k, value = v })
			end
			table.sort(rows, function(a, b)
				return a.value > b.value
			end)
			local page = {}
			for i = 1, math.min(n, #rows) do
				page[i] = rows[i]
			end
			return { IsFinished = true, GetCurrentPage = function()
				return page
			end }
		end
		return store
	end
	local function setup(studio: boolean, failing: boolean)
		local now = 0
		local stores = {}
		local nameCalls = 0
		local board = Boards.new({
			games = C.Games,
			cfg = C.Board,
			open = function(name)
				stores[name] = fakeStore(function()
					return failing
				end)
				return stores[name]
			end,
			studio = studio,
			offBoards = function(id)
				return id == OWNER
			end,
			names = function(list)
				nameCalls += 1
				local out = {}
				for _, id in list do
					out[id] = "P" .. id
				end
				return out
			end,
			clock = function()
				return now
			end,
			warn = function() end,
		})
		return board, stores, function(s)
			now += s
		end, function()
			return nameCalls
		end
	end

	local live, liveStores, tick = setup(false, true)
	live:Refresh()
	live:Submit(7, "SpikeDash", 300, "Ann")
	tick(C.Board.WriteDelay + 0.1)
	live:Step()
	local spikeLive = liveStores["Mini_SpikeDash_v1"]
	local firstTries = spikeLive.sets
	check(P .. "boards (live, store down): the new best is tried within seconds", firstTries >= 1)
	tick(1)
	live:Step()
	check(P .. "boards (live, store down): backs off instead of hammering the store", spikeLive.sets == firstTries)
	tick(C.Board.MaxBackoff + 1)
	live:Step()
	check(P .. "boards (live, store down): keeps the best queued and retries after the backoff", spikeLive.sets > firstTries and live.pending[7] ~= nil and live.pending[7].SpikeDash == 300)
	local rows, source = live:Top("SpikeDash")
	check(P .. "boards (live, store down): never falls back to a local list", source ~= "studio" and #rows == 0 and live.mode ~= "studio")

	local board, stores, tick2, nameCalls = setup(false, false)
	board:Refresh()
	board:Submit(7, "SpikeDash", 100, "Ann")
	board:Submit(7, "SpikeDash", 250, "Ann")
	board:Submit(8, "SpikeDash", 400, "Bo")
	local spike = stores["Mini_SpikeDash_v1"]
	board:Step()
	check(P .. "boards: nothing written before WriteDelay (bests coalesce)", spike.sets == 0)
	tick2(C.Board.WriteDelay + 0.1)
	board:Step()
	check(P .. "boards: one write per player per game, the latest best", spike.sets == 2 and spike.data["7"] == 250 and spike.data["8"] == 400)
	board:Submit(OWNER, "SpikeDash", 9999, "Owner")
	tick2(C.Board.WriteDelay + 0.1)
	board:Step()
	check(P .. "boards: the owner is never written", spike.data[tostring(OWNER)] == nil)
	spike.data[tostring(OWNER)] = 5000
	board:Visit(OWNER)
	check(P .. "boards: the owner's old entries are removed on their visit", spike.data[tostring(OWNER)] == nil and spike.removes >= 1)
	spike.data[tostring(OWNER)] = 5000
	for i = 1, 14 do
		spike.data[tostring(100 + i)] = i
	end
	board:Refresh()
	local list, src2 = board:Top("SpikeDash")
	check(P .. "boards: the read skips the owner and ranks the rest 1, 2, 3 ... (10 rows)", src2 == "global" and #list == C.Board.Top and list[1].UserId == 8 and list[1].Rank == 1 and list[2].Score == 250 and list[10].Rank == 10)
	local calls = nameCalls()
	board:Refresh()
	check(P .. "boards: names are cached across reads", nameCalls() == calls)
	board:Submit(9, "GemCatch", 30, "Cy")
	board:Flush(9)
	check(P .. "boards: a player leaving is written at once (Flush)", stores["Mini_GemCatch_v1"].data["9"] == 30)

	local studio = setup(true, true)
	studio:Refresh()
	studio:Submit(7, "DroneFlight", 12, "Ann")
	studio:Submit(OWNER, "DroneFlight", 20, "Owner")
	local srows, ssource = studio:Top("DroneFlight")
	check(P .. "boards (Studio, no access): an in-memory board, the owner on it for testing", ssource == "studio" and #srows == 2 and srows[1].UserId == OWNER and srows[2].Name == "Ann")

	--[[ 7. the wiring ]]
	local svc = src("server/MinigameService.luau")
	local served = true
	for _, name in { "StartMinigame", "FinishMinigame", "GetMinigames", "GetMinigameTop", "MinigameRig" } do
		if not has(svc, `ctx.Remotes.Function("{name}").OnServerInvoke`) then
			served = false
		end
	end
	check(P .. "wiring: the five remotes are served", served)
	check(P .. "wiring: Start checks the game, the save, the rate and the pit (with the margin); one run at a time",
		has(svc, "MinigameMath.game(gameId)") and has(svc, "Minigames.Server.MinStartGap") and has(svc, "MinigameMath.atPit(root.Position, Minigames.Server.PitMargin)") and has(svc, "runs[player] = run"))
	check(P .. "wiring: Finish spends the token first and clamps through MinigameMath.finish on the server's clock", has(svc, "runs[player] = nil -- (a token is spent on its first Finish)") and has(svc, "MinigameMath.finish(run, os.clock(), score)"))
	check(P .. "wiring: rewards through Core/Rewards, capped a day", has(svc, 'ctx.Rewards.grant(player, rewards, "Minigame"') and has(svc, "MinigameMath.left(m, now)"))
	check(P .. "wiring: the owner off the boards; only Studio falls back", has(svc, "Owner = ctx.Owner") and has(svc, "Owner.id()") and has(svc, "studio = RunService:IsStudio()") and has(svc, "board:Refresh() -- (a new server reads the top 10s at once)") and has(svc, "pcall(board.Flush, board, player.UserId)"))
	check(P .. "wiring: the server rig is stripped of scripts and lives in your PlayerGui only", has(svc, 'd:IsA("BaseScript")') and has(svc, "holder.Parent = gui"))
	check(P .. "wiring: the arcade is a StudKit WorldPad in the AFK Pit's arcade slot", has(svc, "AfkPitMath.layout().arcade") and has(svc, "WorldPad.new("))
	local input = src("client/Input.luau")
	check(P .. "wiring: a game sinks the keys at a high priority and turns the controls off, and gives them back",
		has(input, "BindActionAtPriority(ACTION") and has(input, "return Enum.ContextActionResult.Sink") and has(input, "pcall(c.Disable, c)") and has(input, "pcall(c2.Enable, c2)") and has(input, "ContextActionService:UnbindAction(ACTION)"))
	local ui = src("client/MinigamesWindow.luau")
	check(P .. "wiring: the window has the red X (onClose) and gives the keys back when it goes", has(ui, "local close = props.onClose") and has(ui, "onClose = close,") and has(ui, "Input.releaseAll()"))
	check(P .. "wiring: the game screen starts a run on the server at its first input and reports the score", has(ui, 'Kit.call("StartMinigame", g.Id)') and has(ui, 'Kit.call("FinishMinigame", token, final)') and has(ui, "Tap to start!"))
	check(P .. "wiring: the game over has Play Again and Top 10, the Top 10 its tabs and a pinned You row", has(ui, 'text = "Play Again"') and has(ui, 'text = "Top 10"') and has(ui, "local function Tab(") and has(ui, "you = true,"))
	check(P .. "wiring: no client script uses a DataStore", not has(ui, "DataStoreService"))
	do
		-- the avatar animates: a description-made rig has no Motor6Ds outside the Workspace, so
		-- Avatar builds all 15 R15 joints (and the accessory welds) before it loads the tracks
		local avatar = src("client/Avatar.luau")
		local joints = 0
		for _ in avatar:gmatch('{ "%a+", "%a+", "%a+", "%a+RigAttachment" }') do
			joints += 1
		end
		local jointAt = avatar:find("if joint(rig) < #JOINTS then", 1, true)
		local loadAt = avatar:find("animator:LoadAnimation(anim)", 1, true)
		check(P .. "avatar: the rig gets its 15 R15 joints and accessory welds before the run / jump / idle tracks load",
			joints == 15 and has(avatar, 'Instance.new("Motor6D")') and has(avatar, 'Instance.new("Weld")') and jointAt ~= nil and loadAt ~= nil and jointAt < loadAt)
		local shownAt = avatar:find("vp.Parent = frame", 1, true)
		check(P .. "avatar: the viewport is on screen before the tracks load (else they never advance)", shownAt ~= nil and loadAt ~= nil and shownAt < loadAt)
	end
end
