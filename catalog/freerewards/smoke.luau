--[[
	The FREE REWARDS chest's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives the feature
	only through the Dev hook: freeRewardsReset, group (simulated membership), freeRewardsClaim
	(the window's Claim, same code as the remote).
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

step("freeRewardsReset", hook:Invoke(p, "freeRewardsReset").Ok == true)
step("HUD badge on, entry shown", p:GetAttribute("FreeRewardsOpen") == true and p:GetAttribute("FreeRewardsClaimed") == false)
step("group: not a member", hook:Invoke(p, "group", false).Ok == true)
local r = hook:Invoke(p, "freeRewardsClaim")
step("refused without the group", r.Ok == false and r.Code == "join")
hook:Invoke(p, "group", true)
r = hook:Invoke(p, "freeRewardsClaim")
step("a member claims and is paid", r.Ok == true and (r.Gained or 0) > 0)
step("HUD entry hides once claimed", p:GetAttribute("FreeRewardsClaimed") == true)
r = hook:Invoke(p, "freeRewardsClaim")
step("a second claim is refused", r.Ok == false and r.Code == "claimed")
hook:Invoke(p, "group", nil)

local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
