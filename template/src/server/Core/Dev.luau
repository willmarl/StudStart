--[[
	Dev actions: the Dev panel's buttons (Studio, or Config/Game.admins in a live server) and the
	command bar hook. One registry for both, so every feature's test lever works the same way:

	  Dev.register(action, fn(player, value) -> any)
	  Command bar (Server): game.ServerStorage.DevHook:Invoke(game.Players:GetPlayers()[1], "coins", 1000)
	  The panel lists Config/Hud-independent buttons: the core's below + each manifest's `dev`.

	Core actions: coins (value = amount), reset (wipe the save), counter (value = "Key=5").
	Smoke scripts (catalog/<id>/smoke.luau) drive features through this hook.
]]

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local Remotes = require(Shared.Core.Remotes)
local Data = require(script.Parent.Data)

local Dev = {}

local actions: { [string]: (Player, any) -> any } = {}

function Dev.register(action: string, fn: (Player, any) -> any)
	actions[action] = fn
end

function Dev.allowed(player: Player): boolean
	return RunService:IsStudio() or table.find(Game.admins, player.UserId) ~= nil
end

function Dev.run(player: Player, action: unknown, value: unknown): any
	if type(action) ~= "string" or not actions[action] then
		return { Ok = false, Reason = `no dev action {tostring(action)}` }
	end
	local ok, res = pcall(actions[action], player, value)
	if not ok then
		return { Ok = false, Reason = tostring(res) }
	end
	return if res == nil then { Ok = true } else res
end

function Dev.Start()
	Dev.register("coins", function(player, value)
		local n = tonumber(value) or 1000
		Data.Update(player, function(d)
			d[Game.currency.key] = math.max(0, d[Game.currency.key] + math.floor(n))
		end)
		return { Ok = true }
	end)
	Dev.register("reset", function(player)
		Data.Reset(player)
		return { Ok = true }
	end)
	-- Smoke scripts run in Studio's command context, which gets its OWN copies of every module
	-- (an empty Data with no saves). So they read the live save and buy test products through
	-- the Dev hook, never through require(Core.Data / Core.Store).
	-- "save": value = a dotted path into the save ("Coins", "Counters.AfkSeconds", "Starter.Bought")
	Dev.register("save", function(player, value)
		local node: any = Data.Get(player)
		if node == nil then
			return { Ok = false, Reason = "save not loaded" }
		end
		for part in string.gmatch(tostring(value or ""), "[^%.]+") do
			if type(node) ~= "table" then
				node = nil
				break
			end
			node = node[part]
		end
		return { Ok = true, Value = node }
	end)
	-- "buy": value = a product or pass key; the same grant a Studio test purchase runs
	Dev.register("buy", function(player, value)
		local StoreMath = require(game:GetService("ReplicatedStorage").Shared.Core.StoreMath)
		local Store = require(script.Parent.Store)
		local item = StoreMath.get(tostring(value))
		if not item then
			return { Ok = false, Reason = `no product {tostring(value)}` }
		end
		local ok = Store.grant(player, item, `dev-{tostring(value)}-{os.clock()}`, 0)
		return { Ok = ok == true }
	end)
	Dev.register("counter", function(player, value)
		local key, n = string.match(tostring(value), "^(%w+)=(%-?%d+)$")
		if not key then
			return { Ok = false, Reason = "value = Key=5" }
		end
		Data.Update(player, function(d)
			d.Counters[key] = (d.Counters[key] or 0) + tonumber(n)
		end)
		return { Ok = true }
	end)

	local hook = Instance.new("BindableFunction")
	hook.Name = "DevHook"
	hook.OnInvoke = function(player, action, value)
		return Dev.run(player, action, value)
	end
	hook.Parent = ServerStorage

	Remotes.Function("Dev").OnServerInvoke = function(player, action, value)
		if not Dev.allowed(player) then
			return { Ok = false, Reason = "Not allowed" }
		end
		return Dev.run(player, action, value)
	end
end

return Dev
