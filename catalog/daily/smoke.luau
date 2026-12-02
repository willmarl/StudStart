--[[
	The calendar's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
	while Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only
	through the Dev hook (docs/CONTRACT.md "Smoke scripts"): dailyReset / dailyNext / dailyState,
	and dailyBuy (a Skip Day / Unlock All receipt run as a free test grant).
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
end
local function state()
	return hook:Invoke(p, "dailyState").Daily or {}
end

step("dailyReset", hook:Invoke(p, "dailyReset").Ok == true)
task.wait(0.2)
step("DailyReady badge on", p:GetAttribute("DailyReady") == true)
step("DailyClaim remote exists", game:GetService("ReplicatedStorage").Remotes:FindFirstChild("DailyClaim") ~= nil)
-- Unlock All with today's claim open: today's free day + days 2-7, the round done
step("dailyBuy Unlock All", hook:Invoke(p, "dailyBuy", "DailyUnlockAll").Ok == true)
local s = state()
step("Unlock All finished the round", s.Day == 7 and s.Rounds == 1)
task.wait(0.2)
step("no claim open after it", p:GetAttribute("DailyReady") == false)
-- the next UTC day, then a Skip Day after nothing claimed: today's day 1 free + day 2
step("dailyNext", hook:Invoke(p, "dailyNext").Ok == true)
step("dailyBuy Skip Day", hook:Invoke(p, "dailyBuy", "DailySkip").Ok == true)
s = state()
step("Skip Day claimed today and paid day 2", s.Day == 2 and s.Rounds == 1)

local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
