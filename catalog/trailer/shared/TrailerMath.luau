--!strict
--[[
	The trailer director's pure maths (Lune-checked; the client, the server and the assembler
	share it). No Roblox services: vectors are { x, y, z } tables in a subject's frame
	(x = right, y = up, z = back: z > 0 is behind the subject).

	  TrailerMath.ease(t)                          smoothstep 0..1
	  TrailerMath.camAt(cam, u) -> eye, look       the move's eye and look offsets at u (0..1)
	  TrailerMath.minEyeDistance(cam)              the eye's closest pass to the subject's origin
	  TrailerMath.pilotAt(pilot, t) -> key         the input key in force at t (or the idle key)
	  TrailerMath.isRed(r, g, b)                   a slate pixel
	  TrailerMath.frameIsSlate(bytes, at, w, h)    a slate frame: its middle is pure red
	  TrailerMath.slateMask(bytes, w, h)           { boolean } per frame of a raw rgb24 stream
	  TrailerMath.findShot(mask, fps, minRun?)     -> startFrame, endFrame | nil, why: red, SHOT, red
	  TrailerMath.findShots(mask, fps, minRun?, minShot?)  every shot of a reel, in order
	  TrailerMath.timeline(Shots, cut)             the cut's items with their times
	  TrailerMath.numbers(caption)                 the integers a caption says
	  TrailerMath.windowsOf(shot)                  { [windowId] = true }: the only windows a shot
	                                               may show (its `open` steps)
	  TrailerMath.musicHeld(shotRunning, mode)     the music is off (a shot or trailer mode)
	  TrailerMath.validate(Shots, facts)           -> { problem strings } (checks + smoke)
]]

local TrailerMath = {}

type V3 = { number }

function TrailerMath.ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp3(a: V3, b: V3, t: number): V3
	return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
TrailerMath.lerp3 = lerp3

-- The camera move at u (0..1 of the shot): the eye and the look point, both offsets in the
-- subject's frame. "chase" has none (the game's own camera keeps running).
function TrailerMath.camAt(cam: any, u: number): (V3?, V3?)
	local k = TrailerMath.ease(u)
	local look: V3 = cam.look or { 0, 0, 0 }
	if cam.kind == "dolly" then
		return lerp3(cam.from, cam.to, k), look
	elseif cam.kind == "orbit" then
		local a = math.rad(cam.a0 + (cam.a1 - cam.a0) * k)
		return { math.sin(a) * cam.r, cam.h, math.cos(a) * cam.r }, look
	end
	return nil, nil
end

-- The eye's distance from the subject's origin over the move (the "keep the camera clear of
-- the subject" rule)
function TrailerMath.minEyeDistance(cam: any): number?
	if cam.kind ~= "dolly" and cam.kind ~= "orbit" then
		return nil
	end
	local best = math.huge
	for _, u in { 0, 0.25, 0.5, 0.75, 1 } do
		local eye = TrailerMath.camAt(cam, u)
		if eye then
			best = math.min(best, math.sqrt(eye[1] ^ 2 + eye[2] ^ 2 + eye[3] ^ 2))
		end
	end
	return best
end

local IDLE = table.freeze({ t = 0, gas = 0, steer = 0, jump = false })
TrailerMath.IDLE = IDLE

-- The pilot key in force at time t (keys sorted by t; before the first key: idle)
function TrailerMath.pilotAt(pilot: { any }?, t: number): any
	local cur = IDLE
	for _, k in pilot or {} do
		if k.t <= t then
			cur = k
		else
			break
		end
	end
	return cur
end

---------------------------------------------------------------- slates (the assembler's cuts)
-- A slate pixel: pure red after video compression (the slate is drawn (255, 0, 0))
function TrailerMath.isRed(r: number, g: number, b: number): boolean
	return r >= 190 and g <= 70 and b <= 70
end

-- One frame of a raw rgb24 stream (`bytes`, the frame's first byte at `at`, 1-based) is a slate
-- when its middle (the centre half each way) is red: a full-screen slate, or a slate in an
-- uncropped Studio window capture (Studio's own toolbars round it)
function TrailerMath.frameIsSlate(bytes: string, at: number, w: number, h: number): boolean
	local x0, x1 = math.floor(w / 4), math.ceil(w * 3 / 4) - 1
	local y0, y1 = math.floor(h / 4), math.ceil(h * 3 / 4) - 1
	for y = y0, y1 do
		for x = x0, x1 do
			local i = at + (y * w + x) * 3
			local r, g, b = string.byte(bytes, i, i + 2)
			if not (r and g and b) or not TrailerMath.isRed(r, g, b) then
				return false
			end
		end
	end
	return true
end

function TrailerMath.slateMask(bytes: string, w: number, h: number): { boolean }
	local size = w * h * 3
	local out = {}
	local at = 1
	while at + size - 1 <= #bytes do
		table.insert(out, TrailerMath.frameIsSlate(bytes, at, w, h))
		at += size
	end
	return out
end

-- The red runs at least `need` frames long: { { from, to } } (inclusive frame numbers). A run
-- shorter than that is noise (a red prop, a fire effect, a red flash), not a slate.
local function redRuns(mask: { boolean }, need: number): { { number } }
	local runs = {}
	local n = #mask
	local i = 1
	while i <= n do
		if mask[i] then
			local j = i
			while j + 1 <= n and mask[j + 1] do
				j += 1
			end
			if j - i + 1 >= need then
				table.insert(runs, { i, j })
			end
			i = j + 1
		else
			i += 1
		end
	end
	return runs
end

-- "anything, red, the shot, red, anything": the shot's first frame (after the first red run of
-- at least minRun frames) and its end (the frame the next red run starts, exclusive).
function TrailerMath.findShot(mask: { boolean }, fps: number, minRun: number?): (number?, any)
	local need = minRun or math.max(3, math.floor(fps * 0.1))
	local runs = redRuns(mask, need)
	if #runs == 0 then
		return nil, "no start slate"
	end
	local start = runs[1][2] + 1
	if start > #mask then
		return nil, "nothing after the start slate"
	end
	if #runs < 2 then
		return nil, "no end slate"
	end
	return start, runs[2][1]
end

-- A reel (one recording of several shots, the director's TrailerReel): every stretch between two
-- slates at least minShot frames long (default 0.5 s), in order: { { start, stop } } (stop
-- exclusive). The few unslated frames between one shot's end slate and the next shot's start
-- slate are shorter than that, so they are not shots.
function TrailerMath.findShots(mask: { boolean }, fps: number, minRun: number?, minShot: number?): { { number } }
	local need = minRun or math.max(3, math.floor(fps * 0.1))
	local long = minShot or math.floor(fps * 0.5)
	local runs = redRuns(mask, need)
	local out = {}
	for k = 1, #runs - 1 do
		local s0, s1 = runs[k][2] + 1, runs[k + 1][1]
		if s1 - s0 >= long then
			table.insert(out, { s0, s1 })
		end
	end
	return out
end

---------------------------------------------------------------- the cut
-- The cut's items in order: { kind = "shot" | "title" | "end", id?, at, dur, flash, section }.
-- cut = "Full" (40 s: every shot, the title card after the hook) | "Short" (15 s: the `short`
-- shots, no title card). The end card takes what is left.
function TrailerMath.timeline(Shots: any, cut: string): ({ any }, number)
	local total = if cut == "Short" then Shots.SHORT_SECONDS else Shots.FULL_SECONDS
	local items = {}
	local t = 0
	local lastSection = nil
	local hookDone = false
	for _, s in Shots.list do
		if cut == "Short" and not s.short then
			continue
		end
		if cut ~= "Short" and not hookDone and s.section ~= "hook" then
			table.insert(items, { kind = "title", at = t, dur = Shots.TITLE_SECONDS, flash = false, section = "hook" })
			t += Shots.TITLE_SECONDS
			hookDone = true
		end
		table.insert(items, {
			kind = "shot",
			id = s.id,
			at = t,
			dur = s.dur,
			-- a white flash at each section change (never on the very first shot)
			flash = lastSection ~= nil and s.section ~= lastSection,
			section = s.section,
			caption = s.caption,
		})
		lastSection = s.section
		t += s.dur
	end
	if cut ~= "Short" and not hookDone then
		-- (every shot is in the hook: the title card still follows it)
		table.insert(items, { kind = "title", at = t, dur = Shots.TITLE_SECONDS, flash = false, section = "hook" })
		t += Shots.TITLE_SECONDS
	end
	table.insert(items, { kind = "end", at = t, dur = total - t, flash = true, section = "end" })
	return items, total
end

---------------------------------------------------------------- captions
function TrailerMath.numbers(caption: string): { number }
	local out = {}
	for d in string.gmatch(caption, "%d+") do
		table.insert(out, tonumber(d) :: number)
	end
	return out
end

-- Words no caption may say (Roblox's advertising standards and the content rating): money and
-- Robux, paid luck and casino words, other games' names. A game adds its own (unbuilt or
-- post-launch features, PvP it doesn't have) in TrailerShots.forbidden.
TrailerMath.FORBIDDEN = {
	"ROBUX", "FREE", "R$", "CASINO", "GAMBLE", "JACKPOT", "BET", "LOTTERY",
	"MINECRAFT", "FORTNITE", "ADOPT ME", "BLOX FRUITS", "BROOKHAVEN",
}

---------------------------------------------------------------- the rules a shot keeps
TrailerMath.UI = { full = true, popups = true, clean = true }
-- player: the local character (or what TrailerSubjects.player() returns: a car, a mech)
-- fight: the player's frame, the look offset on the action ahead
-- target: the model or part tagged with the Workspace attribute TrailerTarget = shot.target
-- world: an anchor (shot.anchor: a name tagged TrailerAnchor, or { x, y, z, yaw })
TrailerMath.SUBJECTS = { player = true, fight = true, target = true, world = true }
-- the step kinds the director knows (a game adds its own: TrailerShots.customSteps + server/TrailerSteps)
TrailerMath.STEPS = { dev = true, open = true, wait = true, currency = true, save = true, place = true }
-- never in a shot: Robux UI and paid things (the honesty rule: nothing Robux-only on screen).
-- The core's and the catalog's levers; a game adds its own in TrailerShots.robuxActions.
TrailerMath.ROBUX_ACTIONS = {
	buy = true, paidRandom = true, spins = true, starterOffer = true, afkpitPasses = true,
}
TrailerMath.ROBUX_WINDOWS = { shop = true, starterpack = true }
-- never in a setup (a setup is silent and the same on every take): levers that fire a toast, a
-- reward popup or a "+N" on their own. A beat may use them (the shot's action); a setup writes
-- the save instead (the `currency` / `save` steps). A game adds its own in TrailerShots.loud.
TrailerMath.LOUD = {
	coins = "pops a \"+N\" (and counts as earned): use the currency step",
	counter = "counts as progress (quests): use the save step",
	questsFinish = "fires the quest-complete toast",
	helloWaves = "pays a reward with a toast",
	petsGive = "rolls random pets: a different save each take (give named ones through a lever of yours)",
	inventoryGive = "rolls random items: a different save each take",
}
-- The music is held off while a shot runs AND between shots while trailer mode is on. SFX stay on.
function TrailerMath.musicHeld(shotRunning: boolean, trailerMode: boolean): boolean
	return shotRunning == true or trailerMode == true
end
-- the eye stays this far from the subject's origin (studs; the vault: 18+ from the character)
TrailerMath.MIN_EYE = { player = 18, fight = 18, target = 18, world = 60 }
-- the pilot may start this long before the slate drops (moving on frame one)
TrailerMath.LEAD_MAX = 2
-- the steady-frame wait's default and its cap (s); a shot timed to an event sets less
TrailerMath.STEADY_MAX = 4

local CAPTION_CHARS = "^[A-Z0-9 %.,:!'%-]+$"
TrailerMath.CAPTION_MAX = 26

-- The windows a shot may show: its `open` steps'. Every other window (a timed offer, daily
-- rewards...) stays shut for the whole shot (the App's hold, client/TrailerClient).
function TrailerMath.windowsOf(shot: any): { [string]: boolean }
	local out = {}
	for _, st in (shot and shot.setup) or {} do
		if st[1] == "open" and type(st[2]) == "string" then
			out[st[2]] = true
		end
	end
	return out
end

-- a dotted save path ("Coins", "Counters.PlateSteps") exists in the save template
local function pathIn(save: any, path: any): boolean
	if type(save) ~= "table" or type(path) ~= "string" or path == "" then
		return false
	end
	local node = save
	for part in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" or node[part] == nil then
			return false
		end
		node = node[part]
	end
	return true
end
TrailerMath.pathIn = pathIn

local function merged(a: { [string]: any }, b: { [string]: any }?): { [string]: any }
	local out = table.clone(a)
	for k, v in b or {} do
		out[k] = v
	end
	return out
end

--[[
	facts (every field optional; the checks fill them from the real game):
	  devActions  { [action]: true }     the Dev actions the game registers (core + features)
	  windows     { [id]: true }         the client windows (core + manifests)
	  save        the save template       (the `save` step's paths must exist in it)
	  claims      { [kind]: value }       what captions may claim, computed from the real configs
]]
function TrailerMath.validate(Shots: any, facts: any): { string }
	facts = facts or {}
	local problems = {}
	local function bad(s: any, msg: string)
		table.insert(problems, `{if s then s.id else "list"}: {msg}`)
	end
	local steps = merged(TrailerMath.STEPS, Shots.customSteps)
	local robux = merged(TrailerMath.ROBUX_ACTIONS, Shots.robuxActions)
	local robuxWindows = merged(TrailerMath.ROBUX_WINDOWS, Shots.robuxWindows)
	local loud = merged(TrailerMath.LOUD, Shots.loud)
	local forbidden = table.clone(TrailerMath.FORBIDDEN)
	for _, w in Shots.forbidden or {} do
		table.insert(forbidden, w)
	end
	local claims = facts.claims or {}
	local devOk = function(action: any): boolean
		return facts.devActions == nil or facts.devActions[action] == true
	end
	local seen = {}
	local tail = Shots.TAIL or 0
	local sections = {}
	for _, sec in Shots.sections do
		sections[sec.id] = sec
	end

	local function devStep(s: any, where: string, action: any, value: any, inSetup: boolean)
		if type(action) ~= "string" then
			bad(s, `{where}: a dev step names its action`)
			return
		end
		if robux[action] then
			bad(s, `{where}: {action} is Robux-only`)
		end
		if inSetup and loud[action] then
			bad(s, `{where}: {action} {loud[action]}`)
		end
		if not devOk(action) then
			bad(s, `{where}: no Dev action {action} in this game`)
		end
	end

	for i, s in Shots.list do
		-- identity
		if type(s.id) ~= "string" or s.id ~= string.format("S%02d", i) then
			bad(s, `ids run S01, S02.. in order (#{i})`)
		end
		if seen[s.id] then
			bad(s, "duplicate id")
		end
		seen[s.id] = true
		if type(s.name) ~= "string" or #s.name == 0 or #s.name > 20 then
			bad(s, "a short name (1-20 chars)")
		end
		if not sections[s.section] or s.section == "end" then
			bad(s, `section {tostring(s.section)}`)
		end
		if s.place ~= nil and not (Shots.places and Shots.places[s.place]) then
			bad(s, `place {tostring(s.place)} (not in TrailerShots.places)`)
		end
		if type(s.dur) ~= "number" or s.dur < 1.2 or s.dur > 3 then
			bad(s, "dur 1.2-3 s (about 2 s a shot)")
		end
		if not TrailerMath.UI[s.ui] then
			bad(s, `ui {tostring(s.ui)} (full, popups or clean)`)
		end
		if not TrailerMath.SUBJECTS[s.subject] then
			bad(s, `subject {tostring(s.subject)} (player, fight, target or world)`)
		end
		if s.subject == "target" and (type(s.target) ~= "string" or s.target == "") then
			bad(s, "a target shot names its target (the TrailerTarget attribute's value)")
		end
		if s.subject == "world" then
			local a = s.anchor
			local okA = (type(a) == "string" and a ~= "")
				or (type(a) == "table" and type(a[1]) == "number" and type(a[2]) == "number" and type(a[3]) == "number")
			if not okA then
				bad(s, "a world shot names its anchor (a TrailerAnchor name, or { x, y, z, yaw? })")
			end
			if s.ui == "full" then
				bad(s, "a world shot is cinematic: ui clean or popups")
			end
		end
		if type(s.focus) ~= "number" or s.focus < 0 or s.focus > 1 then
			bad(s, "focus 0..1")
		end
		if s.settle ~= nil and (type(s.settle) ~= "number" or s.settle < 0 or s.settle > 10) then
			bad(s, "settle 0-10 s")
		end
		if s.steadyMax ~= nil and (type(s.steadyMax) ~= "number" or s.steadyMax < 0 or s.steadyMax > TrailerMath.STEADY_MAX) then
			bad(s, `steadyMax 0-{TrailerMath.STEADY_MAX} s`)
		end
		-- the caption: short, uppercase, every number backed, nothing unbuilt
		local cap = s.caption
		if type(cap) ~= "string" or #cap == 0 then
			bad(s, "a caption")
			cap = ""
		end
		if #cap > TrailerMath.CAPTION_MAX then
			bad(s, `caption over {TrailerMath.CAPTION_MAX} chars`)
		end
		if #cap > 0 and not string.match(cap, CAPTION_CHARS) then
			bad(s, "caption: uppercase letters, digits and . , : ! ' - only")
		end
		for _, w in forbidden do
			local pat = string.gsub(w, "[%-%$%.]", "%%%0")
			if string.find(" " .. cap .. " ", "[^%a]" .. pat .. "S?[^%a]") then
				bad(s, `caption says {w}`)
			end
		end
		local claimed = {}
		for _, c in s.claims or {} do
			local kind, value = c[1], c[2]
			if claims[kind] == nil then
				bad(s, `claim {tostring(kind)}: unknown (checks/trailer computes the claims from the configs)`)
			elseif claims[kind] ~= value then
				bad(s, `claim {kind} = {tostring(value)}, the game has {tostring(claims[kind])}`)
			end
			if type(value) == "number" then
				claimed[value] = true
			end
		end
		for _, n in TrailerMath.numbers(cap) do
			if not claimed[n] then
				bad(s, `caption number {n} has no claim`)
			end
		end
		-- setup
		for k, st in s.setup or {} do
			local kind = st[1]
			if not steps[kind] then
				bad(s, `setup {k}: unknown step {tostring(kind)}`)
				continue
			end
			if kind == "dev" then
				devStep(s, `setup {k}`, st[2], st[3], true)
			elseif kind == "open" then
				local w = st[2]
				if facts.windows and not facts.windows[w] then
					bad(s, `setup {k}: no window {tostring(w)}`)
				end
				if robuxWindows[w] then
					bad(s, `setup {k}: the {w} window sells Robux things`)
				end
				if s.ui ~= "full" then
					bad(s, `setup {k}: a window shows only with ui = full`)
				end
			elseif kind == "wait" then
				if type(st[2]) ~= "number" or st[2] <= 0 or st[2] > 3 then
					bad(s, `setup {k}: wait 0-3 s`)
				end
			elseif kind == "currency" then
				if type(st[2]) ~= "number" or st[2] < 0 or st[2] ~= math.floor(st[2]) then
					bad(s, `setup {k}: currency n (a whole number, 0 or more)`)
				elseif Shots.maxCurrency and st[2] > Shots.maxCurrency then
					bad(s, `setup {k}: currency {st[2]} over TrailerShots.maxCurrency {Shots.maxCurrency} (a plausible save)`)
				end
			elseif kind == "place" then
				local v = st[2]
				local okP = (type(v) == "string" and v ~= "")
					or (type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" and type(v[3]) == "number")
				if not okP then
					bad(s, `setup {k}: place "spawn", a TrailerAnchor name, or {"{"} x, y, z, yaw? {"}"}`)
				end
			elseif kind == "save" then
				if facts.save ~= nil and not pathIn(facts.save, st[2]) then
					bad(s, `setup {k}: no save field {tostring(st[2])}`)
				end
				if type(st[3]) == "function" or type(st[3]) == "nil" then
					bad(s, `setup {k}: save {tostring(st[2])} needs a plain value`)
				end
			end
		end
		-- beats
		for k, b in s.beats or {} do
			if type(b.t) ~= "number" or b.t < 0 or b.t > s.dur then
				bad(s, `beat {k}: t inside the shot`)
			end
			if b[1] ~= "dev" then
				bad(s, `beat {k}: beats are dev actions`)
			else
				devStep(s, `beat {k}`, b[2], b[3], false)
			end
		end
		-- the pilot (a key before 0 is the lead-in: moving when the slate drops)
		local lastT = -TrailerMath.LEAD_MAX
		for k, p in s.pilot or {} do
			if type(p.t) ~= "number" or p.t < lastT or p.t > s.dur + tail then
				bad(s, `pilot {k}: t in order, {-TrailerMath.LEAD_MAX} s lead-in at most, inside the shot`)
			end
			lastT = p.t or lastT
			if type(p.gas) ~= "number" or p.gas < 0 or p.gas > 1 or type(p.steer) ~= "number" or math.abs(p.steer) > 1 then
				bad(s, `pilot {k}: gas 0..1, steer -1..1`)
			end
		end
		-- the camera
		local cam = s.cam
		if type(cam) ~= "table" then
			bad(s, "a cam")
		elseif cam.kind == "dolly" then
			if type(cam.from) ~= "table" or type(cam.to) ~= "table" or #cam.from ~= 3 or #cam.to ~= 3 then
				bad(s, "a dolly has from and to { right, up, back }")
			end
		elseif cam.kind == "orbit" then
			if type(cam.r) ~= "number" or type(cam.h) ~= "number" or type(cam.a0) ~= "number" or type(cam.a1) ~= "number" then
				bad(s, "an orbit has r, h, a0, a1")
			end
		elseif cam.kind == "chase" then
			if s.subject ~= "player" then
				bad(s, "the chase camera (the game's own) follows the player (subject player)")
			end
		else
			bad(s, `cam kind {tostring(cam.kind)} (chase, dolly or orbit)`)
		end
		if type(cam) == "table" and (cam.kind == "dolly" or cam.kind == "orbit") then
			if cam.look ~= nil and (type(cam.look) ~= "table" or #cam.look ~= 3) then
				bad(s, "cam.look { right, up, back }")
			end
			local ok, d = pcall(TrailerMath.minEyeDistance, cam)
			local need = TrailerMath.MIN_EYE[s.subject] or 18
			if ok and d and d < need then
				bad(s, `the eye comes {math.floor(d)} studs from the {s.subject} (keep {need}+)`)
			end
			if cam.fov ~= nil and (type(cam.fov) ~= "number" or cam.fov < 30 or cam.fov > 90) then
				bad(s, "fov 30-90")
			end
		end
	end
	-- the 40 s and 15 s cuts
	local first = Shots.list[1]
	if not first or first.dur ~= Shots.DROP_AT or not first.short then
		bad(nil, `S01 lasts {Shots.DROP_AT} s and opens both cuts (the music's drop lands on its cut)`)
	end
	for _, cut in { "Full", "Short" } do
		local items, total = TrailerMath.timeline(Shots, cut)
		local endCard = items[#items]
		if endCard.dur < 1.5 then
			bad(nil, `{cut}: the shots overrun {total} s (end card {endCard.dur} s)`)
		end
		if cut == "Full" and not Shots.draft then
			-- every section fits its slot of the structure (a draft list skips this)
			local per = {}
			for _, it in items do
				per[it.section] = (per[it.section] or 0) + it.dur
			end
			for _, sec in Shots.sections do
				local want = sec.to - sec.from
				if math.abs((per[sec.id] or 0) - want) > 0.05 then
					bad(nil, `Full: {sec.id} runs {per[sec.id] or 0} s, its slot is {want} s`)
				end
			end
			local shots = 0
			for _, it in items do
				if it.kind == "shot" then
					shots += 1
				end
			end
			if shots < 12 or shots > 20 then
				bad(nil, `Full: {shots} shots (12-20)`)
			end
		end
	end
	return problems
end

return TrailerMath
