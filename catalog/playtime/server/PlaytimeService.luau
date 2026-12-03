--[[
	Playtime gifts' server (ported from DigPower's PlaytimeService + HarvestHex's GiftClock): the
	clock, the claims, the HUD attributes. Rules: shared/PlaytimeMath; rewards:
	shared/PlaytimeConfig; the window: client/PlaytimeWindow.

	The clock: every Config.tick seconds each loaded player's d.Gifts counts the time since their
	last tick (PlaytimeMath.advance: rolled at UTC midnight, at most Config.maxTick a tick), and
	the core counter d.Counters.PlaySeconds grows by the same (quests read it). Written straight
	into the live save table (Data.Get), not Data.Update: an Update pushes the whole save to the
	client every 5 s for nothing (the window asks GetPlaytime; the HUD reads attributes).
	ProfileStore saves the live table, so the count is kept. A gift that unlocks toasts
	"Playtime gift ready!" once (the tick that crosses it).

	Remotes (validated, one claim at a time, rate-limited):
	  GetPlaytime() -> { Ok, Seconds, Gifts = { { Index, Minutes, State, Rewards, UnlocksAt? } },
	                   ResetAt }   (UnlocksAt / ResetAt: GetServerTimeNow scale; data only: the
	                   window words the label and the reward lines in the player's language)
	  ClaimPlaytime(index) -> { Ok, Reason?, Code?, Index, Lines? }   the SERVER checks the index,
	                   the day and the saved seconds, and marks + pays in ONE Data.Update
	Attributes (Player): GiftsReady (the badge's count), GiftsLeft, GiftsDone (true hides the
	button until midnight), GiftsNextAt (server time the next gift unlocks if you keep playing).
	Analytics: PlaytimeClaim (value = the gift's index, "Minutes - N"); currency as source "Playtime".
	Dev: playtimeAdd (value = minutes played today), playtimeReset, playtimeClaim (value = index).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PlaytimeMath = require(Shared.Features.playtime.PlaytimeMath)
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)

local PlaytimeService = {}

local A = PlaytimeMath.ATTR
local GAP = { state = 0.25, claim = 0.4 } -- seconds between calls per player
local rng = Random.new()

function PlaytimeService.Start(ctx: any)
	local lastCall: { [Player]: { [string]: number } } = {}
	local busy: { [Player]: boolean } = {}
	local lastTick: { [Player]: number } = {}

	local function allowed(player: Player, what: string): boolean
		local t = os.clock()
		local mine = lastCall[player] or {}
		lastCall[player] = mine
		if t - (mine[what] or -math.huge) < GAP[what] then
			return false
		end
		mine[what] = t
		return true
	end

	-- The live save's Gifts, rolled to today (nil before the save is in).
	local function record(player: Player): any?
		local d = ctx.Data.Get(player)
		if not d or type(d.Gifts) ~= "table" then
			return nil
		end
		PlaytimeMath.roll(d.Gifts, os.time())
		return d.Gifts
	end

	-- The HUD's attributes (GiftsNextAt only moves when it really changed: an absolute time).
	local function share(player: Player)
		local p = record(player)
		if not p then
			return
		end
		local s = PlaytimeMath.summary(p, os.time())
		player:SetAttribute(A.ready, s.ready)
		player:SetAttribute(A.left, s.left)
		player:SetAttribute(A.done, s.done)
		local nextAt = if s.nextIn then math.floor(Workspace:GetServerTimeNow() + s.nextIn) else nil
		local shown = player:GetAttribute(A.nextAt)
		if nextAt == nil or type(shown) ~= "number" or math.abs(shown - nextAt) > 2 then
			player:SetAttribute(A.nextAt, nextAt)
		end
	end
	PlaytimeService.share = share

	local function tick(player: Player)
		local d = ctx.Data.Get(player)
		local p = d and d.Gifts
		if type(p) ~= "table" then
			return
		end
		local t = os.clock()
		local dt = t - (lastTick[player] or t)
		lastTick[player] = t
		local before, after = PlaytimeMath.advance(p, os.time(), dt)
		local added = math.max(0, after - before)
		if added > 0 then
			d.Counters.PlaySeconds = (d.Counters.PlaySeconds or 0) + added
		end
		for _, i in PlaytimeMath.crossed(before, after) do
			if not PlaytimeMath.isClaimed(p, i) then
				ctx.Notify.toast(player, PlaytimeMath.Notice, "success", "gift")
				break
			end
		end
		share(player)
	end

	function PlaytimeService.State(player: Player): any
		local p = record(player)
		if not p then
			return { Ok = false, Reason = PlaytimeMath.reasonText("loading") }
		end
		local now = os.time()
		local serverNow = Workspace:GetServerTimeNow()
		local list = {}
		for i, g in PlaytimeMath.Config.list do
			local state = PlaytimeMath.state(p, i)
			list[i] = {
				Index = i,
				Minutes = g.minutes,
				State = state,
				Rewards = g.rewards,
				UnlocksAt = if state == "locked" then serverNow + (g.minutes * 60 - p.Seconds) else nil,
			}
		end
		return {
			Ok = true,
			Seconds = p.Seconds,
			Gifts = list,
			ResetAt = serverNow + ((p.Day + 1) * PlaytimeMath.DAY - now),
		}
	end

	function PlaytimeService.Claim(player: Player, index: unknown): any
		if not PlaytimeMath.validIndex(index) then
			return { Ok = false, Reason = PlaytimeMath.reasonText("bad"), Code = "bad" }
		end
		local i = index :: number
		if busy[player] then
			return { Ok = false, Reason = PlaytimeMath.reasonText("busy"), Code = "busy", Index = i }
		end
		busy[player] = true
		local now = os.time()
		local gift = PlaytimeMath.Config.list[i]
		local res = ctx.Data.Update(player, function(d)
			local ok, reason = PlaytimeMath.claim(d.Gifts, i, now)
			if not ok then
				return { refused = reason }
			end
			local lines, gained = RewardMath.apply(d, gift.rewards, {
				now = now,
				player = player,
				rand = function()
					return rng:NextNumber()
				end,
			})
			return { lines = lines, gained = gained, balance = d[Game.currency.key] }
		end)
		busy[player] = nil
		share(player)
		if res == nil then
			return { Ok = false, Reason = PlaytimeMath.reasonText("loading"), Code = "loading", Index = i }
		elseif res.refused then
			return { Ok = false, Reason = PlaytimeMath.reasonText(res.refused), Code = res.refused, Index = i }
		end
		ctx.Analytics.custom(player, "PlaytimeClaim", i, { `Minutes - {gift.minutes}` })
		if res.gained > 0 then
			ctx.Analytics.source(player, res.gained, res.balance, "Playtime", "TimedReward")
			ctx.Notify.gain(player, res.gained)
		end
		return { Ok = true, Index = i, Lines = res.lines }
	end

	ctx.Remotes.Function("GetPlaytime").OnServerInvoke = function(player)
		if not allowed(player, "state") then
			return { Ok = false, Reason = PlaytimeMath.reasonText("busy"), Code = "busy" }
		end
		return PlaytimeService.State(player)
	end
	ctx.Remotes.Function("ClaimPlaytime").OnServerInvoke = function(player, index)
		if not allowed(player, "claim") then
			return { Ok = false, Reason = PlaytimeMath.reasonText("busy"), Code = "busy" }
		end
		return PlaytimeService.Claim(player, index)
	end

	-- Dev (the Dev panel; the command bar's DevHook): minutes played today / today from 0 / a claim
	ctx.Dev.register("playtimeAdd", function(player, value)
		local p = record(player)
		if not p then
			return { Ok = false, Reason = "Save not loaded" }
		end
		local before = p.Seconds
		p.Seconds = math.clamp(p.Seconds + (tonumber(value) or 5) * 60, 0, PlaytimeMath.DAY)
		if #PlaytimeMath.crossed(before, p.Seconds) > 0 then
			ctx.Notify.toast(player, PlaytimeMath.Notice, "success", "gift")
		end
		share(player)
		return { Ok = true, Seconds = p.Seconds }
	end)
	ctx.Dev.register("playtimeReset", function(player)
		local p = record(player)
		if not p then
			return { Ok = false, Reason = "Save not loaded" }
		end
		p.Seconds, p.Claimed = 0, {}
		share(player)
		return { Ok = true, Seconds = 0 }
	end)
	ctx.Dev.register("playtimeClaim", function(player, value)
		return PlaytimeService.Claim(player, tonumber(value) or 1)
	end)

	ctx.Data.OnLoaded(function(player)
		lastTick[player] = os.clock()
		share(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player], busy[player], lastTick[player] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(PlaytimeMath.Config.tick)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(tick, player)
				if not ok then
					warn(`[playtime] {err}`)
				end
			end
		end
	end)
end

return PlaytimeService
