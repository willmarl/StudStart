--[[
	Quests' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server") while
	Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only through
	the Dev hook and the save (docs/CONTRACT.md "Smoke scripts").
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
step("questsReset", hook:Invoke(p, "questsReset").Ok == true)
step("nothing ready after a new set", p:GetAttribute("QuestsReady") == 0)
local early = hook:Invoke(p, "questsClaim", "Daily:1")
step("an unfinished quest is refused", early.Ok == false and early.Code == "notdone")
step("questsFinish", hook:Invoke(p, "questsFinish").Ok == true)
local ready = p:GetAttribute("QuestsReady")
step("quests ready after finish", type(ready) == "number" and ready >= 2)
local claimed = 0
for i = 1, 3 do
	local r = hook:Invoke(p, "questsClaim", `Daily:{i}`)
	if r.Ok then
		claimed += 1
	end
end
step("claimed the daily set", claimed >= 1)
step("claimed once only", hook:Invoke(p, "questsClaim", "Daily:1").Code == "claimed")
step("the badge went down", (p:GetAttribute("QuestsReady") or 0) == ready - claimed)
step("a bad period is refused", hook:Invoke(p, "questsClaim", "Hourly:1").Ok == false)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
