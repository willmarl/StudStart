--!nocheck
--[[
	The hard rules as checks (tools/doctor). Each finding: { level = "fail" | "warn", rule, where, fix }.
	  emoji        no emoji anywhere in src/ (UI text, configs, comments shipped in strings)
	  flat-image   StudKit Core/Assets never shadows a Core/Icons key with a different (flat) image
	  prices       every Robux item ends in 9 (from R$ 19), named, packs cheaper per unit as they grow
	  generated    the Registry / project file match the manifests (else: lune run generate)
	  product-id   items still at id 0 (warn; fail with --launch)
	  off-sale     Config/Store.onSale still false (warn; fail with --launch)
	  todo         `TODO(agent)` markers left (warn; fail with --launch)
	  theme        a feature's skin (manifest `skin`, e.g. the mini games' shared/MinigameSkin)
	               still the catalog's default look: `themed` not true (warn; fail with
	               --launch). A game's features take the game's own theme (CONTRACT "Skins")
	  conflict, control-char, private-address
	               merge conflict markers, stray control bytes, private IPs and .local host
	               names in the tracked files (tools/lib/Hygiene)
	  places       every place mounts the shared code the first place mounts (tools/lib/Places)
	Run from the game folder (paths relative to it).
]]

local fs = require("@lune/fs")
local Loader = require("./Loader")
local Gen = require("./Gen")
local Checks = require("./Checks")
local Hygiene = require("./Hygiene")
local Places = require("./Places")

local Doctor = {}

local function walk(dir: string, fn: (string) -> ())
	for _, name in fs.readDir(dir) do
		local full = dir .. "/" .. name
		if fs.isDir(full) then
			walk(full, fn)
		elseif string.match(name, "%.luau$") then
			fn(full)
		end
	end
end

-- Emoji: pictographs, dingbats, symbols & arrows ranges, variation selector 16.
local function hasEmoji(line: string): boolean
	local ok, found = pcall(function()
		for _, cp in utf8.codes(line) do
			if (cp >= 0x1F000 and cp <= 0x1FAFF) or (cp >= 0x2600 and cp <= 0x27BF) or cp == 0xFE0F or (cp >= 0x2B00 and cp <= 0x2BFF) then
				return true
			end
		end
		return false
	end)
	return ok and found
end

local function idsOf(path: string): { [string]: string }
	local out = {}
	if not fs.isFile(path) then
		return out
	end
	for k, id in string.gmatch(fs.readFile(path), "\n%s*([%w_]+)%s*=%s*\"(rbxassetid://%d+)\"") do
		out[k] = id
	end
	return out
end

function Doctor.run(opts: any?): { any }
	local o = opts or {}
	local found = {}
	local function add(level, rule, where, fix)
		table.insert(found, { level = level, rule = rule, where = where, fix = fix })
	end

	walk("src", function(path)
		local n = 0
		for line in string.gmatch(fs.readFile(path) .. "\n", "([^\n]*)\n") do
			n += 1
			if hasEmoji(line) then
				add("fail", "emoji", `{path}:{n}`, "use a StudKit icon key (icon = \"gift\") or plain words")
			end
			if string.find(line, "TODO(agent)", 1, true) then
				add(if o.launch then "fail" else "warn", "todo", `{path}:{n}`, (string.gsub(line, "^%s*", "")))
			end
		end
	end)

	local kit = "src/shared/UI/StudKit/Core"
	local assets, icons = idsOf(kit .. "/Assets.luau"), idsOf(kit .. "/Icons.luau")
	for k, id in assets do
		if icons[k] and icons[k] ~= id then
			add("fail", "flat-image", `{kit}/Assets.luau: {k}`, `set Assets.{k} = Icons.{k} ({icons[k]}): Icon looks in Assets first`)
		end
	end

	local ok, stale = Gen.fresh(".")
	if not ok then
		add("fail", "generated", table.concat(stale, ", "), "lune run generate")
	end

	local shared = Checks.sharedTree()
	local okStore, StoreMath = pcall(Loader.require, shared.Core.StoreMath)
	if okStore then
		for _, p in StoreMath.problems() do
			add("fail", "prices", p, "prices end in 9 (R$ 19, 29, 49, 99...); bigger packs cheaper per unit")
		end
		for _, item in StoreMath.items() do
			if item.id == 0 then
				add(if o.launch then "fail" else "warn", "product-id", `{item.kind} {item.key} (R$ {item.price})`, "create it on Roblox, then its id in Config/ProductIds")
			end
		end
		if StoreMath.onSale and not StoreMath.onSale() then
			add(if o.launch then "fail" else "warn", "off-sale", "Config/Store.onSale = false: every item SOON live", "at launch: PATCH isForSale=true, then onSale = true and tools/checks/onsale's LAUNCHED")
		end
	else
		add("fail", "prices", "StoreMath", tostring(StoreMath))
	end

	Hygiene.run(add)
	-- theme: a feature that ships a default look keeps it in its skin until the game reskins it
	local okM, manifests = pcall(Gen.manifests, ".")
	if okM and type(manifests) == "table" then
		local ids = {}
		for id in manifests do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local m = manifests[id]
			local name = type(m.skin) == "string" and string.match(m.skin, "^shared/([%w_]+)$")
			if type(m.skin) == "string" then
				local path = `src/features/{id}/{m.skin}.luau`
				local okS, skin = pcall(function()
					return Loader.require(shared.Features[id][name])
				end)
				if not name or not okS or type(skin) ~= "table" then
					add("fail", "theme", path, `the skin must be a shared module that loads (skin = "shared/<Module>"): {if okS then "not a table" else tostring(skin)}`)
				elseif skin.themed ~= true then
					add(if o.launch then "fail" else "warn", "theme", `{path}: still the catalog's default look`, `reskin the {string.lower(m.name or id)} to this game's theme: {m.skin}.luau (then themed = true)`)
				end
			end
		end
	end
	Places.run(add, if okM and type(manifests) == "table" then manifests else {})
	return found
end

return Doctor
