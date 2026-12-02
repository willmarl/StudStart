--[[
	Crates' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server") while
	Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the feature through
	the Dev hook and the save; the window and the station's opening are checked by eye (walk onto
	a pad: the window opens; E: the window hides, the vehicle lifts, the lid pops, the reveal).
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
local crates = workspace:FindFirstChild("Crates")
step("workspace.Crates built", crates ~= nil)
local stations = crates and crates:FindFirstChild("Stations")
local pads = crates and crates:FindFirstChild("Pads")
step("3 stations", stations ~= nil and #stations:GetChildren() == 3)
local withId = 0
if pads then
	for _, pad in pads:GetChildren() do
		if pad:GetAttribute("CrateId") ~= nil then
			withId += 1
		end
	end
end
step("3 pads with CrateId (the rims beside them have none)", withId == 3)
local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
step("OpenCrate remote exists", remotes ~= nil and remotes:FindFirstChild("OpenCrate") ~= nil)
step("petsClear", hook:Invoke(p, "petsClear").Ok == true)
step("cratesFree", hook:Invoke(p, "cratesFree", 1).Ok == true)
step("cratesPityNear", hook:Invoke(p, "cratesPityNear").Ok == true)
step("+1M currency", hook:Invoke(p, "coins", 1000000).Ok == true)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
