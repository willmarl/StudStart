--[[
	The AFK Pit's Mini Games on the server (ported from DigPower's MinigameService; numbers in
	shared/MinigameConfig, rules in shared/MinigameMath, the client in client/). Server-
	authoritative: the client plays and reports a score; this checks the run and pays.

	  StartMinigame(gameId) -> { Ok, Reason?, Token }
	      called by the client on the run's first input ("Tap to start!": the run's clock and this
	      one start together); a known game; your save is loaded; you're alive and stand in the
	      AFK Pit (MinigameMath.atPit, with Server.PitMargin); at most one every MinStartGap
	      seconds. One run at a time: a new Start replaces the old run.
	  FinishMinigame(token, score) -> { Ok, Reason?, Score, Best, NewBest, Clamped, Lines,
	      Rewards, Rewarded, Capped, Left, Cap }  (Rewards: the list paid, data the client words
	      itself; Lines: the granted lines, in the player's language)
	      the run's token (once: a token is spent on its first Finish); MinigameMath.finish checks
	      the real time since Start (os.clock), clamps the score to the most the game's curves
	      allow in that time and rejects absurd ones. Then: a new best is saved (Minigames.Best)
	      and queued for the game's Top 10 (MinigameBoards), the run counts (Minigames.Runs, the
	      counter MinigameRuns), and while today's rewarded runs last (Config.DailyRewards, UTC
	      days) the run's tier pays (MinigameMath.reward through Core/Rewards, source "Minigame").
	  GetMinigames() -> { Ok, Best, Left, Cap, ResetAt }
	  GetMinigameTop(gameId) -> { Ok, Rows = { { Rank, UserId, Name, Score } }, You, Source, Hidden }
	  MinigameRig() -> { Ok, Reason? }
	      your avatar as an R15 rig (Players:CreateHumanoidModelFromDescription, server side: on a
	      client it isn't allowed) put in a disabled ScreenGui "MinigameRig" in YOUR PlayerGui,
	      which replicates to you alone, with every script removed; the games clone it into a
	      ViewportFrame. Once per player per session.

	The arcade: a StudKit WorldPad in the AFK Pit's arcade slot (AfkPitMath.layout), its sign and
	colour from MinigameSkin (text.arcade, text.arcadeSub, look.arcade); the client opens the
	window when you step on it.
	Attributes (Player): MinigameBest<Id>, MinigameLeft / MinigameCap, MinigameResetAt.
	Analytics: MinigameStart (game id), MinigameEnd (value = score; game id, score bucket,
	"reward" | "capped" | "none" | "rejected").
	Dev: minigamesGo (puts you on the arcade), minigamesCap (uses up today's rewarded runs),
	minigamesNewDay (today's cap back).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local WorldPad = require(Shared.UI.StudKit.Components.WorldPad)
local WorldText = require(Shared.UI.StudKit.Components.WorldText)
local Minigames = require(Shared.Features.minigames.MinigameConfig)
local MinigameMath = require(Shared.Features.minigames.MinigameMath)
local Skin = require(Shared.Features.minigames.MinigameSkin)
local AfkPitMath = require(Shared.Features.afkpit.AfkPitMath)

local MinigameBoards = require(script.Parent.MinigameBoards)

local MinigameService = {}

type Run = { Token: string, Game: string, StartedAt: number }

local Owner: any = nil -- ctx.Owner (Core/GameOwner: the user, or the owning group's owner), set in Start

local function ownerId(): number
	return if Owner then Owner.id() else 0
end

-- The owner never goes on the public boards (vault: Leaderboards). Studio (CreatorId 0) shows all.
local function offBoards(userId: number): boolean
	local owner = ownerId()
	return owner ~= 0 and userId == owner
end

-- The arcade pad in the AFK Pit's arcade slot.
local function buildArcade()
	local slot = AfkPitMath.layout().arcade
	local parent = workspace:FindFirstChild("AfkPit") or workspace
	local pad = WorldPad.new({
		parent = parent,
		name = "Arcade",
		cframe = CFrame.new(slot.center),
		size = slot.size,
		variant = Skin.look.arcade,
	})
	pad:SetAttribute("Minigames", true)
	WorldText.new({
		parent = pad,
		offset = Vector3.new(0, 5, 0),
		size = "station",
		title = Skin.text.arcade,
		style = Skin.look.arcade,
		sub = Skin.text.arcadeSub,
	})
	return pad
end

function MinigameService.Start(ctx: any)
	Owner = ctx.Owner
	local runs: { [Player]: Run } = {}
	local lastStart: { [Player]: number } = {}
	local rigAsked: { [Player]: boolean } = {}
	local board: any = nil

	local function share(player: Player)
		local d = ctx.Data.Get(player)
		if not d then
			return
		end
		local m = d.Minigames
		for _, g in Minigames.Games do
			player:SetAttribute(MinigameMath.Attribute(g.Id), m.Best[g.Id] or 0)
		end
		local now = os.time()
		player:SetAttribute(MinigameMath.LeftAttribute, MinigameMath.left(m, now))
		player:SetAttribute(MinigameMath.CapAttribute, Minigames.DailyRewards)
		player:SetAttribute(MinigameMath.ResetAttribute, MinigameMath.resetAt(now))
	end

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
			return nil
		end
		return root
	end

	local function start(player: Player, gameId: any)
		local g = MinigameMath.game(gameId)
		if not g then
			return { Ok = false, Reason = "Unknown game" }
		end
		if not ctx.Data.Get(player) then
			return { Ok = false, Reason = "Still loading" }
		end
		local now = os.clock()
		if now - (lastStart[player] or -math.huge) < Minigames.Server.MinStartGap then
			return { Ok = false, Reason = "Slow down a moment" }
		end
		local root = rootOf(player)
		if not root or not MinigameMath.atPit(root.Position, Minigames.Server.PitMargin) then
			return { Ok = false, Reason = "Go to the AFK Pit to play" }
		end
		lastStart[player] = now
		local run: Run = { Token = HttpService:GenerateGUID(false), Game = g.Id, StartedAt = now }
		runs[player] = run -- (one run at a time: this replaces any older one)
		ctx.Analytics.custom(player, "MinigameStart", 1, { `Game - {g.Id}` })
		return { Ok = true, Token = run.Token }
	end

	local function finish(player: Player, token: any, score: any)
		local run = runs[player]
		if type(token) ~= "string" or not run or run.Token ~= token then
			return { Ok = false, Reason = "No game running" }
		end
		runs[player] = nil -- (a token is spent on its first Finish)
		if not ctx.Data.Get(player) then
			return { Ok = false, Reason = "Still loading" }
		end
		local ok, result, clamped = MinigameMath.finish(run, os.clock(), score)
		if not ok then
			ctx.Analytics.custom(player, "MinigameEnd", 0, { `Game - {run.Game}`, "Score - 0", "Result - rejected" })
			return { Ok = false, Reason = if result == "early" then "Too quick" elseif result == "expired" then "That run timed out" else "That score isn't possible" }
		end
		local now = os.time()
		local rewards = MinigameMath.reward(run.Game, result)
		local res = ctx.Data.Update(player, function(d)
			local m = d.Minigames
			local best = m.Best[run.Game] or 0
			local newBest = result > best
			if newBest then
				m.Best[run.Game] = result
				best = result
			end
			local rewarded = #rewards > 0 and MinigameMath.left(m, now) > 0
			MinigameMath.countRun(m, now, rewarded)
			d.Counters.MinigameRuns = (d.Counters.MinigameRuns or 0) + 1
			return { best = best, newBest = newBest, rewarded = rewarded, left = MinigameMath.left(m, now) }
		end)
		if not res then
			return { Ok = false, Reason = "Still loading" }
		end
		if res.newBest and board then
			board:Submit(player.UserId, run.Game, result, player.DisplayName) -- (written within seconds, coalesced)
		end
		local lines = {}
		if res.rewarded then
			local _, got = ctx.Rewards.grant(player, rewards, "Minigame", { txType = "Gameplay" })
			lines = got
		end
		share(player)
		ctx.Analytics.custom(player, "MinigameEnd", result, {
			`Game - {run.Game}`,
			`Score - {MinigameMath.bucket(result)}`,
			`Result - {if res.rewarded then "reward" elseif #rewards > 0 then "capped" else "none"}`,
		})
		return {
			Ok = true,
			Score = result,
			Best = res.best,
			NewBest = res.newBest,
			Clamped = clamped == true,
			Lines = lines,
			Rewards = if res.rewarded then rewards else {}, -- (data: the client makes the words)
			Rewarded = res.rewarded,
			Capped = #rewards > 0 and not res.rewarded,
			Left = res.left,
			Cap = Minigames.DailyRewards,
		}
	end

	local function getTop(player: Player, gameId: any)
		local g = MinigameMath.game(gameId)
		if not g then
			return { Ok = false, Reason = "Unknown game" }
		end
		local d = ctx.Data.Get(player)
		local rows, source = {}, "none"
		if board then
			rows, source = board:Top(g.Id)
		end
		return { Ok = true, Rows = rows, Source = source, You = d and d.Minigames.Best[g.Id] or 0, Hidden = offBoards(player.UserId) }
	end

	-- Your avatar as a rig, in your PlayerGui only (see the header).
	local function buildRig(player: Player)
		if rigAsked[player] then
			local existing = player:FindFirstChildOfClass("PlayerGui") and player.PlayerGui:FindFirstChild("MinigameRig")
			return { Ok = existing ~= nil, Reason = if existing then nil else "Not ready" }
		end
		rigAsked[player] = true
		local ok, rig = pcall(function()
			local desc = Players:GetHumanoidDescriptionFromUserId(math.max(1, player.UserId))
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		local gui = player:FindFirstChildOfClass("PlayerGui")
		if not ok or not rig or not gui or player.Parent ~= Players then
			if rig and typeof(rig) == "Instance" then
				rig:Destroy()
			end
			return { Ok = false, Reason = "No avatar" }
		end
		for _, d in rig:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ModuleScript") then
				d:Destroy()
			end
		end
		rig.Name = "Avatar"
		local holder = Instance.new("ScreenGui")
		holder.Name = "MinigameRig"
		holder.Enabled = false
		holder.ResetOnSpawn = false
		rig.Parent = holder
		holder.Parent = gui
		return { Ok = true }
	end

	ctx.Remotes.Function("StartMinigame").OnServerInvoke = start
	ctx.Remotes.Function("FinishMinigame").OnServerInvoke = finish
	ctx.Remotes.Function("GetMinigameTop").OnServerInvoke = getTop
	ctx.Remotes.Function("MinigameRig").OnServerInvoke = buildRig
	ctx.Remotes.Function("GetMinigames").OnServerInvoke = function(player: Player)
		local d = ctx.Data.Get(player)
		if not d then
			return { Ok = false, Reason = "Still loading" }
		end
		share(player) -- (a new UTC day: the cap is back)
		local now = os.time()
		return { Ok = true, Best = table.clone(d.Minigames.Best), Left = MinigameMath.left(d.Minigames, now), Cap = Minigames.DailyRewards, ResetAt = MinigameMath.resetAt(now) }
	end

	board = MinigameBoards.new({
		games = Minigames.Games,
		cfg = Minigames.Board,
		open = function(name: string)
			return DataStoreService:GetOrderedDataStore(name)
		end,
		studio = RunService:IsStudio(), -- (only Studio may fall back to this server's bests)
		offBoards = offBoards,
		names = function(ids: { number })
			local out = {}
			for _, info in UserService:GetUserInfosByUserIdsAsync(ids) do
				out[info.Id] = info.DisplayName
			end
			return out
		end,
		clock = os.clock,
		warn = warn,
	})

	ctx.Data.OnLoaded(function(player)
		share(player)
		if board then
			board:Visit(player.UserId) -- (the owner: their old entries off the boards)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player], lastStart[player], rigAsked[player] = nil, nil, nil
		if board then
			pcall(board.Flush, board, player.UserId) -- (a best queued seconds ago still gets written)
		end
	end)
	game:BindToClose(function()
		if board then
			pcall(board.Flush, board) -- (anything due)
			for _, player in Players:GetPlayers() do
				pcall(board.Flush, board, player.UserId)
			end
		end
	end)
	task.spawn(function()
		board:Refresh() -- (a new server reads the top 10s at once)
		while true do
			task.wait(1)
			local ok, err = pcall(board.Step, board)
			if not ok then
				warn(`MinigameService: board step failed: {err}`)
			end
		end
	end)

	-- the arcade (after the afkpit feature built the pit: `needs` starts it first)
	task.defer(buildArcade)

	ctx.Dev.register("minigamesGo", function(player)
		local root = rootOf(player)
		if not root then
			return { Ok = false, Reason = "No character" }
		end
		local slot = AfkPitMath.layout().arcade
		player.Character:PivotTo(CFrame.new(slot.center + Vector3.new(0, 3.5, 0)))
		return { Ok = true }
	end)
	-- a whole run through the real Start / Finish (value = "SpikeDash:60"): the run is aged 30 s so
	-- the clamp allows the score (the smoke test; a remote's handler can't be called server side)
	ctx.Dev.register("minigamesRun", function(player, value)
		local id, score = string.match(tostring(value), "^(%a+):(%d+)$")
		local r = start(player, id or "SpikeDash")
		if not r.Ok then
			return r
		end
		runs[player].StartedAt -= 30
		local f = finish(player, r.Token, tonumber(score) or 60)
		f.Token = r.Token
		return f
	end)
	ctx.Dev.register("minigamesFinish", function(player, token)
		return finish(player, token, 1)
	end)
	ctx.Dev.register("minigamesCap", function(player)
		ctx.Data.Update(player, function(d)
			local now = os.time()
			d.Minigames.Day = now // 86400
			d.Minigames.DayRuns = Minigames.DailyRewards
		end)
		share(player)
		return { Ok = true }
	end)
	ctx.Dev.register("minigamesNewDay", function(player)
		ctx.Data.Update(player, function(d)
			d.Minigames.Day, d.Minigames.DayRuns = 0, 0
		end)
		share(player)
		return { Ok = true }
	end)
end

return MinigameService
