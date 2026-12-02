--[[
	Playtime gifts' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
	while Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only
	through the Dev hook and the save (docs/CONTRACT.md "Smoke scripts").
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
local out = {}
local function step(name, ok)
	table.insert(out, (if ok then "ok " else "NO ") .. name)
	return ok
end
local game_ = require(game:GetService("ReplicatedStorage").Shared.Config.Game)
step("playtimeReset", hook:Invoke(p, "playtimeReset").Ok == true)
step("GiftsReady 0 after reset", p:GetAttribute("GiftsReady") == 0)
step("GiftsDone false", p:GetAttribute("GiftsDone") == false)
local locked = hook:Invoke(p, "playtimeClaim", 1)
step("a locked gift is refused", locked.Ok == false and locked.Code == "locked")
step("playtimeAdd 5 min", hook:Invoke(p, "playtimeAdd", 5).Ok == true)
step("two gifts ready", p:GetAttribute("GiftsReady") == 2)
local d0 = nil
pcall(function()
	d0 = p:FindFirstChild("leaderstats") and p.leaderstats:FindFirstChild(game_.currency.name) and p.leaderstats[game_.currency.name].Value
end)
local claim = hook:Invoke(p, "playtimeClaim", 1)
step("claim gift 1", claim.Ok == true)
step("claimed once only", hook:Invoke(p, "playtimeClaim", 1).Code == "claimed")
step("one ready left", p:GetAttribute("GiftsReady") == 1)
task.wait(0.7)
local d1 = nil
pcall(function()
	d1 = p.leaderstats[game_.currency.name].Value
end)
step("the gift paid (leaderstats rose)", d0 ~= nil and d1 ~= nil and d1 > d0)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
