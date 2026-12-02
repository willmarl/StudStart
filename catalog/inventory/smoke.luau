--[[
	The inventory's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Then open Items
	on the left nav and look: the items (and pets, with `pets` installed), the tabs, the detail.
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
step("inventoryClear", hook:Invoke(p, "inventoryClear").Ok == true)
local res = hook:Invoke(p, "inventoryGive", 3)
step("inventoryGive 3", res.Ok == true and res.Count == 3)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
