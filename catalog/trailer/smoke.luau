--[[
	The trailer director's Studio smoke test. Paste into the Studio MCP `execute_luau` (datamodel
	"Server") while Playing with one player; it returns "PASS ..." or "FAIL ...". Drives only the
	Dev hook and the agent's attribute trigger: trailerCheck, trailerPlay (a bad id, then S01 end
	to end with the real client: red slate, setup, roll, end slate), a second shot refused while
	one runs, the TrailerPlay attribute (S01 again: the same save), trailer mode (on after a
	shot, off with trailerMode false), trailerStop. With Studio API access ON the director must
	refuse every shot (that is the pass).
]]

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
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
local failed = false
local function step(name, ok, info)
	failed = failed or not ok
	table.insert(out, (if ok then "ok " else "NO ") .. name .. (if ok or info == nil then "" else ` ({tostring(info)})`))
end
local function waitShot(limit)
	local t = os.clock()
	task.wait(0.2)
	while p:GetAttribute("TrailerShot") ~= nil and os.clock() - t < limit do
		task.wait(0.25)
	end
	return tostring(p:GetAttribute("TrailerLast"))
end

local c = hook:Invoke(p, "trailerCheck")
step("trailerCheck answers", type(c) == "table" and c.Ok == true, c and c.Reason)
step("this place films shots", type(c.Shots) == "table" and #c.Shots >= 1, c.Shots and #c.Shots)
local r = hook:Invoke(p, "trailerPlay", "S99")
step("an unknown shot is refused", r.Ok == false, r.Reason)

local first = c.Shots and c.Shots[1]
if c.Store == "Access" then
	r = hook:Invoke(p, "trailerPlay", first)
	step("Studio API access ON: every shot is refused", r.Ok == false and string.find(tostring(r.Reason), "API access") ~= nil, r.Reason)
elseif first then
	-- the baseline: the save under the slate (after PRELUDE + setup, before any gameplay; the
	-- shot itself is real gameplay and may earn things)
	local function underSlate()
		task.wait(1.2)
		return hook:Invoke(p, "save", "{{currency}}").Value
	end
	hook:Invoke(p, "coins", 777)
	r = hook:Invoke(p, "trailerPlay", first)
	step(`{first} starts`, r.Ok == true, r.Reason)
	step("the trailer flag is set while it runs", p:GetAttribute("TrailerShot") == first)
	local busy = hook:Invoke(p, "trailerPlay", first)
	step("a second shot waits for the first", busy.Ok == false, busy.Reason)
	local cash1 = underSlate()
	local last = waitShot(60)
	step(`{first} ran end to end (slate, setup, roll, end slate)`, string.sub(last, 1, #first + 3) == `{first} ok`, last)
	step(`{first}'s setup had no warnings`, string.find(last, "warnings", 1, true) == nil, last)
	step("the flag is cleared after the shot", p:GetAttribute("TrailerShot") == nil)
	step("trailer mode is on after a shot (the music stays off)", hook:Invoke(p, "trailerCheck").Mode == true)
	hook:Invoke(p, "coins", 1234)
	-- the agent's trigger (what a recording script does from a task.spawn)
	Workspace:SetAttribute("TrailerPlay", first)
	task.wait(0.2)
	step("the TrailerPlay attribute starts a shot and is cleared", Workspace:GetAttribute("TrailerPlay") == nil and p:GetAttribute("TrailerShot") == first,
		tostring(p:GetAttribute("TrailerLast")))
	local cash2 = underSlate()
	last = waitShot(60)
	step(`{first}'s retake ran clean`, string.sub(last, 1, #first + 3) == `{first} ok` and string.find(last, "warnings", 1, true) == nil, last)
	step("the retake starts from the first take's save (PRELUDE)", cash1 ~= nil and cash1 == cash2, `{tostring(cash1)} {tostring(cash2)}`)
	local m = hook:Invoke(p, "trailerMode", false)
	step("Trailer: music back ends trailer mode", m.Ok == true and m.Mode == false and hook:Invoke(p, "trailerCheck").Mode == false)
	local s = hook:Invoke(p, "trailerStop")
	step("trailerStop answers with nothing running", s.Ok == true and s.Stopped == nil)
end

return (if failed then "FAIL " else "PASS ") .. table.concat(out, "; ")
