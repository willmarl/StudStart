--[[
	The calendar's server (rules: Shared/Features/daily/DailyMath; numbers: DailyConfig). Ported
	from HarvestHex Hub/Services/DailyService + its Skip Day / Unlock All receipts.

	One claim per UTC day of real server time (os.time()): the save's Daily.Last is the guard, so a
	second claim the same day is refused here and on any other server (ProfileStore's session
	lock: one server writes a save at a time). The claim and its rewards happen in ONE save update.

	  DailyClaim () -> { Ok, Reason?, Day?, Lines?, Next? }      no argument is read
	  DailyBought (server -> client) { Rewards, Days }: what a Skip Day / Unlock All receipt paid,
	      as DATA (the window words it in the player's language: its Collect popup)
	Products (sold only in the calendar): DailySkip (R$ 29) the next day now, once today's free
	claim is made; DailyUnlockAll (R$ 99) every day left this round now. Store.onCheck refuses a
	prompt that wouldn't pay ("Claim today's reward first!"); a receipt always pays (DailyMath.grant).
	The player attribute DailyReady (true while today's claim is open) drives the HUD's "!".
	Analytics: DailyClaim (value = the day; "Day - N", "Round - 1|2|3+"), DailySkip / DailyUnlockAll
	("Days - N"), the currency as the "Daily" source. Dev: dailyNext, dailyReset.
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardMath = require(Shared.Core.RewardMath)
local Loc = require(Shared.Core.Loc)
local Game = require(Shared.Config.Game)
local DailyMath = require(Shared.Features.daily.DailyMath)

local DailyService = {}

local GAP = 0.75 -- seconds between claims per player

local function roundField(round: number): string
	return if round >= 3 then "Round - 3+" else `Round - {round}`
end

function DailyService.Start(ctx: any)
	local busy: { [Player]: boolean } = {}
	local last: { [Player]: number } = {}
	local rng = Random.new()

	local function mark(player: Player)
		local d = ctx.Data.Get(player)
		if d then
			player:SetAttribute("DailyReady", DailyMath.status(d.Daily, os.time()).ready)
		end
	end

	ctx.Remotes.Function("DailyClaim").OnServerInvoke = function(player)
		local t = os.clock()
		if busy[player] or t - (last[player] or -math.huge) < GAP then
			return { Ok = false, Reason = "One moment" }
		end
		last[player] = t
		busy[player] = true
		local now = os.time()
		local res = ctx.Data.Update(player, function(d)
			local rounds = d.Daily.Rounds
			local day, rewards = DailyMath.claim(d.Daily, now)
			if not day then
				return false
			end
			local lines, gained = RewardMath.apply(d, rewards or {}, {
				now = now,
				player = player,
				rand = function()
					return rng:NextNumber()
				end,
			})
			d.Counters.DailyClaims = (d.Counters.DailyClaims or 0) + 1
			return { day = day, round = rounds + 1, lines = lines, gained = gained, balance = d[Game.currency.key] }
		end)
		busy[player] = nil
		local nextAt = (DailyMath.utcDay(now) + 1) * DailyMath.DAY
		if res == nil then
			return { Ok = false, Reason = "Your save is loading" }
		elseif res == false then
			return { Ok = false, Reason = "Claimed today: come back tomorrow!", Next = nextAt }
		end
		ctx.Analytics.custom(player, "DailyClaim", res.day, { `Day - {res.day}`, roundField(res.round) })
		if res.gained > 0 then
			ctx.Analytics.source(player, res.gained, res.balance, "Daily", "TimedReward")
			ctx.Notify.gain(player, res.gained)
		end
		mark(player)
		return { Ok = true, Day = res.day, Lines = res.lines, Next = nextAt }
	end

	-- the bar's two products: refused before the prompt when they wouldn't pay; a receipt always pays
	for _, key in { "DailySkip", "DailyUnlockAll" } do
		ctx.Store.onCheck(key, function(_player, d, _item)
			local ok, why = DailyMath.canBuy(d.Daily, key, os.time())
			return ok, if ok then nil else DailyMath.reasons[why or "unknown"]
		end)
		ctx.Store.onGrant(key, function(player, d, item, c)
			local g = DailyMath.grant(d.Daily, key, c.now)
			RewardMath.apply(d, g.rewards, {
				now = c.now,
				player = player,
				rand = function()
					return rng:NextNumber()
				end,
			})
			task.defer(function()
				ctx.Remotes.Event("DailyBought"):FireClient(player, { Rewards = g.rewards, Days = g.days })
				ctx.Analytics.custom(player, key, 1, { `Days - {g.paid}`, if g.free then "Free - Yes" else "Free - No" })
				mark(player)
			end)
			-- (the purchase toast: the server shows it as is, so that player's language)
			local first = tostring(g.days[1] or "?")
			if #g.days > 1 then
				return { Loc.forPlayer(player, "daily.boughtDays", { item = item.name, first = first, last = tostring(g.days[#g.days]) }) }
			end
			return { Loc.forPlayer(player, "daily.boughtDay", { item = item.name, day = first }) }
		end)
	end

	ctx.Dev.register("dailyNext", function(player)
		local ok = ctx.Data.Update(player, function(d)
			d.Daily.Last = DailyMath.utcDay(os.time()) - 1 -- (as if a day passed: today's claim opens)
			return true
		end)
		mark(player)
		return { Ok = ok == true, Day = if ok then DailyMath.status(ctx.Data.Get(player).Daily, os.time()).day else nil }
	end)
	ctx.Dev.register("dailyReset", function(player)
		local ok = ctx.Data.Update(player, function(d)
			d.Daily = { Day = 0, Last = 0, Rounds = 0 }
			return true
		end)
		mark(player)
		return { Ok = ok == true }
	end)

	-- (smoke scripts: the calendar's state, and a receipt run as a free test purchase)
	ctx.Dev.register("dailyState", function(player)
		local d = ctx.Data.Get(player)
		return if d then { Ok = true, Daily = table.clone(d.Daily), Ready = player:GetAttribute("DailyReady") } else { Ok = false }
	end)
	ctx.Dev.register("dailyBuy", function(player, key)
		local StoreMath = require(Shared.Core.StoreMath)
		local item = StoreMath.get(tostring(key))
		if not item or item.feature ~= "daily" then
			return { Ok = false, Reason = "value = DailySkip | DailyUnlockAll" }
		end
		return { Ok = ctx.Store.grant(player, item, `dev-{player.UserId}-{os.clock()}`, 0) }
	end)

	ctx.Data.OnLoaded(mark)
	-- a new UTC day opens the claim for players already here (the HUD's "!")
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				mark(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
		last[p] = nil
	end)
end

return DailyService
