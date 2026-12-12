--[[
	The Dev Gallery's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives it only
	through the Dev hook: galleryGo (the floor is built, the player stands on it), galleryGiveAll
	(answers with what it gave and what it couldn't), galleryBack (back at the spawn). The tour
	is filmed separately (CAPTURE.md): it takes the screen for a while.
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local p = Players:GetPlayers()[1]
local t0 = os.clock()
while not (p and p.Character and p.Character.PrimaryPart) and os.clock() - t0 < 20 do
	task.wait(0.5)
	p = Players:GetPlayers()[1]
end
if not (p and p.Character and p.Character.PrimaryPart) then
	return "FAIL no player with a character"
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

step("galleryGo", hook:Invoke(p, "galleryGo").Ok == true)
task.wait(0.5)
local floor = workspace:FindFirstChild("DevGallery") and workspace.DevGallery:FindFirstChild("Floor")
step("the gallery floor is built", floor ~= nil)
local root = p.Character.PrimaryPart
if floor then
	local rel = floor.CFrame:PointToObjectSpace(root.Position)
	step("the player stands on the gallery floor", math.abs(rel.X) < floor.Size.X / 2 and math.abs(rel.Z) < floor.Size.Z / 2 and rel.Y > 0 and rel.Y < 12)
end
local give = hook:Invoke(p, "galleryGiveAll")
step("galleryGiveAll answers (gave " .. tostring(give.Count) .. "; couldn't: " .. table.concat(give.Skipped or {}, ", ") .. ")", type(give.Count) == "number")
step("galleryBack", hook:Invoke(p, "galleryBack").Ok == true)
task.wait(0.5)
step("back near the spawn (off the gallery)", floor == nil or (root.Position - floor.Position).Magnitude > 200)

local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
