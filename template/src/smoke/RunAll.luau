--[[
	Runs every installed feature's Studio smoke script, in start order (a feature after the ones
	it needs). The generated project maps each src/features/<id>/smoke.luau to
	ServerStorage.Smoke.<id> and this file to ServerStorage.Smoke.RunAll.

	Use (Studio, Playing with one player): paste into execute_luau (Server)
	    return require(game.ServerStorage.Smoke.RunAll:Clone())
	It returns a summary line, then one "PASS ..." / "FAIL ..." / "ERROR ..." line per feature.
	(Clone: a ModuleScript runs once per instance, so a fresh clone runs the scripts again.)

	Smoke scripts drive features only through the Dev hook (docs/CONTRACT.md "Smoke scripts").
	Nothing requires this on a live server: it's inert there.
]]

local ServerStorage = game:GetService("ServerStorage")
local Registry = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Generated.Registry)

local folder = ServerStorage:WaitForChild("Smoke")
local lines, pass, fail = {}, 0, 0
for _, id in Registry.features do
	local module = folder:FindFirstChild(id)
	if module and module:IsA("ModuleScript") then
		local ok, res = pcall(require, module:Clone())
		local text = if ok then tostring(res) else "ERROR " .. tostring(res)
		if ok and string.sub(text, 1, 4) == "PASS" then
			pass += 1
		else
			fail += 1
		end
		table.insert(lines, `{id}: {text}`)
	end
end
table.insert(lines, 1, `smoke: {pass} PASS, {fail} not (of {pass + fail})`)
return table.concat(lines, "\n")
