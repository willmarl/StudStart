-- `lune run remove <id...>` from the game folder: forwards to StudStart's remove (the path in
-- studstart.json), with --into this game.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local cfg = serde.decode("json", fs.readFile("studstart.json"))
local argv = { "run", "remove" }
for _, a in process.args do
	table.insert(argv, a)
end
table.insert(argv, "--into")
table.insert(argv, process.cwd)
local res = process.exec("lune", argv, { cwd = cfg.studstart, shell = true })
print((string.gsub((res.stdout or "") .. (res.stderr or ""), "%s+$", "")))
process.exit(if res.ok then 0 else 1)