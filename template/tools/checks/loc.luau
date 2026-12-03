--!nocheck
--[[
	Localization (shared/Core/Loc, docs/localization.md): every Text table loads and holds only
	well-formed entries; every Loc.t / Loc.forPlayer key in src exists; every entry is used;
	Loc.format fills {1} / {name}; the fit helpers shrink and wrap; the CSV for the cloud table is
	current (docs/loc/<Game>-source.csv: `lune run tools/loc/export`, or `lune run generate`).
]]

return function(ctx)
	local check = ctx.check
	local fs = ctx.fs
	local LocTables = ctx.LocTables
	local L = "loc: "

	local entries, errors = LocTables.all()
	check(L .. "every Text table loads", #errors == 0, table.concat(errors, "; "))

	local byKey = {}
	local bad = {}
	for _, e in entries do
		byKey[e.key] = e
		local src = e.source
		if type(src) ~= "string" or src == "" then
			table.insert(bad, e.key .. ": no source")
		else
			if not string.match(e.name, "^[%a][%w_]*$") then
				table.insert(bad, e.key .. ": the name is not a plain identifier")
			end
			local _, opens = string.gsub(src, "{", "")
			local _, closes = string.gsub(src, "}", "")
			if opens ~= closes then
				table.insert(bad, e.key .. ": unbalanced braces")
			end
			-- a keyed entry exists for a changing part: fixed text stays a plain string
			if not string.find(src, "{[%w_]+[^}]*}") then
				table.insert(bad, e.key .. ": no {parameter} (fixed text needs no key)")
			end
			-- a {{setting}} left unsubstituted means the feature's copy missed a setting
			if string.find(src, "{{", 1, true) then
				table.insert(bad, e.key .. ": an unfilled {{setting}}")
			end
			if src ~= string.gsub(src, "^%s+", "") or src ~= string.gsub(src, "%s+$", "") then
				table.insert(bad, e.key .. ": leading or trailing space")
			end
		end
	end
	check(L .. "Text entries are well formed", #bad == 0, table.concat(bad, "; "))

	local uses = LocTables.uses()
	local missing, used = {}, {}
	for _, u in uses do
		used[u.key] = true
		if not byKey[u.key] then
			table.insert(missing, `{u.key} ({u.file}:{u.line})`)
		end
	end
	check(L .. "every key used in src exists", #missing == 0, table.concat(missing, "; "))
	local unused = {}
	for _, e in entries do
		if not used[e.key] then
			table.insert(unused, e.key)
		end
	end
	check(L .. "every Text entry is used", #unused == 0, table.concat(unused, "; "))

	-- the formatter (the English fallback)
	local Loc = ctx.Loader.require(ctx.shared.Core.Loc)
	check(L .. "format positional", Loc.format("+{1} Coins", { "34" }) == "+34 Coins")
	check(L .. "format named + spec", Loc.format("Day {day:int} of {n}", { day = 3, n = 7 }) == "Day 3 of 7")
	check(L .. "format leaves a missing arg", Loc.format("Lv {1}", {}) == "Lv {1}")
	check(L .. "an unknown key returns the key", Loc.t("core.__nope") == "core.__nope")
	for _, e in entries do
		if Loc.source(e.key) ~= e.source then
			check(L .. e.key .. " loads in the game tree (Shared.Config.Text / Shared.Features.<id>.Text)", false)
			break
		end
	end

	-- the fit helpers (a German-length sentence in a narrow box)
	local long = "Tägliche Belohnung abholen und weiterspielen"
	local s = Loc.fitSize(long, 40, 300, 14)
	check(L .. "fitSize shrinks a long line", s < 40 and s >= 14, s)
	check(L .. "fitSize keeps a short line", Loc.fitSize("OK", 40, 300, 14) == 40)
	local size, wrap = Loc.fitLines(long, 40, 300, 80, 24)
	check(L .. "fitLines wraps instead of going under the floor", wrap == true and size >= 24 and size <= 40, `{size} {wrap}`)

	-- the CSV for the cloud table is current
	local csv = LocTables.csv(entries)
	local path = LocTables.csvPath()
	local have = if fs.isFile(path) then fs.readFile(path) else ""
	check(L .. `the CSV export is current ({path}: lune run tools/loc/export)`, have == csv)
end
