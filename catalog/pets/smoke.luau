--[[
	Pets' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server") while
	Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature only
	through the Dev hook, the remotes' handlers and the save (docs/CONTRACT.md "Smoke scripts").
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
step("petsClear", hook:Invoke(p, "petsClear").Ok == true)
step("petsAll", hook:Invoke(p, "petsAll").Ok == true)
task.wait(1)
local outAttr = p:GetAttribute("PetsOut")
step("PetsOut shared (" .. tostring(outAttr) .. ")", type(outAttr) == "string" and #outAttr > 0)
-- (the followers themselves are client-side: Workspace.PetsFollowing on the client; check by eye)
local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
for _, name in { "EquipPet", "EquipBestPets", "UnequipPets", "DeletePets" } do
	step(name .. " remote exists", remotes ~= nil and remotes:FindFirstChild(name) ~= nil)
end
step("petsGive 3", hook:Invoke(p, "petsGive", 3).Ok == true)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
