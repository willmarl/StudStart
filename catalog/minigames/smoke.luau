--[[
	The Mini Games' Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
	while Playing with one player; it returns "PASS ..." or "FAIL ...". It drives the server half
	through the Dev hook and the feature's own remotes' handlers (a real run: Start, wait, Finish).
	The client half (the window, the games, the avatar) is a look in Studio: from the Client
	context, game.Players.LocalPlayer.PlayerGui.MinigamesApi:Invoke("play", "SpikeDash").
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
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
step("the arcade is built", workspace:FindFirstChild("Arcade", true) ~= nil)
for _, name in { "StartMinigame", "FinishMinigame", "GetMinigames", "GetMinigameTop", "MinigameRig" } do
	step(`remote {name}`, Remotes:FindFirstChild(name) ~= nil)
end
step("minigamesNewDay", hook:Invoke(p, "minigamesNewDay").Ok == true)
task.wait(0.3)
step("MinigameLeft = 15", p:GetAttribute("MinigameLeft") == 15)
step("minigamesGo", hook:Invoke(p, "minigamesGo").Ok == true)
task.wait(0.5)
-- a real run through the server's Start and Finish (the Dev action ages it 30 s for the clamp)
local f = hook:Invoke(p, "minigamesRun", "SpikeDash:60")
step(`a run scoring 60: rewarded {tostring(f.Rewarded)}, best {tostring(f.Best)}`, f.Ok == true and f.Best == 60 and f.Rewarded == true and #(f.Lines or {}) == 1)
task.wait(0.2)
step("MinigameBestSpikeDash = 60", p:GetAttribute("MinigameBestSpikeDash") == 60)
step("MinigameLeft = 14 (one rewarded run used)", p:GetAttribute("MinigameLeft") == 14)
step("a token is spent once", hook:Invoke(p, "minigamesFinish", f.Token).Ok == false)
task.wait(1.2) -- (MinStartGap between two Starts)
local absurd = hook:Invoke(p, "minigamesRun", "SpikeDash:999999")
step(`an absurd score is rejected ({tostring(absurd.Reason)})`, absurd.Ok == false and absurd.Reason == "That score isn't possible")
step("minigamesCap", hook:Invoke(p, "minigamesCap").Ok == true)
step("minigamesNewDay (restore)", hook:Invoke(p, "minigamesNewDay").Ok == true)
local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
