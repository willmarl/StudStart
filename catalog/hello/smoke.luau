--[[
	Hello's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server") while
	Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only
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
step("helloNewDay", hook:Invoke(p, "helloNewDay").Ok == true)
task.wait(0.3)
step("HelloReady badge on", p:GetAttribute("HelloReady") == true)
step("helloWaves +5", hook:Invoke(p, "helloWaves", 5).Ok == true)
local wave = game:GetService("ReplicatedStorage").Remotes:FindFirstChild("HelloWave")
step("HelloWave remote exists", wave ~= nil)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
