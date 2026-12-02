--[[
	Leaderboards' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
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
local folder = workspace:FindFirstChild("Leaderboards")
step("the posts are built", folder ~= nil and #folder:GetChildren() >= 1)
local face
for _, d in (if folder then folder:GetDescendants() else {}) do
	if d:IsA("BasePart") and d:GetAttribute("GlobalBoard") then
		face = d
		break
	end
end
step("a post has a GlobalBoard face", face ~= nil)
step("counter +5000 Earned", hook:Invoke(p, "counter", "CurrencyEarned=5000").Ok == true)
step("boardsRefresh", hook:Invoke(p, "boardsRefresh").Ok ~= nil)
task.wait(0.5)
local rows = face and face:GetAttribute("BoardRows")
step("the post has rows (this server's players in Studio)", type(rows) == "string" and #rows > 0)
local id = face and face:GetAttribute("GlobalBoard")
local line = id and p:GetAttribute("BoardYou" .. id)
step("your rank line", type(line) == "string" and string.find(line, "rank", 1, true) ~= nil)
step("boardsMock on", hook:Invoke(p, "boardsMock", true).Mock == true)
local mocked = face and face:GetAttribute("BoardRows")
local n = 0
for _ in string.gmatch(mocked or "", "[^\n]+") do
	n += 1
end
step("mock: a full top 50", n == 50)
step("boardsMock off", hook:Invoke(p, "boardsMock", false).Mock == false)
-- the client's face (PlayerGui) is checked by eye: a scrolling top 50, 10 bars, your rank under it
local all = true
for _, l in out do
	if string.sub(l, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
