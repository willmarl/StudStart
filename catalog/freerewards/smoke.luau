--[[
	The FREE REWARDS chest's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives the feature
	only through the Dev hook: freeRewardsReset, group (simulated membership), freeRewardsClaim
	(the window's Claim, same code as the remote). It also finds the station the server built
	(inside its footprint, no coplanar faces, standing on the floor) and walks the character onto its plate and off
	again: the server's FreeRewardsOnPad turns on and off (the client opens the window on it).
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

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FreeStation = require(Shared.Features.freerewards.FreeStation)
local World = require(Shared.Core.World)
local function waitFor(fn: () -> boolean, s: number): boolean
	local t = os.clock()
	while os.clock() - t < s do
		if fn() then
			return true
		end
		task.wait(0.1)
	end
	return fn()
end

-- the station: built in its footprint (every part's box), its plate at padCFrame, no z-fighting
local folder = workspace:FindFirstChild("FreeRewards")
local station = folder and folder:FindFirstChild("Station")
local pad = folder and folder:FindFirstChild("Pad")
local place = FreeStation.place()
local inside = station ~= nil
if folder then
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, s = d.CFrame, d.Size / 2
			local ex = math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z
			local ez = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
			if math.abs(d.Position.X - place.x) + ex > place.w / 2 + 1e-3 or math.abs(d.Position.Z - place.z) + ez > place.d / 2 + 1e-3 then
				inside = false
			end
		end
	end
end
step("the station stands in its footprint", inside)
step("its plate is where FreeStation says", pad ~= nil and (pad.Position - FreeStation.padCFrame().Position).Magnitude < 0.01)
local okC, Coplanar = pcall(require, Shared.Core:FindFirstChild("Coplanar"))
step("no coplanar faces in what the server built", folder ~= nil and okC and #Coplanar.scan(folder, { floorY = World.floorY }) == 0)
local okG, Ground = pcall(require, Shared.Core:FindFirstChild("Ground"))
step("what the server built stands on the floor (no sinking, no floating)", folder ~= nil and okG and #Ground.scan(folder, { floorY = World.floorY }) == 0)

step("freeRewardsReset", hook:Invoke(p, "freeRewardsReset").Ok == true)
step("unclaimed: the station lights up for this player", p:GetAttribute("FreeRewardsOpen") == true and p:GetAttribute("FreeRewardsClaimed") == false)

-- step on the plate and off again (the server's poll sets FreeRewardsOnPad: the client opens
-- the window on the step on)
local char = p.Character or p.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
if root then
	local back = root.CFrame
	root.CFrame = FreeStation.padCFrame() * CFrame.new(0, 3, 0)
	step("on the plate: FreeRewardsOnPad", waitFor(function()
		return p:GetAttribute(FreeStation.PAD_ATTR) == true
	end, 3))
	root.CFrame = FreeStation.padCFrame() * CFrame.new(0, 3, FreeStation.PAD.size + 4)
	step("off the plate: FreeRewardsOnPad off", waitFor(function()
		return p:GetAttribute(FreeStation.PAD_ATTR) == false
	end, 3))
	root.CFrame = back
else
	step("a character to walk", false)
end
step("group: not a member", hook:Invoke(p, "group", false).Ok == true)
local r = hook:Invoke(p, "freeRewardsClaim")
step("refused without the group", r.Ok == false and r.Code == "join")
hook:Invoke(p, "group", true)
r = hook:Invoke(p, "freeRewardsClaim")
step("a member claims and is paid", r.Ok == true and (r.Gained or 0) > 0)
step("claimed: the station dims for this player", p:GetAttribute("FreeRewardsClaimed") == true)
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
