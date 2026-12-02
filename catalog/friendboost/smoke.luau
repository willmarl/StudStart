--[[
	The friend boost's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives the feature
	only through the Dev hook: friends (fake friends), then back to the real count.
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

local real = hook:Invoke(p, "friends", -1)
step("the real count (alone: 0)", real.Ok == true and real.Friends == 0)
local base = real.Multiplier or 1
local two = hook:Invoke(p, "friends", 2)
step("two fake friends: the attribute", two.Friends == 2 and p:GetAttribute("Friends") == 2)
step("two friends raise the multiplier", (two.Multiplier or 0) > base)
local many = hook:Invoke(p, "friends", 50)
step("capped", many.Friends <= 5)
local back = hook:Invoke(p, "friends", -1)
step("back to the real count", back.Friends == 0 and p:GetAttribute("Friends") == 0)

local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
