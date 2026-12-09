--[[
	Daily and weekly quests, the server (ported from DigPower's QuestService via HarvestHex).
	Rules in shared/QuestMath, numbers in shared/QuestConfig, the window in client/QuestsWindow.

	Up to 3 dailies a UTC day, 4 weeklies a week (Monday 00:00 UTC), picked per player and period
	(deterministic: UserId + the day / week number). A quest is the growth of one core counter
	(d.Counters) since it was given out: QuestMath.refresh snapshots the counters when a set is
	dealt, so no other code needs a hook (the game's loop and every feature just Counters.add).

	Time: os.time() (UTC). Periods roll over on the tick below (no rejoin needed), on GetQuests and
	on ClaimQuest; unclaimed quests go with their period. A deal, a claim and its rewards
	(RewardMath.apply) each happen in ONE Data.Update: nothing half-granted.

	Remotes:
	  GetQuests () -> { Ok, Daily = { entry }, Weekly = { entry }, DailyEnds, WeeklyEnds,
	                   Bonus = { Rewards, Paid, Claimed, Count } }
	                   entry = { Index, Kind, Icon, Text, Value, Target, Label, Done, Claimed,
	                   Rewards }; *Ends = os.time() when it resets (rate-limited). Data: the
	                   window makes the words in its player's language (Text / Label are the
	                   English fallback; reward lists, not lines)
	  ClaimQuest (period, index) -> { Ok, Reason?, Lines?, Bonus? } validated (QuestMath.claim),
	                   one claim at a time per player; Lines / Bonus = the granted lines in the
	                   player's language (RewardMath.apply with ctx.player)
	Attribute: QuestsReady (Player) = quests done and not claimed (the HUD badge).
	Toast: "Quest complete!" when that count goes up while the player is here (QuestMath.newlyDone;
	not on join, not when a claim lowers it). Quests finish on the tick below, so within TickSeconds.
	Analytics: QuestClaim (Kind, Period), QuestBonus; the currency as source "Quest".
	Dev: questsFinish (every quest of both sets done now), questsReset (new sets now),
	questsClaim (value "Daily:1": the ClaimQuest path, for the smoke test).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local QuestMath = require(Shared.Features.quests.QuestMath)
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)

local QuestService = {}

local Config = QuestMath.Config
local rng = Random.new()

function QuestService.Start(ctx: any)
	local busy: { [Player]: boolean } = {}
	local lastReady: { [Player]: number } = {} -- the badge at the last look (the toast compares)
	local lastGet: { [Player]: number } = {}

	-- Deal new sets (inside an Update) for any period that rolled over.
	local function deal(player: Player, d: any, now: number): { string }
		return QuestMath.refresh(d[QuestMath.Key], player.UserId, now, function()
			return QuestMath.context(d)
		end, QuestMath.stats(d))
	end

	-- New sets when a period rolled over (one Update, only then); the badge every time.
	local function share(player: Player)
		local d = ctx.Data.Get(player)
		if not d then
			return
		end
		local now = os.time()
		if QuestMath.due(d[QuestMath.Key], now) then
			ctx.Data.Update(player, function(data)
				deal(player, data, now)
			end)
			d = ctx.Data.Get(player)
			if not d then
				return
			end
		end
		local ready = QuestMath.ready(d[QuestMath.Key], QuestMath.stats(d))
		if QuestMath.newlyDone(lastReady[player], ready) then
			ctx.Notify.toast(player, QuestMath.Notice, "success", "quests")
		end
		lastReady[player] = ready
		player:SetAttribute(QuestMath.Attribute, ready)
	end

	local function entries(q: any, stats: any, period: string): { any }
		local out = {}
		for i, quest in q[period] or {} do
			local kind = Config.ById[quest.Kind]
			local value, done = QuestMath.progress(quest, stats)
			local rewards = QuestMath.rewards(period, i)
			out[i] = {
				Index = i,
				Kind = quest.Kind,
				Icon = kind and kind.Icon or "quests",
				Text = QuestMath.text(quest.Kind, quest.Target),
				Value = value,
				Target = quest.Target,
				Label = QuestMath.label(quest.Kind, value, quest.Target),
				Done = done,
				Claimed = quest.Claimed == true,
				Rewards = rewards,
			}
		end
		return out
	end

	function QuestService.Get(player: Player): any
		share(player)
		local d = ctx.Data.Get(player)
		if not d then
			return { Ok = false, Reason = "Your save is loading" }
		end
		local q, stats = d[QuestMath.Key], QuestMath.stats(d)
		return {
			Ok = true,
			Daily = entries(q, stats, "Daily"),
			Weekly = entries(q, stats, "Weekly"),
			DailyEnds = QuestMath.endsAt("Daily", q.Day),
			WeeklyEnds = QuestMath.endsAt("Weekly", q.Week),
			Bonus = {
				Rewards = Config.DailyBonus,
				Paid = q.Bonus == true,
				Claimed = QuestMath.claimedCount(q.Daily),
				Count = #q.Daily,
			},
		}
	end

	-- ClaimQuest(period, index): a public endpoint; QuestMath.claim checks both arguments.
	function QuestService.Claim(player: Player, period: unknown, index: unknown): any
		if busy[player] then
			return { Ok = false, Reason = "One moment" }
		end
		busy[player] = true
		local now = os.time()
		local res = ctx.Data.Update(player, function(d)
			deal(player, d, now)
			local q = d[QuestMath.Key]
			local ok, result, bonus = QuestMath.claim(q, period, index, QuestMath.stats(d))
			if not ok then
				return { Ok = false, Code = result }
			end
			local rc = {
				now = now,
				player = player,
				rand = function()
					return rng:NextNumber()
				end,
			}
			local lines, gained = RewardMath.apply(d, QuestMath.rewards(period :: string, index :: number), rc)
			local bonusLines, bonusGained = nil, 0
			if bonus then
				bonusLines, bonusGained = RewardMath.apply(d, Config.DailyBonus, rc)
			end
			return { Ok = true, Kind = result.Kind, Lines = lines, Bonus = bonusLines, Gained = gained + bonusGained, Balance = d[Game.currency.key] }
		end)
		busy[player] = nil
		if res == nil then
			return { Ok = false, Reason = "Your save is loading" }
		elseif not res.Ok then
			share(player)
			return { Ok = false, Reason = QuestMath.ClaimReasons[res.Code] or "Can't claim that", Code = res.Code }
		end
		local p = period :: string
		ctx.Analytics.custom(player, "QuestClaim", 1, { `Kind - {res.Kind}`, `Period - {p}` })
		if res.Bonus then
			ctx.Analytics.custom(player, "QuestBonus", 1)
		end
		if res.Gained > 0 then
			ctx.Analytics.source(player, res.Gained, res.Balance, "Quest", "Gameplay")
			ctx.Notify.gain(player, res.Gained)
		end
		share(player)
		return { Ok = true, Lines = res.Lines, Bonus = res.Bonus }
	end

	-- "finish" = every quest of both sets done now (the snapshot moved back by its target);
	-- "reset" = new sets now (snapshots from now).
	local function dev(player: Player, action: string): any
		local ok = ctx.Data.Update(player, function(d)
			local q = d[QuestMath.Key]
			if action == "reset" then
				q.Day, q.Week = 0, 0
				deal(player, d, os.time())
			elseif action == "finish" then
				deal(player, d, os.time())
				local stats = QuestMath.stats(d)
				for _, period in Config.PeriodOrder do
					for _, quest in q[period] or {} do
						local kind = Config.ById[quest.Kind]
						quest.Start = (stats[kind.Stat] or 0) - quest.Target
					end
				end
			end
			return true
		end)
		share(player)
		return { Ok = ok == true, Reason = if ok then nil else "Save not loaded" }
	end

	ctx.Remotes.Function("GetQuests").OnServerInvoke = function(player)
		local t = os.clock()
		if lastGet[player] and t - lastGet[player] < Config.GetEvery then
			return { Ok = false, Reason = "One moment" }
		end
		lastGet[player] = t
		return QuestService.Get(player)
	end
	ctx.Remotes.Function("ClaimQuest").OnServerInvoke = QuestService.Claim

	ctx.Dev.register("questsFinish", function(player)
		return dev(player, "finish")
	end)
	ctx.Dev.register("questsReset", function(player)
		return dev(player, "reset")
	end)
	ctx.Dev.register("questsClaim", function(player, value)
		local period, index = string.match(tostring(value), "^(%a+):(%d+)$")
		return QuestService.Claim(player, period or "Daily", tonumber(index) or 1)
	end)

	ctx.Data.OnLoaded(function(player)
		share(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		lastGet[player] = nil
		lastReady[player] = nil
	end)
	-- the badge and the rollover (a new UTC day / week deals a new set without a rejoin)
	task.spawn(function()
		while true do
			task.wait(Config.TickSeconds)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(share, player)
				if not ok then
					warn(`[quests] {err}`)
				end
			end
		end
	end)
end

return QuestService
