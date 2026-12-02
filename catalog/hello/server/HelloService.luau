--[[
	Hello's server (started by the core with ctx; docs/CONTRACT.md "Server Start"):
	  HelloWave () -> { Ok, Paid, Lines, Waves }   one paid wave a UTC day, any number of free ones
	The player attribute HelloReady (true while today's paid wave is open) drives the HUD badge.
	Product HelloWaves (R$ 19): +10 waves. Dev: helloNewDay, helloWaves (value = n).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local HelloMath = require(Shared.Features.hello.HelloMath)
local RewardMath = require(Shared.Core.RewardMath)

local HelloService = {}

function HelloService.Start(ctx: any)
	local busy: { [Player]: boolean } = {}

	local function mark(player: Player)
		local d = ctx.Data.Get(player)
		if d then
			player:SetAttribute("HelloReady", HelloMath.ready(d.Hello, os.time()))
		end
	end

	ctx.Boosts.addSource("hello", function(d, kind)
		return HelloMath.boost(d, kind)
	end)

	ctx.Remotes.Function("HelloWave").OnServerInvoke = function(player)
		if busy[player] then
			return { Ok = false, Reason = "One moment" }
		end
		busy[player] = true
		local res = ctx.Data.Update(player, function(d)
			local paid, rewards = HelloMath.wave(d, os.time())
			d.Counters.Waves = (d.Counters.Waves or 0) + 1
			return { paid = paid, rewards = rewards, waves = d.Hello.Waves }
		end)
		busy[player] = nil
		if not res then
			return { Ok = false, Reason = "Your save is loading" }
		end
		local lines = {}
		if res.paid then
			local _, got = ctx.Rewards.grant(player, res.rewards, "Hello")
			lines = got
		end
		ctx.Analytics.custom(player, "HelloWave", 1, { if res.paid then "Paid - Yes" else "Paid - No" })
		mark(player)
		return { Ok = true, Paid = res.paid, Lines = lines, Waves = res.waves }
	end

	ctx.Store.onGrant("HelloWaves", function(_player, d, _item, ctx2)
		return RewardMath.apply(d, { { kind = "waves", amount = 10 } }, ctx2)
	end)

	ctx.Dev.register("helloNewDay", function(player)
		ctx.Data.Update(player, function(d)
			d.Hello.Day = 0
		end)
		mark(player)
		return { Ok = true }
	end)
	ctx.Dev.register("helloWaves", function(player, value)
		ctx.Data.Update(player, function(d)
			d.Hello.Waves += math.floor(tonumber(value) or 5)
		end)
		return { Ok = true }
	end)

	ctx.Data.OnLoaded(mark)
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
end

return HelloService
