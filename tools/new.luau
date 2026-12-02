--!nocheck
--[[
	Makes a new game from the template: copies template/ (names and currency filled in), adds a
	preset's features, generates, installs React-lua, runs the checks and builds the place.
		lune run new MyGame [--into ../MyGame] [--currency Coins] [--preset base|simulator|none|demo]
		                    [--with a,b] [--no-install] [--no-build] [--force]
	The game lands in ../<Name> (next to StudStart) unless --into says otherwise.
	First line: "new: OK <dir>" or "new: FAILED ...", then each step, then "TODO for the agent".
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Cli = require("./lib/Cli")
local Install = require("./lib/Install")
local Gen = require("../template/tools/lib/Gen")
local Presets = require("../catalog/presets")

local a = Cli.args(process.args, { ["no-install"] = true, ["no-build"] = true, force = true })
local name = a._[1]
if not name or not string.match(name, "^%a[%w]*$") then
	print("usage: lune run new <Name (letters and digits)> [--into dir] [--currency Coins] [--preset base] [--with a,b] [--no-install] [--no-build]")
	process.exit(1)
end
local dest = Cli.abs(a.into or ("../" .. name))
if fs.isDir(dest) and #fs.readDir(dest) > 0 and not a.force then
	print(`new: FAILED ({dest} exists and isn't empty; --force to write into it)`)
	process.exit(1)
end

local cfg = {
	name = name,
	currency = a.currency or "Coins",
	studstart = Cli.ROOT,
	settings = {},
}
local steps = {}
local files = Cli.copyTree(Cli.TEMPLATE, dest, Cli.vars(cfg))
table.insert(steps, `  template  {#files} files -> {dest}`)
fs.writeFile(dest .. "/studstart.json", serde.encode("json", cfg, true) .. "\n")

-- features: the preset + --with
local wanted, skipped = {}, {}
local presetName = a.preset or "none"
local preset = Presets[presetName]
if not preset then
	print(`new: FAILED (no preset "{presetName}"; one of: none, base, simulator, demo)`)
	process.exit(1)
end
local cat = Cli.catalog()
for _, id in preset do
	if cat[id] then
		table.insert(wanted, id)
	else
		table.insert(skipped, id)
	end
end
for id in string.gmatch(a.with or "", "[^,%s]+") do
	table.insert(wanted, id)
end
local todos = Cli.todos(dest, files)
local failed = false
if #wanted > 0 then
	local r = Install.add(dest, wanted, { noChecks = true })
	if #r.missing > 0 then
		print(`new: FAILED (not in the catalog: {table.concat(r.missing, ", ")})`)
		process.exit(1)
	end
	table.insert(steps, `  features  {table.concat(r.added, ", ")}`)
	for _, t in r.todos do
		table.insert(todos, t)
	end
end
if #skipped > 0 then
	table.insert(steps, `  preset "{presetName}": not in the catalog yet, skipped: {table.concat(skipped, ", ")}`)
end
local gen = Gen.run(dest)
table.insert(steps, `  generate  {#gen.features} features, {#gen.problems} problems`)
for _, p in gen.problems do
	failed = true
	table.insert(steps, "  PROBLEM " .. p)
end

if not a["no-install"] then
	local ok, out = Cli.exec("wally", { "install" }, dest)
	table.insert(steps, if ok then "  wally     installed React-lua" else "  wally     FAILED (run `wally install` in the game): " .. string.sub(out, 1, 200))
end
local okc, outc = Cli.exec("lune", { "run", "check" }, dest)
failed = failed or not okc
table.insert(steps, "  " .. (Cli.summary(outc, "check:") or ("check FAILED to run: " .. string.sub(outc, 1, 300))))
if not okc then
	for line in string.gmatch(outc, "[^\r\n]+") do
		if string.sub(line, 1, 4) == "FAIL" then
			table.insert(steps, "    " .. line)
		end
	end
end
if not a["no-build"] then
	if fs.isDir(dest .. "/Packages") then
		Cli.ensureDir(dest .. "/build")
		local okb, outb = Cli.exec("rojo", { "build", "-o", `build/{name}.rbxl` }, dest)
		failed = failed or not okb
		table.insert(steps, if okb then `  build     build/{name}.rbxl` else "  build     FAILED: " .. string.sub(outb, 1, 300))
	else
		table.insert(steps, "  build     skipped (no Packages: run `wally install`, then `rojo build -o build/<Name>.rbxl`)")
	end
end

print(`new: {if failed then "FAILED" else "OK"} {dest}`)
for _, s in steps do
	print(s)
end
print(if #todos > 0 then `TODO for the agent ({#todos}):` else "TODO for the agent: none")
for _, t in todos do
	print("  " .. t)
end
process.exit(if failed then 1 else 0)
