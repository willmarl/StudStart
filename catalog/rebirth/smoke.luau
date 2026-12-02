--[[
	Rebirth's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server") while
	Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only
	through the Dev hook and the player's attributes (docs/CONTRACT.md "Smoke scripts").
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
step("rebirthReset", hook:Invoke(p, "rebirthReset").Ok == true)
task.wait(0.2)
step("Rebirths = 0", p:GetAttribute("Rebirths") == 0)
step("rebirthAfford", hook:Invoke(p, "rebirthAfford").Ok == true)
task.wait(1.5)
step("RebirthReady badge on", p:GetAttribute("RebirthReady") == true)
step("Rebirth remote exists", game:GetService("ReplicatedStorage").Remotes:FindFirstChild("Rebirth") ~= nil)
local r = hook:Invoke(p, "rebirthNow")
step("rebirthNow -> Rebirths 1", r.Ok == true and r.Rebirths == 1)
task.wait(0.2)
step("Rebirths attribute 1", p:GetAttribute("Rebirths") == 1)
step("rebirthReset again", hook:Invoke(p, "rebirthReset").Ok == true)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
