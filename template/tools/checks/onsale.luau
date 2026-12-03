--!nocheck
--[[
	The store's on-sale switch (the vault's Launch Checklist: Phase 1 during the build, Phase 7 at
	launch). Robux items are created OFF SALE on Roblox, so even with their real ids in
	Config/ProductIds a live server must sell nothing until launch: the Shop and every window say
	SOON, the server answers "Coming soon!", and Studio buys free as a TEST.
	Like a feature-flag test: the flag, and every code path that reads it, checked together.
	  1. Config/Store.onSale is LAUNCHED below (false until launch; launch flips both, together
	     with the isForSale PATCH, the checks, a rebuild and a republish)
	  2. StoreMath's rule in every case: live = a real id AND on sale; else SOON live, TEST in
	     Studio; never SOON in Studio
	  3. every item as configured now: SOON live unless live; before launch nothing sells live
	  4. the server prompts Roblox only for a live item (else "Coming soon!" / a Studio TEST), and
	     the Shop asks StoreMath
	  5. no source file decides SOON or TEST from the id alone (a feature's own window is checked
	     to ask StoreMath by that feature's checks)
]]

local LAUNCHED = false -- launch sets this true together with Config/Store.onSale

return function(ctx)
	local check, Loader, shared, fs = ctx.check, ctx.Loader, ctx.shared, ctx.fs
	local O = "onsale: "
	local StoreConfig = Loader.require(shared.Config.Store)
	local StoreMath = Loader.require(shared.Core.StoreMath)

	-- 1. the switch
	check(O .. `Config/Store.onSale is {LAUNCHED} (false until launch: items are off sale on Roblox)`, StoreConfig.onSale == LAUNCHED, StoreConfig.onSale)

	-- 2. the rule, both ways (the switch flipped here and put back)
	local was = StoreConfig.onSale
	local real = { key = "X", id = 123, price = 19 }
	local none = { key = "Y", id = 0, price = 19 }
	for _, on in { false, true } do
		StoreConfig.onSale = on
		check(O .. `StoreMath reads the switch (onSale {on})`, StoreMath.onSale() == on)
		for _, it in { real, none } do
			for _, studio in { false, true } do
				local live = it.id ~= 0 and on
				local tag = `id {it.id}, onSale {on}, studio {studio}`
				check(O .. `live: {tag}`, StoreMath.live(it) == live)
				check(O .. `SOON only on a live server that can't sell it: {tag}`, StoreMath.soon(it, studio) == (not studio and not live))
				check(O .. `TEST only in Studio for an item a live server can't sell: {tag}`, StoreMath.test(it, studio) == (studio and not live))
			end
		end
	end
	StoreConfig.onSale = was
	check(O .. "no item: not live, SOON live, no TEST", not StoreMath.live(nil) and StoreMath.soon(nil, false) and not StoreMath.test(nil, true))

	-- 3. every item as configured now
	local selling = {}
	for _, item in StoreMath.items() do
		local live = item.id ~= 0 and StoreConfig.onSale == true
		check(O .. `{item.key}: SOON live unless it has an id and the store is on sale`, StoreMath.soon(item, false) == not live and not StoreMath.soon(item, true))
		if StoreMath.live(item) then
			table.insert(selling, item.key)
		end
	end
	if not LAUNCHED then
		check(O .. "before launch a live server sells nothing", #selling == 0, table.concat(selling, ", "))
	end

	-- 4. the server and the Shop ask StoreMath
	local store = string.gsub(fs.readFile("src/server/Core/Store.luau"), "\r\n", "\n")
	local promptFn = string.find(store, "local function prompt(", 1, true)
	local gate = promptFn and string.find(store, "if not StoreMath.live(item) then", promptFn, true)
	local market = promptFn and string.find(store, "MarketplaceService:Prompt", promptFn, true)
	check(O .. "the server prompts Roblox only for a live item (else Coming soon! / a Studio TEST)", gate ~= nil and market ~= nil and gate < market)
	local shop = fs.readFile("src/client/Core/UI/ShopWindow.luau")
	check(O .. "the Shop asks StoreMath.soon", string.find(shop, "StoreMath.soon(item, studio)", 1, true) ~= nil)

	-- 5. nothing decides SOON / TEST from the id alone: a line that compares an id with 0 and
	-- talks about Studio or SOON (StudKit, generated, vendored code and checks skipped)
	local SKIP = { StudKit = true, Generated = true, Vendor = true, Packages = true, checks = true }
	local byId = {}
	local function walk(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				if not SKIP[name] then
					walk(path)
				end
			elseif string.sub(name, -5) == ".luau" then
				local n = 0
				for line in string.gmatch(string.gsub(fs.readFile(path), "\r\n", "\n") .. "\n", "([^\n]*)\n") do
					n += 1
					local low = string.lower(line)
					if string.find(line, "id%s*[=~]=%s*0") and (string.find(low, "studio", 1, true) or string.find(low, "soon", 1, true)) then
						table.insert(byId, `{path}:{n}`)
					end
				end
			end
		end
	end
	walk("src")
	check(O .. "no source decides SOON / TEST from the id alone (ask StoreMath.soon / .test)", #byId == 0, table.concat(byId, ", "))
end
