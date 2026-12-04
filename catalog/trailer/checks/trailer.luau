--!nocheck
-- The trailer director's checks: every shot of shared/TrailerShots is valid against the REAL game
-- (its Dev actions exist, its windows exist, its save paths exist, nothing Robux-only, no loud
-- lever in a setup), every caption is true (each number backed by a claim the configs prove;
-- nothing forbidden), the 40 s and 15 s cuts fit (the drop at 1.5 s), the validator catches bad
-- shots, the slate maths (a red frame, red / shot / red, a reel of several), the Dev buttons
-- match the shot list, the server's refusals, the trailer flag in the core (App, Sounds), the
-- HUD modes' names exist, and the assembler came along.
return function(ctx)
	local check, Loader, shared, fs, dir, Gen = ctx.check, ctx.Loader, ctx.shared, ctx.fs, ctx.dir, ctx.Gen
	local T = "trailer: "
	local Shots = Loader.require(shared.Features.trailer.TrailerShots)
	local M = Loader.require(shared.Features.trailer.TrailerMath)
	local Save = Loader.require(shared.Core.Save)

	local function read(path)
		return if fs.isFile(path) then fs.readFile(path) else ""
	end
	local function has(text, s)
		return string.find(text, s, 1, true) ~= nil
	end
	local function walk(path, out)
		out = out or {}
		if fs.isDir(path) then
			for _, n in fs.readDir(path) do
				walk(path .. "/" .. n, out)
			end
		elseif string.match(path, "%.luau$") then
			table.insert(out, path)
		end
		return out
	end

	---------------------------------------------------------------- the facts, from the real game
	-- every Dev action the game registers: the core's, every feature's server code, the game's own
	local devActions = {}
	local serverFiles = walk("src/server", {})
	walk("src/game/server", serverFiles)
	if fs.isDir("src/features") then
		for _, id in fs.readDir("src/features") do
			walk(`src/features/{id}/server`, serverFiles)
		end
	end
	for _, path in serverFiles do
		for a in string.gmatch(read(path), 'Dev%.register%("([%w_]+)"') do
			devActions[a] = true
		end
	end
	check(T .. "found the core's Dev actions (coins, save)", devActions.coins and devActions.save)
	-- every window: the core's (Core/UI/Windows) and every manifest's
	local windows = {}
	local coreBlock = string.match(read("src/client/Core/UI/Windows.luau"), "local core[^\n]*= (%b{})") or ""
	for id in string.gmatch(coreBlock, "\n%s*([%w_]+)%s*=") do
		windows[id] = true
	end
	local manifests = Gen.manifests(".")
	for _, m in manifests do
		for id in m.windows or {} do
			windows[id] = true
		end
	end
	check(T .. "found the core's windows (settings, shop)", windows.settings and windows.shop)
	local saveTemplate = Save.template(Save.fragments(shared.Features))

	-- TODO(agent): what captions may claim, computed from the REAL configs (never typed in by
	-- hand), e.g. local Pets = Loader.require(shared.Features.pets.PetConfig); claims.pets = #Pets.list
	-- A caption "20 PETS" then needs claims = { { "pets", 20 } } and stays true only while the
	-- game has 20 pets.
	local claims = {}

	local facts = { devActions = devActions, windows = windows, save = saveTemplate, claims = claims }

	---------------------------------------------------------------- the shot list
	local problems = M.validate(Shots, facts)
	for _, p in problems do
		check(T .. "shot list: " .. p, false)
	end
	check(T .. `the shot list is valid ({#Shots.list} shots, {#problems} problems)`, #problems == 0)
	check(T .. "at least one shot", #Shots.list >= 1)
	if not Shots.draft then
		check(T .. "12-20 shots (the final list)", #Shots.list >= 12 and #Shots.list <= 20, #Shots.list)
	end
	check(T .. "the seeds are numbers (settings seed, worldSeed)", type(Shots.SEED) == "number" and type(Shots.WORLD_SEED) == "number")

	-- the prelude: real, silent levers
	local steps = table.clone(M.STEPS)
	for k in Shots.customSteps or {} do
		steps[k] = true
	end
	local loud = table.clone(M.LOUD)
	for k, v in Shots.loud or {} do
		loud[k] = v
	end
	for _, st in Shots.PRELUDE do
		check(T .. `the prelude's {tostring(st[1])} step is a known step`, steps[st[1]] == true)
		if st[1] == "dev" then
			check(T .. `the prelude's {tostring(st[2])} is a Dev action of this game`, devActions[st[2]] == true)
			check(T .. `the prelude's {tostring(st[2])} is silent`, loud[st[2]] == nil, loud[st[2]])
			check(T .. `the prelude's {tostring(st[2])} isn't Robux-only`, not M.ROBUX_ACTIONS[st[2]] and not (Shots.robuxActions or {})[st[2]])
		end
	end
	-- the game's own steps are implemented (server/TrailerSteps)
	local stepsSrc = read(dir .. "/server/TrailerSteps.luau")
	for k in Shots.customSteps or {} do
		check(T .. `custom step {k} has an implementation in server/TrailerSteps`,
			string.find(stepsSrc, "\n%s*" .. k .. "%s*=%s*function") ~= nil or string.find(stepsSrc, "TrailerSteps%." .. k .. "%s*=") ~= nil
				or string.find(stepsSrc, "function TrailerSteps%." .. k .. "%(") ~= nil)
	end

	---------------------------------------------------------------- the validator catches bad shots
	local function base()
		return {
			id = "S01", name = "Test", section = "hook", dur = Shots.DROP_AT, caption = "A TEST", claims = {},
			ui = "clean", subject = "player", focus = 0.5, short = true, setup = {}, beats = {},
			pilot = { { t = -1, gas = 1, steer = 0 } },
			cam = { kind = "dolly", from = { -20, 5, 8 }, to = { -18, 4, -8 }, look = { 0, 2, -6 } },
		}
	end
	local function list(shot)
		local l = table.clone(Shots)
		l.list = { shot }
		l.draft = true
		return l
	end
	local function says(shot, f, part)
		local ps = M.validate(list(shot), f or facts)
		for _, p in ps do
			if string.find(p, part, 1, true) then
				return true
			end
		end
		return false, table.concat(ps, " | ")
	end
	local function with(fn)
		local s = base()
		fn(s)
		return s
	end
	local okBase, whyBase = M.validate(list(base()), facts)
	check(T .. "the validator's test shot is itself valid", #okBase == 0, table.concat(okBase, " | "))
	local _ = whyBase
	check(T .. "catches a caption number nothing backs", says(with(function(s)
		s.caption = "20 PETS"
	end), nil, "caption number 20 has no claim"))
	check(T .. "catches a claim the game doesn't back", says(with(function(s)
		s.caption = "20 PETS"
		s.claims = { { "pets", 20 } }
	end), { devActions = devActions, windows = windows, save = saveTemplate, claims = { pets = 12 } }, "the game has 12"))
	check(T .. "catches a claim of something the checks don't compute", says(with(function(s)
		s.claims = { { "worlds", 3 } }
	end), nil, "claim worlds: unknown"))
	check(T .. "catches a forbidden word (FREE ROBUX)", says(with(function(s)
		s.caption = "FREE ROBUX"
	end), nil, "caption says ROBUX"))
	check(T .. "catches a lowercase caption", says(with(function(s)
		s.caption = "Hello there"
	end), nil, "uppercase letters"))
	check(T .. "catches a Robux-only lever (buy)", says(with(function(s)
		s.setup = { { "dev", "buy", "x" } }
	end), nil, "buy is Robux-only"))
	check(T .. "catches a Robux window (shop)", says(with(function(s)
		s.ui = "full"
		s.setup = { { "open", "shop" } }
	end), nil, "sells Robux things"))
	check(T .. "catches a window in a shot without the HUD", says(with(function(s)
		s.setup = { { "open", "settings" } }
	end), nil, "only with ui = full"))
	check(T .. "catches a window the game doesn't have", says(with(function(s)
		s.ui = "full"
		s.setup = { { "open", "nowindow" } }
	end), nil, "no window nowindow"))
	check(T .. "catches a Dev action the game doesn't have", says(with(function(s)
		s.setup = { { "dev", "noSuchLever" } }
	end), nil, "no Dev action noSuchLever"))
	check(T .. "catches a loud lever in a setup (coins: a \"+N\" pop)", says(with(function(s)
		s.setup = { { "dev", "coins", 100 } }
	end), nil, "coins pops"))
	check(T .. "a loud lever is fine as a beat (the shot's action)", not says(with(function(s)
		s.beats = { { t = 0.5, "dev", "coins", 100 } }
	end), nil, "coins pops"))
	check(T .. "catches a save path the save doesn't have", says(with(function(s)
		s.setup = { { "save", "No.Such.Field", 1 } }
	end), nil, "no save field No.Such.Field"))
	check(T .. "catches a place step with nowhere to go", says(with(function(s)
		s.setup = { { "place", 5 } }
	end), nil, "setup 1: place"))
	check(T .. "catches an unknown step", says(with(function(s)
		s.setup = { { "teleportEverything" } }
	end), nil, "unknown step teleportEverything"))
	check(T .. "catches a camera inside the subject", says(with(function(s)
		s.cam = { kind = "orbit", r = 4, h = 2, a0 = 0, a1 = 90 }
	end), nil, "keep 18+"))
	check(T .. "catches a pilot lead-in longer than the slate allows", says(with(function(s)
		s.pilot = { { t = -5, gas = 1, steer = 0 } }
	end), nil, "lead-in at most"))
	check(T .. "catches the chase camera on a non-player subject", says(with(function(s)
		s.subject = "fight"
		s.cam = { kind = "chase" }
	end), nil, "chase camera"))
	check(T .. "catches a world shot with no anchor", says(with(function(s)
		s.subject = "world"
		s.cam = { kind = "orbit", r = 80, h = 30, a0 = 0, a1 = 30 }
	end), nil, "names its anchor"))
	check(T .. "catches a target shot with no target", says(with(function(s)
		s.subject = "target"
	end), nil, "names its target"))
	check(T .. "catches a steadyMax over the cap", says(with(function(s)
		s.steadyMax = 9
	end), nil, "steadyMax"))
	check(T .. "catches an S01 that isn't the drop's length", says(with(function(s)
		s.dur = 2.5
	end), nil, "S01 lasts"))
	check(T .. "catches a cut that overruns", (function()
		local l = table.clone(Shots)
		l.list = {}
		for i = 1, 16 do
			local s = base()
			s.id = string.format("S%02d", i)
			s.dur = if i == 1 then Shots.DROP_AT else 3
			s.short = true
			table.insert(l.list, s)
		end
		local ps = M.validate(l, facts)
		for _, p in ps do
			if has(p, "overrun") then
				return true
			end
		end
		return false
	end)())

	---------------------------------------------------------------- the maths
	check(T .. "ease: 0 -> 0, 1 -> 1, 0.5 -> 0.5", M.ease(0) == 0 and M.ease(1) == 1 and math.abs(M.ease(0.5) - 0.5) < 1e-9)
	local eye = M.camAt({ kind = "orbit", r = 10, h = 2, a0 = 0, a1 = 0 }, 0)
	check(T .. "an orbit at 0 deg sits behind the subject", math.abs(eye[1]) < 1e-9 and eye[2] == 2 and math.abs(eye[3] - 10) < 1e-9)
	eye = M.camAt({ kind = "orbit", r = 10, h = 2, a0 = 90, a1 = 90 }, 0)
	check(T .. "an orbit at 90 deg sits on the right", math.abs(eye[1] - 10) < 1e-9 and math.abs(eye[3]) < 1e-9)
	local e0 = M.camAt({ kind = "dolly", from = { 0, 0, 0 }, to = { 4, 0, 4 } }, 0.5)
	check(T .. "a dolly's middle is halfway", math.abs(e0[1] - 2) < 1e-9 and math.abs(e0[3] - 2) < 1e-9)
	check(T .. "the chase camera has no pose", M.camAt({ kind = "chase" }, 0.5) == nil)
	local pk = { { t = -1, gas = 1, steer = 0 }, { t = 0.5, gas = 1, steer = 0.8, jump = true } }
	check(T .. "pilot: idle before the first key", M.pilotAt(pk, -2).gas == 0)
	check(T .. "pilot: the lead-in key under the slate", M.pilotAt(pk, -0.5).gas == 1 and M.pilotAt(pk, -0.5).jump ~= true)
	check(T .. "pilot: the next key from its t", M.pilotAt(pk, 0.6).jump == true and M.pilotAt(pk, 0.6).steer == 0.8)
	check(T .. "music: held during a shot, in trailer mode, off only when neither", M.musicHeld(true, false) and M.musicHeld(false, true)
		and M.musicHeld(true, true) and not M.musicHeld(false, false))
	local w = M.windowsOf({ setup = { { "open", "settings" }, { "dev", "coins" } } })
	check(T .. "windowsOf: the shot's own windows, nothing else", w.settings == true and next(M.windowsOf({ setup = {} })) == nil)
	check(T .. "pathIn: a save path", M.pathIn({ A = { B = 1 } }, "A.B") and not M.pathIn({ A = {} }, "A.B"))

	-- slates: 8x8 rgb24 frames
	local function frame(fn)
		local bytes = {}
		for y = 0, 7 do
			for x = 0, 7 do
				local r, g, b = fn(x, y)
				table.insert(bytes, string.char(r, g, b))
			end
		end
		return table.concat(bytes)
	end
	local red = frame(function()
		return 255, 0, 0
	end)
	local grey = frame(function()
		return 90, 90, 90
	end)
	local windowed = frame(function(x, y)
		if x < 2 or x > 5 or y < 2 or y > 5 then
			return 40, 40, 40
		end
		return 250, 12, 8
	end)
	local corner = frame(function(x, y)
		if x < 3 and y < 3 then
			return 255, 0, 0
		end
		return 90, 90, 90
	end)
	local fire = frame(function(x, y)
		if x == 4 and y == 4 then
			return 255, 140, 0
		end
		return 255, 0, 0
	end)
	check(T .. "a full red frame is a slate", M.frameIsSlate(red, 1, 8, 8))
	check(T .. "a slate in an uncropped Studio window is a slate", M.frameIsSlate(windowed, 1, 8, 8))
	check(T .. "something red in a corner is not", not M.frameIsSlate(corner, 1, 8, 8))
	check(T .. "orange in the middle is not", not M.frameIsSlate(fire, 1, 8, 8))
	local mask = M.slateMask(grey .. red .. red .. grey, 8, 8)
	check(T .. "slateMask reads a raw stream frame by frame", #mask == 4 and mask[1] == false and mask[2] and mask[3] and mask[4] == false)
	local function seq(parts)
		local m = {}
		for _, p in parts do
			for _ = 1, p[2] do
				table.insert(m, p[1])
			end
		end
		return m
	end
	local s0, s1 = M.findShot(seq({ { false, 20 }, { true, 30 }, { false, 120 }, { true, 60 }, { false, 10 } }), 60)
	check(T .. "findShot: anything, red, the shot, red, anything", s0 == 51 and s1 == 171, `{s0} {s1}`)
	s0, s1 = M.findShot(seq({ { true, 20 }, { false, 40 }, { true, 2 }, { false, 40 }, { true, 20 } }), 60)
	check(T .. "findShot: a 2-frame red flash inside the shot is not the end", s0 == 21 and s1 == 103, `{s0} {s1}`)
	local none, why = M.findShot(seq({ { true, 20 }, { false, 40 } }), 60)
	check(T .. "findShot: no end slate = nothing", none == nil and why == "no end slate")
	none, why = M.findShot(seq({ { false, 40 } }), 60)
	check(T .. "findShot: no slate at all = nothing", none == nil and why == "no start slate")
	-- a reel: red, shot A, red (end), 6 unslated frames, red (start), shot B, red, anything
	local reel = M.findShots(seq({ { false, 30 }, { true, 60 }, { false, 120 }, { true, 60 }, { false, 6 }, { true, 90 }, { false, 150 }, { true, 60 }, { false, 30 } }), 60)
	check(T .. "findShots: a reel of two shots, the gap between slates ignored", #reel == 2 and reel[1][1] == 91 and reel[1][2] == 211 and reel[2][1] == 367 and reel[2][2] == 517,
		#reel > 0 and `{#reel}: {reel[1][1]}-{reel[1][2]}` or "0")

	-- the cuts
	local full, total = M.timeline(Shots, "Full")
	check(T .. "Full: 40 s", total == 40 and math.abs(full[#full].at + full[#full].dur - 40) < 1e-6)
	check(T .. "Full: S01 first, the next cut on the drop", full[1].id == Shots.list[1].id and math.abs(full[2].at - Shots.DROP_AT) < 1e-9)
	local titleAt = nil
	for i, it in full do
		if it.kind == "title" then
			titleAt = i
		end
	end
	check(T .. "Full: one title card, after the hook's shots", titleAt ~= nil and (full[titleAt + 1] == nil or full[titleAt + 1].section ~= "hook"))
	local short, sTotal = M.timeline(Shots, "Short")
	local hasTitle = false
	for _, it in short do
		hasTitle = hasTitle or it.kind == "title"
	end
	check(T .. "Short: 15 s, no title card, S01 first", sTotal == 15 and not hasTitle and short[1].id == Shots.list[1].id)
	check(T .. "Short: its end card has 1.5 s or more", short[#short].dur >= 1.5, short[#short].dur)

	---------------------------------------------------------------- the manifest and the server
	local man = Gen.loadManifest(dir .. "/feature.luau")
	local okButtons = true
	for i, s in Shots.list do
		local b = man.dev[i]
		local want = `Trailer {s.id}: {s.name}`
		if not (b and b.label == want and b.action == "trailerPlay" and b.value == s.id) then
			okButtons = false
			check(T .. `Dev button {i} is "{want}" (the manifest's dev, in the shot list's order)`, false, b and b.label)
		end
	end
	local rest = {}
	for i = #Shots.list + 1, #man.dev do
		table.insert(rest, man.dev[i].action)
	end
	check(T .. "one Dev button per shot, in order, then reel, stop, music back and the slate test", okButtons
		and table.concat(rest, ",") == "trailerReel,trailerStop,trailerMode,trailerSlate", table.concat(rest, ","))
	local server = read(dir .. "/server/TrailerService.luau")
	local allReg = true
	for _, b in man.dev do
		if not has(server, `Dev.register("{b.action}"`) then
			allReg = false
		end
	end
	check(T .. "every Dev button's action is registered by TrailerService", allReg)
	check(T .. "the manifest declares the Trailer event", man.remotes and table.find(man.remotes.events, "Trailer") ~= nil)
	check(T .. "the server refuses outside Studio", has(server, "if not RunService:IsStudio() then"))
	check(T .. 'the server refuses with Studio API access on ("Access")', has(server, 'st == "Access"'))
	check(T .. "the server refuses another place's shot", has(server, "shot.place ~= placeRole()"))
	check(T .. "the remote only listens to the player filming that shot", has(server, "msg.id ~= run.id"))
	check(T .. "the agent's triggers (Workspace TrailerPlay / TrailerReel) are Studio only", has(server, 'PLAY_ATTR = "TrailerPlay"')
		and has(server, 'REEL_ATTR = "TrailerReel"') and has(server, "if v == nil or not RunService:IsStudio() then"))
	check(T .. "the flag is set before the slate (the client holds from the first red frame)", (function()
		local a = string.find(server, "p:SetAttribute(Trailer.SHOT_ATTR, shot.id)", 1, true)
		local b = string.find(server, "local ok, err = pcall(play, p, run)", 1, true)
		return a ~= nil and b ~= nil and a < b
	end)())
	check(T .. "the slate is pure red", Shots.SLATE[1] == 255 and Shots.SLATE[2] == 0 and Shots.SLATE[3] == 0)
	local client = read(dir .. "/client/TrailerClient.luau")
	check(T .. "the client draws the slate from TrailerShots.SLATE over every UI", has(client, "TrailerShots.SLATE") and has(client, "DisplayOrder = 1000000"))
	check(T .. "the client waits for steady frames, capped by the shot's steadyMax", has(client, "STEADY_FRAMES") and has(client, "shot.steadyMax"))
	check(T .. "the client holds the App with the shot's windows and lifts it at the end", has(client, "appHold({ windows = TrailerMath.windowsOf(shot) })") and has(client, "appHold(nil)"))
	check(T .. "Backslash stops a shot", has(client, "Enum.KeyCode.BackSlash"))

	---------------------------------------------------------------- the trailer flag in the core
	local flag = read("src/shared/Core/Trailer.luau")
	local hint = "copy src/shared/Core/Trailer.luau and the App / Sounds hold from StudStart's template"
	check(T .. "the core has the trailer flag (Shared/Core/Trailer)", has(flag, 'SHOT_ATTR = "TrailerShot"') and has(flag, "function Trailer.active"), hint)
	check(T .. "the server sets the core's flag", has(server, "Trailer.SHOT_ATTR") and has(server, "Trailer.MODE_ATTR"))
	local app = read("src/client/Core/UI/App.luau")
	check(T .. "the core App honours the flag (toasts, pops, windows) and has App.hold", has(app, "function App.hold") and has(app, "Trailer.active(player)")
		and select(2, string.gsub(app, "if quiet%(%) then", "")) >= 3, hint)
	check(T .. "the core Sounds holds the music on the flag", has(read("src/client/Core/Sounds.luau"), "Trailer.musicHeld()"), hint)

	---------------------------------------------------------------- the HUD modes' names exist
	local allSrc = {}
	for _, path in walk("src", {}) do
		table.insert(allSrc, read(path))
	end
	local everything = table.concat(allSrc, "\n")
	local hudKit = read("src/shared/UI/StudKit/Blocks/HudShell.luau")
	check(T .. "the DEV toggle and the Shop nav names match StudKit's HudShell", has(hudKit, 'children["Toggle" .. key]') and has(hudKit, 'children["Nav" .. (item.id or i)]'))
	check(T .. "the core App's names (GameUI, Hud, the currency counter's id)", has(app, 'gui.Name = "GameUI"') and has(app, "Hud = e(HudShell.Block") and has(app, 'id = "currency"'))
	local missing = {}
	for _, group in { Shots.hud.chrome or {}, Shots.hud.never or {} } do
		for name in group do
			if not has(everything, `"{name}"`) then
				table.insert(missing, name)
			end
		end
	end
	check(T .. "every gui named in TrailerShots.hud still exists (by name)", #missing == 0, table.concat(missing, ", "))

	---------------------------------------------------------------- the assembler and the docs
	check(T .. "the assembler came along (tools/trailer/assemble.luau)", fs.isFile("tools/trailer/assemble.luau") and table.find(man.tools or {}, "tools/trailer/assemble.luau") ~= nil)
	local asm = read("tools/trailer/assemble.luau")
	check(T .. "the assembler reads this shot list and maths", has(asm, 'require("../../src/features/trailer/shared/TrailerShots")') and has(asm, 'require("../../src/features/trailer/shared/TrailerMath")'))
	check(T .. "the assembler gives drawtext an explicit fontfile", has(asm, "drawtext=fontfile="))
	local record = read(dir .. "/RECORD.md")
	check(T .. "RECORD.md has the agent's capture recipe (gdigrab, the attribute trigger)", has(record, "gdigrab") and has(record, "TrailerPlay") and has(record, "--reel"))
end
