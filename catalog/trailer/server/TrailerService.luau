--[[
	The trailer director, server side (the vault's Launch/Trailer.md "The director"). One Dev
	action films one shot of shared/TrailerShots:

	  trailerPlay(id)  the client goes pure red; PRELUDE + the shot's setup run through the game's
	                   own Dev levers (the same buttons as the Dev panel: real server code, real
	                   gameplay); after `settle` the client rolls the camera (it waits for steady
	                   frames under the slate first) and says "rolled"; the beats fire on their
	                   times; the client ends on a 1 s red end slate and says "done"
	  trailerReel(ids) several shots back to back, one recording ("S01,S02" or "all")
	  trailerStop      ends the running shot or reel (Backslash on the client too)
	  trailerSlate     a 2 s red slate (frame the capture on it)
	  trailerMode      trailer mode on / off (value true / false; nil toggles): the music
	  trailerCheck     (smoke, agents) this place's shots, the save store's state, the running shot

	Agent recording (no Dev panel, no clicks; client/RECORD.md has the recipe): from Studio's
	execute_luau (Server, while Playing) set the Workspace attribute TrailerPlay = "S03" or
	TrailerReel = "all" inside a task.spawn; the director films for the first player and clears
	the attribute. Progress: the player's TrailerLast ("S03 ok" | "S03 failed: why") and
	TrailerReelLeft (shots still to film).

	Deterministic and silent:
	  - every shot starts from TrailerShots.PRELUDE (the same baseline whatever ran before)
	  - the `currency` and `save` steps WRITE the save: no "+N" pop, no toast, not "earned"
	  - while the trailer flag is set (Shared.Core.Trailer: the player's TrailerShot attribute)
	    the core App drops toasts and "+N" pops and opens only the shot's windows; every feature's
	    own pop-up checks the same flag
	  - trailer mode (TrailerMode) turns on with the first shot or the slate test and stays on
	    between shots: the music is off (SFX stay) until "Trailer: music back"

	Studio only, and only with Studio API access OFF: a shot rewrites the save, so a store with
	real access ("Access") is refused. A multi-place game films each shot in its own place.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrailerShots = require(Shared.Features.trailer.TrailerShots)
local Trailer = require(Shared.Core.Trailer)
local Game = require(Shared.Config.Game)
local TrailerSteps = require(script.Parent:WaitForChild("TrailerSteps"))

local TrailerService = {}

local ROLL_WAIT = 12 -- s for the client to say "rolled" (steady frames + streaming)
local REEL_GAP = 0.3 -- s between two shots of a reel (the end slate stays up through it)
TrailerService.REMOTE = "Trailer"
-- the Workspace attributes an agent sets to film without the Dev panel
TrailerService.PLAY_ATTR = "TrailerPlay"
TrailerService.REEL_ATTR = "TrailerReel"

local function placeRole(): string
	local r = Workspace:GetAttribute("PlaceRole")
	return if type(r) == "string" and r ~= "" then r else "main"
end
TrailerService.placeRole = placeRole

-- ProfileStore's DataStore state ("Access" = Studio API access is ON, or a live server)
local function storeState(): string
	local server = script:FindFirstAncestor("Server")
	local vendor = server and server:FindFirstChild("Vendor")
	local mod = vendor and vendor:FindFirstChild("ProfileStore")
	if not mod then
		return "unknown"
	end
	local ok, PS = pcall(require, mod)
	if not ok or type(PS) ~= "table" then
		return "unknown"
	end
	return tostring(PS.DataStoreState)
end
TrailerService.storeState = storeState

function TrailerService.refusal(shot: any?): string?
	if not RunService:IsStudio() then
		return "The trailer records in Studio only"
	end
	local st = storeState()
	if st == "Access" then
		return "Turn Studio API access OFF first (a shot rewrites the save)"
	end
	if st == "NotReady" then
		return "The save store isn't ready yet: try again in a second"
	end
	if shot and shot.place ~= nil and shot.place ~= placeRole() then
		return `{shot.id} records in the {shot.place} place`
	end
	return nil
end

-- the shot ids of a reel value: "all" (this place's shots) or "S01,S03"
function TrailerService.reelIds(value: any): ({ string }?, string?)
	if value == nil or value == "all" or value == true then
		local ids = {}
		for _, s in TrailerShots.forPlace(placeRole()) do
			table.insert(ids, s.id)
		end
		return ids, nil
	end
	local ids = {}
	for id in string.gmatch(tostring(value), "[^,%s]+") do
		if not TrailerShots.byId[id] then
			return nil, `No shot {id}`
		end
		table.insert(ids, id)
	end
	if #ids == 0 then
		return nil, "No shots named"
	end
	return ids, nil
end

function TrailerService.Start(ctx: any)
	local Dev = ctx.Dev
	local remote = ctx.Remotes.Event(TrailerService.REMOTE)
	local runs: { [Player]: any } = {}
	local reels: { [Player]: any } = {}

	local function send(p: Player, msg: any)
		remote:FireClient(p, msg)
	end

	local function warnStep(run: any, what: string)
		table.insert(run.fails, what)
		warn(`[trailer] {run.id}: {what}`)
	end

	local function dev(p: Player, run: any, action: string, value: any, quiet: boolean?): any
		local res = Dev.run(p, action, value)
		if type(res) == "table" then
			if res.Ok == false and not quiet then
				warnStep(run, `{action} {tostring(value)}: {tostring(res.Reason or "failed")}`)
			end
			if type(res.Ids) == "table" then
				for _, id in res.Ids do
					table.insert(run.spawned, id)
				end
			elseif res.Id ~= nil then
				table.insert(run.spawned, res.Id)
			end
		end
		return res
	end

	local function live(p: Player, run: any): boolean
		return runs[p] == run and p.Parent ~= nil
	end

	-- a dotted save path written as v (the `save` step): nothing else runs, no events
	local function writePath(d: any, path: string, v: any): boolean
		local node = d
		local parts = string.split(path, ".")
		for i = 1, #parts - 1 do
			node = node[parts[i]]
			if type(node) ~= "table" then
				return false
			end
		end
		node[parts[#parts]] = if type(v) == "table" then table.clone(v) else v
		return true
	end

	-- a place by name or point: "spawn" (the first SpawnLocation), a TrailerAnchor name, or
	-- { x, y, z, yawDegrees? } -> CFrame?
	local function placeOf(v: any): CFrame?
		if type(v) == "table" and type(v[1]) == "number" then
			return CFrame.new(v[1], v[2], v[3]) * CFrame.Angles(0, math.rad(tonumber(v[4]) or 0), 0)
		end
		for _, d in Workspace:GetDescendants() do
			if (v == "spawn" and d:IsA("SpawnLocation")) or ((d:IsA("Model") or d:IsA("BasePart")) and d:GetAttribute("TrailerAnchor") == v) then
				local cf = (d :: any):GetPivot()
				local up = if d:IsA("BasePart") then (d :: BasePart).Size.Y / 2 else 0
				return cf + Vector3.new(0, up, 0)
			end
		end
		return nil
	end

	local function step(p: Player, run: any, st: any)
		local kind = st[1]
		if kind == "dev" then
			dev(p, run, st[2], st[3])
		elseif kind == "currency" then
			-- the balance IS n: written, so no "+N" pop and nothing counts it as earned
			local ok = ctx.Data.Update(p, function(d)
				d[Game.currency.key] = math.max(0, math.floor(tonumber(st[2]) or 0))
				return true
			end)
			if not ok then
				warnStep(run, "currency: the save isn't loaded")
			end
		elseif kind == "save" then
			local path = tostring(st[2])
			local ok = ctx.Data.Update(p, function(d)
				return writePath(d, path, st[3])
			end)
			if not ok then
				warnStep(run, `save {path}: no such field (or the save isn't loaded)`)
			end
		elseif kind == "place" then
			-- the player stands there, still (every take starts from the same spot)
			local cf = placeOf(st[2])
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not cf then
				warnStep(run, `place {tostring(st[2])}: no such place`)
			elseif not (char and root and root:IsA("BasePart")) then
				warnStep(run, "place: no character")
			else
				local h = char:FindFirstChildOfClass("Humanoid")
				local lift = if h then h.HipHeight + root.Size.Y / 2 else 3
				char:PivotTo(cf + Vector3.new(0, lift + 0.1, 0))
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
		elseif kind == "open" then
			send(p, { kind = "open", id = run.id, window = st[2] })
		elseif kind == "wait" then
			task.wait(math.clamp(tonumber(st[2]) or 0.5, 0, 3))
		elseif type(TrailerSteps[kind]) == "function" then
			TrailerSteps[kind]({
				ctx = ctx,
				run = run,
				dev = function(action: string, value: any, quiet: boolean?)
					return dev(p, run, action, value, quiet)
				end,
				warn = function(text: string)
					warnStep(run, text)
				end,
			}, p, st)
		else
			warnStep(run, `unknown step {tostring(kind)} (server/TrailerSteps has none)`)
		end
	end

	-- where the camera looks: what the setup spawned (ids), the target's tag, the world anchor
	local function anchors(run: any): any
		local shot = run.shot
		local out: any = { spawned = table.clone(run.spawned), target = shot.target }
		local a = shot.anchor
		if type(a) == "table" then
			out.point = Vector3.new(a[1], a[2], a[3])
			out.yaw = math.rad(tonumber(a[4]) or 0)
		elseif type(a) == "string" then
			for _, d in Workspace:GetDescendants() do
				if (d:IsA("Model") or d:IsA("BasePart")) and d:GetAttribute("TrailerAnchor") == a then
					local cf = (d :: any):GetPivot()
					local look = cf.LookVector
					out.point = cf.Position
					out.yaw = math.atan2(-look.X, -look.Z)
					break
				end
			end
			if not out.point then
				warnStep(run, `anchor: nothing tagged TrailerAnchor = "{a}"`)
			end
		end
		return out
	end

	local function finish(p: Player, run: any, why: string?)
		if runs[p] ~= run then
			return
		end
		runs[p] = nil
		if p.Parent then
			p:SetAttribute(Trailer.SHOT_ATTR, nil)
			local tag = if why then `{run.id} failed: {why}` else `{run.id} ok`
			if #run.fails > 0 then
				tag ..= ` ({#run.fails} setup warnings)`
			end
			p:SetAttribute("TrailerLast", tag)
			if why then
				send(p, { kind = "stop", id = run.id })
			end
		end
		print(`[trailer] {run.id} {if why then "failed: " .. why else "done"}{if #run.fails > 0 then ` ({#run.fails} warnings: {table.concat(run.fails, "; ")})` else ""}`)
	end

	local function play(p: Player, run: any)
		local shot = run.shot
		-- (holdEnd: a reel's shot keeps its end slate up until the next shot's start slate)
		send(p, { kind = "slate", id = run.id, holdEnd = run.holdEnd == true })
		task.wait(0.3) -- (the slate is on screen before anything moves)
		local steps = {}
		for _, st in TrailerShots.PRELUDE do
			table.insert(steps, st)
		end
		for _, st in shot.setup or {} do
			table.insert(steps, st)
		end
		for _, st in steps do
			if not live(p, run) then
				return
			end
			local ok, err = pcall(step, p, run, st)
			if not ok then
				warnStep(run, `{tostring(st[1])} {tostring(st[2])}: {err}`)
			end
		end
		if not live(p, run) then
			return
		end
		task.wait(shot.settle or TrailerShots.SETTLE)
		local a = anchors(run)
		if a.point then
			-- (StreamingEnabled: the far scenery round the anchor arrives before the roll)
			pcall(function()
				p:RequestStreamAroundAsync(a.point, 5)
			end)
		end
		if not live(p, run) then
			return
		end
		send(p, { kind = "roll", id = run.id, anchors = a })
		local t0 = os.clock()
		while not run.rolledAt and os.clock() - t0 < ROLL_WAIT and live(p, run) do
			task.wait(0.05)
		end
		if not live(p, run) then
			return
		end
		if not run.rolledAt then
			finish(p, run, "the client never rolled")
			return
		end
		for _, b in shot.beats or {} do
			task.delay(math.max(0, b.t), function()
				if live(p, run) then
					local ok, err = pcall(dev, p, run, b[2], b[3])
					if not ok then
						warnStep(run, `beat {tostring(b[2])}: {err}`)
					end
				end
			end)
		end
		local limit = shot.dur + TrailerShots.TAIL + TrailerShots.END_SLATE + 8
		t0 = os.clock()
		while not run.doneAt and os.clock() - t0 < limit and live(p, run) do
			task.wait(0.1)
		end
		if live(p, run) then
			finish(p, run, if run.doneAt then nil else "the client never finished")
		end
	end

	-- starts one shot (the Dev button, the attribute, a reel): { Ok, Reason?, Shot? }
	local function start(p: Player, id: any, holdEnd: boolean?): any
		local shot = TrailerShots.byId[tostring(id)]
		if not shot then
			return { Ok = false, Reason = `No shot {tostring(id)}` }
		end
		local why = TrailerService.refusal(shot)
		if why then
			return { Ok = false, Reason = why }
		end
		if runs[p] then
			return { Ok = false, Reason = `{runs[p].id} is still running (Trailer: stop the shot)` }
		end
		local run = { id = shot.id, shot = shot, spawned = {}, fails = {}, startedAt = os.clock(), holdEnd = holdEnd }
		runs[p] = run
		-- (both before the slate: the client holds the music, toasts and windows from the first
		-- red frame; every feature's own pop-up reads the same flag)
		p:SetAttribute(Trailer.MODE_ATTR, true)
		p:SetAttribute(Trailer.SHOT_ATTR, shot.id)
		p:SetAttribute("TrailerLast", nil)
		task.spawn(function()
			local ok, err = pcall(play, p, run)
			if not ok then
				finish(p, run, tostring(err))
			end
		end)
		return { Ok = true, Shot = shot.id }
	end

	-- a reel: the shots back to back, the slate kept up between them (one recording, cut by
	-- the assembler's --reel)
	local function reel(p: Player, ids: { string }): any
		for _, id in ids do
			local why = TrailerService.refusal(TrailerShots.byId[id])
			if why then
				return { Ok = false, Reason = `{id}: {why}` }
			end
		end
		if runs[p] or reels[p] then
			return { Ok = false, Reason = "A shot or reel is still running (Trailer: stop the shot)" }
		end
		local token = { ids = ids, results = {} }
		reels[p] = token
		p:SetAttribute("TrailerReelLeft", #ids)
		task.spawn(function()
			for i, id in ids do
				if reels[p] ~= token or not p.Parent then
					return
				end
				local r = start(p, id, i < #ids)
				if not r.Ok then
					table.insert(token.results, `{id} refused: {r.Reason}`)
				else
					while runs[p] ~= nil and runs[p].id == id and reels[p] == token do
						task.wait(0.1)
					end
					table.insert(token.results, tostring(p:GetAttribute("TrailerLast")))
				end
				p:SetAttribute("TrailerReelLeft", #ids - i)
				if i < #ids and reels[p] == token then
					task.wait(REEL_GAP)
				end
			end
			-- (the last shot's end slate drops; a refused or stopped shot's held slate too)
			send(p, { kind = "stop" })
			if reels[p] == token then
				reels[p] = nil
				p:SetAttribute("TrailerReelLeft", nil)
				p:SetAttribute("TrailerReelLast", table.concat(token.results, "; "))
				print(`[trailer] reel done: {table.concat(token.results, "; ")}`)
			end
		end)
		return { Ok = true, Shots = ids }
	end

	Dev.register("trailerPlay", function(p: Player, value: any)
		return start(p, value)
	end)

	Dev.register("trailerReel", function(p: Player, value: any)
		local ids, why = TrailerService.reelIds(value)
		if not ids then
			return { Ok = false, Reason = why }
		end
		return reel(p, ids)
	end)

	Dev.register("trailerStop", function(p: Player)
		local run = runs[p]
		reels[p] = nil
		p:SetAttribute("TrailerReelLeft", nil)
		if run then
			finish(p, run, "stopped")
		end
		send(p, { kind = "stop" })
		return { Ok = true, Stopped = run and run.id }
	end)

	Dev.register("trailerSlate", function(p: Player, value: any)
		-- (touches no save: any Studio session may frame its capture on it)
		if not RunService:IsStudio() then
			return { Ok = false, Reason = "The trailer records in Studio only" }
		end
		-- (framing the capture = recording: trailer mode on, the music off)
		p:SetAttribute(Trailer.MODE_ATTR, true)
		send(p, { kind = "slateTest", dur = math.clamp(tonumber(value) or 2, 0.5, 10) })
		return { Ok = true }
	end)

	-- trailer mode: on with the first shot or the slate test, off from the Dev panel ("Trailer:
	-- music back"); value true / false, nil toggles. A running shot keeps the music off anyway.
	Dev.register("trailerMode", function(p: Player, value: any)
		if not RunService:IsStudio() then
			return { Ok = false, Reason = "The trailer records in Studio only" }
		end
		local on = if type(value) == "boolean" then value else p:GetAttribute(Trailer.MODE_ATTR) ~= true
		p:SetAttribute(Trailer.MODE_ATTR, if on then true else nil)
		return { Ok = true, Mode = on }
	end)

	Dev.register("trailerCheck", function(p: Player)
		local ids = {}
		for _, s in TrailerShots.forPlace(placeRole()) do
			table.insert(ids, s.id)
		end
		local run = runs[p]
		return {
			Ok = true,
			Place = placeRole(),
			Shots = ids,
			Store = storeState(),
			Refusal = TrailerService.refusal(nil),
			Running = run and run.id,
			Reel = reels[p] ~= nil,
			Last = p:GetAttribute("TrailerLast"),
			Mode = p:GetAttribute(Trailer.MODE_ATTR) == true,
			-- (the world the takes are framed in: TrailerWorldSeed set in Edit before Play)
			WorldSeed = Trailer.pinnedSeed(),
		}
	end)

	remote.OnServerEvent:Connect(function(p: Player, msg: any)
		-- (a public endpoint: only the player filming that shot, only its own id)
		local run = runs[p]
		if type(msg) ~= "table" or not run or msg.id ~= run.id then
			return
		end
		if msg.kind == "rolled" and not run.rolledAt then
			run.rolledAt = os.clock()
		elseif msg.kind == "done" and run.rolledAt and not run.doneAt then
			run.doneAt = os.clock()
		elseif msg.kind == "stop" then
			reels[p] = nil
			finish(p, run, "stopped")
		end
	end)

	-- The agent's trigger: Workspace TrailerPlay = "S03" / TrailerReel = "all" films for the first
	-- player (Studio only; the attribute is cleared at once, the answer is in TrailerLast)
	local function trigger(attr: string, fn: (Player, any) -> any)
		Workspace:GetAttributeChangedSignal(attr):Connect(function()
			local v = Workspace:GetAttribute(attr)
			if v == nil or not RunService:IsStudio() then
				return
			end
			Workspace:SetAttribute(attr, nil)
			local p = Players:GetPlayers()[1]
			if not p then
				warn(`[trailer] {attr} {tostring(v)}: no player`)
				return
			end
			local res = fn(p, v)
			if type(res) == "table" and res.Ok == false then
				p:SetAttribute("TrailerLast", `{tostring(v)} refused: {tostring(res.Reason)}`)
				warn(`[trailer] {attr} {tostring(v)}: {tostring(res.Reason)}`)
			end
		end)
	end
	trigger(TrailerService.PLAY_ATTR, function(p, v)
		return Dev.run(p, "trailerPlay", v)
	end)
	trigger(TrailerService.REEL_ATTR, function(p, v)
		return Dev.run(p, "trailerReel", v)
	end)

	Players.PlayerRemoving:Connect(function(p)
		runs[p] = nil
		reels[p] = nil
	end)
end

return TrailerService
