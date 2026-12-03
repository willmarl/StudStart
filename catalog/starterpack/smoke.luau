--[[
	The Starter Pack's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the
	feature through the Dev hook and the core Store's Studio test purchase (free in Studio while
	a live server can't sell it: id 0 or the store off sale), then reads the save, all through the Dev hook ("buy", "save"): this command context has
	its own, empty copies of every module (docs/CONTRACT.md "Smoke scripts").
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local p = Players:GetPlayers()[1]
local t0 = os.clock()
while not p and os.clock() - t0 < 20 do
	task.wait(0.5)
	p = Players:GetPlayers()[1]
end
if not p then
	return "FAIL no player"
end
local hook = ServerStorage:WaitForChild("DevHook", 20)
if not hook then
	return "FAIL no DevHook"
end
local function save(path) return (hook:Invoke(p, "save", path) or {}).Value end
local out = {}
local function step(name, ok)
	table.insert(out, (if ok then "ok " else "NO ") .. name)
	return ok
end
step("starterReset", hook:Invoke(p, "starterReset").Ok == true)
step("starterOffer shows the pop-up once", hook:Invoke(p, "starterOffer").Ok == true)
step("marked shown", save("Starter.Shown") == true)
local cur = require(game:GetService("ReplicatedStorage").Shared.Config.Game).currency.key
local had = save(cur) or 0
step("a (test) purchase grants", hook:Invoke(p, "buy", "StarterPack").Ok == true)
step("bought", save("Starter.Bought") == true)
step("the currency arrived", (save(cur) or 0) > had)
step("no pop-up after buying", hook:Invoke(p, "starterOffer").Ok == false)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
