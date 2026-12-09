--[[
	The wheel's server (rules: Shared/Features/spin/SpinMath; numbers: SpinConfig). Ported from
	HarvestHex Hub/Services/SpinService. The SERVER rolls (Random) and answers the slice's index;
	the client only animates to it. The spin and its prize happen in ONE save update.

	  SpinNow () -> { Ok, Reason?, Index?, Id?, Name?, Rare?, Kind? ("free" | "banked"), Lines?,
	                  NextFree?, Banked? }                       no argument is read
	The player attributes: SpinsReady (spins usable now: the HUD badge), PaidRandomOk (Roblox's
	policy allows paid random items: the window shows the packs only then). Products Spins1 /
	Spins3 / Spins10 bank spins; Store.onCheck refuses them where the policy restricts paid random
	items (the server asks PolicyService; a failed lookup is "restricted": fail closed).
	Analytics: SpinUsed ("Kind - Free | Banked", "Prize - <id>", "Pity - Yes | No"), the currency
	as the "Spin" source. Toast: "Free spin ready!" when the free spin comes due while the player is
	here (SpinMath.freeCameDue; checked every 10 s, not on join). Dev: spinReady, spins (value), spinPityNext, paidRandom (true / false).
]]

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local SpinMath = require(Shared.Features.spin.SpinMath)
local SpinConfig = require(Shared.Features.spin.SpinConfig)

local SpinService = {}

local STUDIO = RunService:IsStudio()

function SpinService.Start(ctx: any)
	local lastSpin: { [Player]: number } = {}
	local policy: { [Player]: boolean } = {} -- true = paid random items allowed
	local devPolicy: { [Player]: boolean } = {}
	local freeWas: { [Player]: boolean } = {} -- the free spin was ready at the last look (the toast)
	local rng = Random.new()

	local function mark(player: Player)
		local d = ctx.Data.Get(player)
		if d then
			local now = os.time()
			local free = SpinMath.status(d.Spin, now)
			if SpinMath.freeCameDue(freeWas[player], free) then
				ctx.Notify.toast(player, SpinMath.Notice, "success", "spin")
			end
			freeWas[player] = free
			player:SetAttribute("SpinsReady", SpinMath.ready(d.Spin, now))
		end
	end

	local function allowed(player: Player): boolean
		if devPolicy[player] ~= nil then
			return devPolicy[player]
		end
		return policy[player] == true
	end

	local function lookup(player: Player)
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		-- (Studio: allowed unless the dev toggle says otherwise; a failed lookup: restricted)
		policy[player] = if STUDIO then true elseif ok and type(info) == "table" then info.ArePaidRandomItemsRestricted == false else false
		player:SetAttribute("PaidRandomOk", allowed(player))
	end

	local function spinNow(player: Player): any
		local t = os.clock()
		if t - (lastSpin[player] or -math.huge) < SpinConfig.rate then
			return { Ok = false, Reason = "The wheel is still turning" }
		end
		lastSpin[player] = t - SpinConfig.rate + 0.5 -- (a refused spin still waits a moment)
		local now = os.time()
		local res = ctx.Data.Update(player, function(d)
			local used = SpinMath.use(d.Spin, now)
			if not used then
				return false
			end
			local pity = d.Spin.SinceMega >= SpinConfig.pity.every - 1
			local index = SpinMath.roll(SpinConfig.segments, rng:NextNumber(), d.Spin)
			local seg = SpinConfig.segments[index]
			SpinMath.landed(d.Spin, seg)
			local lines, gained = RewardMath.apply(d, seg.reward, {
				now = now,
				player = player,
				rand = function()
					return rng:NextNumber()
				end,
			})
			d.Counters.Spins = (d.Counters.Spins or 0) + 1
			return {
				used = used,
				index = index,
				seg = seg,
				pity = pity,
				lines = lines,
				gained = gained,
				balance = d[Game.currency.key],
				nextFree = d.Spin.NextFree,
				banked = d.Spin.Banked,
			}
		end)
		if res == nil then
			return { Ok = false, Reason = "Your save is loading" }
		elseif res == false then
			local d = ctx.Data.Get(player)
			local _, left = SpinMath.status(d and d.Spin, now)
			return { Ok = false, Reason = "No spins: the free one is coming", NextFree = now + left }
		end
		lastSpin[player] = t
		ctx.Analytics.custom(player, "SpinUsed", 1, {
			if res.used == "free" then "Kind - Free" else "Kind - Banked",
			`Prize - {res.seg.id}`,
			if res.pity then "Pity - Yes" else "Pity - No",
		})
		if res.gained > 0 then
			ctx.Analytics.source(player, res.gained, res.balance, "Spin", "TimedReward")
		end
		mark(player)
		return {
			Ok = true,
			Index = res.index,
			Id = res.seg.id,
			Name = res.seg.name,
			Rare = res.seg.rare == true,
			Kind = res.used,
			Lines = res.lines,
			NextFree = res.nextFree,
			Banked = res.banked,
		}
	end
	ctx.Remotes.Function("SpinNow").OnServerInvoke = spinNow

	-- the packs: only where paid random items are allowed; a receipt banks the spins
	for _, pack in SpinConfig.packs do
		ctx.Store.onCheck(pack.key, function(player, _d, _item)
			if not allowed(player) then
				return false, "Not available here"
			end
			return true
		end)
		ctx.Store.onGrant(pack.key, function(player, d, _item, _c)
			local added = SpinMath.add(d.Spin, pack.spins)
			task.defer(mark, player)
			return { SpinMath.plusText(added, player) } -- (the purchase toast, in that player's language)
		end)
	end

	ctx.Dev.register("spinReady", function(player)
		ctx.Data.Update(player, function(d)
			d.Spin.NextFree = 0
		end)
		lastSpin[player] = nil
		mark(player)
		return { Ok = true }
	end)
	ctx.Dev.register("spins", function(player, value)
		local n = math.clamp(math.floor(tonumber(value) or 5), 1, SpinConfig.maxBanked)
		local added = ctx.Data.Update(player, function(d)
			return SpinMath.add(d.Spin, n)
		end)
		mark(player)
		return { Ok = added ~= nil, Added = added }
	end)
	ctx.Dev.register("spinPityNext", function(player)
		ctx.Data.Update(player, function(d)
			d.Spin.SinceMega = SpinConfig.pity.every - 1
		end)
		return { Ok = true }
	end)
	ctx.Dev.register("paidRandom", function(player, value)
		devPolicy[player] = if type(value) == "boolean" then value else nil
		player:SetAttribute("PaidRandomOk", allowed(player))
		return { Ok = true, Allowed = allowed(player) }
	end)
	ctx.Dev.register("spinState", function(player)
		local d = ctx.Data.Get(player)
		return if d then { Ok = true, Spin = table.clone(d.Spin), Ready = SpinMath.ready(d.Spin, os.time()) } else { Ok = false }
	end)
	-- (smoke scripts: a spin through the same code as the remote)
	ctx.Dev.register("spinNow", function(player)
		lastSpin[player] = nil
		return spinNow(player)
	end)

	ctx.Data.OnLoaded(function(player)
		mark(player)
		task.spawn(lookup, player)
	end)
	-- the free spin comes due while players are here (the HUD badge)
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				mark(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSpin[player] = nil
		policy[player] = nil
		devPolicy[player] = nil
		freeWas[player] = nil
	end)
end

return SpinService
