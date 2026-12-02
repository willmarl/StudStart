--[[
	The wheel's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel "Server")
	while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives the feature only
	through the Dev hook: spinReady, spins, spinNow (the remote's own code), spinPityNext, paidRandom.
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

step("spinReady", hook:Invoke(p, "spinReady").Ok == true)
task.wait(0.2)
step("SpinsReady badge >= 1", (p:GetAttribute("SpinsReady") or 0) >= 1)
local r = hook:Invoke(p, "spinNow")
step("a free spin lands on a slice", r.Ok == true and type(r.Index) == "number" and r.Kind == "free")
step("spins +5", hook:Invoke(p, "spins", 5).Ok == true)
local s = hook:Invoke(p, "spinState").Spin
step("banked >= 5", s and s.Banked >= 5)
step("spinPityNext", hook:Invoke(p, "spinPityNext").Ok == true)
r = hook:Invoke(p, "spinNow")
step("pity gives the MEGA PRIZE", r.Ok == true and r.Id == "mega" and r.Kind == "banked")
step("paidRandom off hides the packs", hook:Invoke(p, "paidRandom", false).Allowed == false and p:GetAttribute("PaidRandomOk") == false)
step("paidRandom on", hook:Invoke(p, "paidRandom", true).Allowed == true)

local all = true
for _, line in out do
	if string.sub(line, 1, 2) == "NO" then
		all = false
	end
end
return (if all then "PASS " else "FAIL ") .. table.concat(out, "; ")
