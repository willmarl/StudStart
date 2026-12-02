--[[
	The AFK Pit's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
	while Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature
	through the Dev hook (docs/CONTRACT.md "Smoke scripts").
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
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
local out = {}
local function step(name, ok)
	table.insert(out, (if ok then "ok " else "NO ") .. name)
	return ok
end
step("the pit is built", workspace:FindFirstChild("AfkPit") ~= nil and workspace.AfkPit:FindFirstChild("Spot1") ~= nil)
-- the live save through the Dev hook (this command context has its own, empty module copies)
local function save(path) return (hook:Invoke(p, "save", path) or {}).Value end
local before = save(Game.currency.key) or 0
step("afkpitGo 1", hook:Invoke(p, "afkpitGo", 1).Ok == true)
task.wait(3.5)
step("AfkSpot = 1", p:GetAttribute("AfkSpot") == 1)
local after = save(Game.currency.key) or 0
step(`paid while standing ({before} -> {after})`, after > before)
step("AfkSeconds counted", save("Counters.AfkSeconds") ~= nil)
step("afkpitGo 6 (a Robux spot, not owned)", hook:Invoke(p, "afkpitGo", 6).Ok == true)
task.wait(2.5)
step("a locked spot pays nothing (AfkSpot 0)", p:GetAttribute("AfkSpot") == 0)
step("afkpitPasses", hook:Invoke(p, "afkpitPasses").Ok == true)
task.wait(2.5)
step("... then it pays (AfkSpot 6)", p:GetAttribute("AfkSpot") == 6)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
