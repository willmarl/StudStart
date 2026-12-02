--!nocheck
--[[
	Runs one of a game's own commands from the StudStart folder (generate, doctor, check,
	check-one), so an agent can stay in one folder:
		lune run generate --into ../MyGame
		lune run doctor --into ../MyGame [--launch]
	Used by .lune/generate.luau and .lune/doctor.luau.
]]

local process = require("@lune/process")
local Cli = require("./lib/Cli")

return function(command: string)
	local a = Cli.args(process.args, { launch = true })
	local gameDir = Cli.abs(a.into or ".")
	Cli.gameConfig(gameDir)
	local argv = { "run", command }
	for _, x in a._ do
		table.insert(argv, x)
	end
	if a.launch then
		table.insert(argv, "--launch")
	end
	local ok, out = Cli.exec("lune", argv, gameDir)
	print((string.gsub(out, "%s+$", "")))
	process.exit(if ok then 0 else 1)
end
