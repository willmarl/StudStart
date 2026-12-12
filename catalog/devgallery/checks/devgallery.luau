--!nocheck
-- The Dev Gallery's checks: every registered item (own + sources) has a unique id and a name, its
-- icon resolves, its model builds with a part that draws, fits its cell and, seated on its
-- plinth, touches it (Shared/Core/Ground); the displays don't overlap and stand on the floor far
-- off the map; the camera framing, the tour's timeline, the slate finder and the crop; and the
-- wiring (Dev actions only, drawn only for devs).
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

return function(ctx)
	local check, Loader, shared, fs, dir = ctx.check, ctx.Loader, ctx.shared, ctx.fs, ctx.dir
	local F = shared.Features.devgallery
	local GalleryItems = Loader.require(F.GalleryItems)
	local GalleryLayout = Loader.require(F.GalleryLayout)
	local GallerySheet = Loader.require(F.GallerySheet)
	local Ground = Loader.require(shared.Core.Ground)
	local World = Loader.require(shared.Core.World)
	local T = "devgallery: "

	------------------------------------------------------------------------ the items
	local items = GalleryItems.list()
	check(T .. "at least one item is registered", #items > 0)
	local seen, bad = {}, {}
	for _, it in items do
		if type(it.id) ~= "string" or not string.match(it.id, "^[%w_%-]+$") or seen[it.id] then
			table.insert(bad, tostring(it.id))
		end
		seen[it.id] = true
		if type(it.name) ~= "string" or it.name == "" then
			table.insert(bad, `{it.id} (no name)`)
		end
	end
	check(T .. "every item has a unique plain id and a name", #bad == 0, table.concat(bad, ", "))
	local icons = {}
	for _, it in items do
		if it.icon ~= nil then
			local img, why = GalleryItems.iconImage(it.icon)
			if not img then
				table.insert(icons, `{it.id}: {why}`)
			end
		end
	end
	check(T .. "every icon is a StudKit icon key or an rbxassetid id", #icons == 0, table.concat(icons, "; "))
	check(T .. "an unknown icon key is caught", GalleryItems.iconImage("no_such_icon_key") == nil and GalleryItems.iconImage("rbxassetid://1") == "rbxassetid://1")
	local srcOk = true
	for _, s in GalleryItems.sources do
		if type(s.id) ~= "string" or type(s.list) ~= "function" or type(s.give) ~= "function" then
			srcOk = false
		end
	end
	check(T .. "every source has an id, a list and a give", srcOk)

	-- every model builds, draws, fits, and sits on its plinth when seated
	local broken, big, grounded, built = {}, {}, {}, 0
	local places = GalleryLayout.places(#items)
	local P = GalleryLayout.PLINTH
	local o = GalleryLayout.ORIGIN
	for i, it in items do
		if not it.build then
			continue
		end
		local ok, m = pcall(it.build)
		if not ok or typeof(m) ~= "Instance" then
			table.insert(broken, `{it.id}: {if ok then "not an Instance" else tostring(m)}`)
			continue
		end
		local lo, hi = GalleryLayout.extents(m)
		if not lo then
			table.insert(broken, `{it.id}: nothing draws`)
			continue
		end
		built += 1
		if not GalleryLayout.fits(hi - lo) then
			table.insert(big, string.format("%s %.1f x %.1f", it.id, hi.X - lo.X, hi.Z - lo.Z))
		end
		local plinth = Instance.new("Part")
		plinth.Name = "Plinth"
		plinth.Size = Vector3.new(P.w, P.h, P.w)
		plinth.CFrame = CFrame.new(o.x + places[i].x, o.y + P.h / 2, o.z + places[i].z)
		GalleryLayout.seat(m, Vector3.new(o.x + places[i].x, o.y + P.h, o.z + places[i].z))
		local hits = Ground.scan({ m }, { supports = { plinth } })
		for _, h in hits do
			table.insert(grounded, `{it.id}: {h}`)
		end
		local lo2, hi2 = GalleryLayout.extents(m)
		local mid = (lo2 + hi2) / 2
		if math.abs(mid.X - plinth.CFrame.Position.X) > 1e-3 or math.abs(mid.Z - plinth.CFrame.Position.Z) > 1e-3 then
			table.insert(grounded, `{it.id}: not centred on its plinth`)
		end
		m:Destroy()
		plinth:Destroy()
	end
	check(T .. "every model builds (in Lune) with a part that draws", #broken == 0, table.concat(broken, "; "))
	check(T .. `every model fits its cell (setting cell = {GalleryLayout.CELL})`, #big == 0, table.concat(big, "; "))
	check(T .. `seated on its plinth, every model touches it (Shared/Core/Ground; {built} models)`, #grounded == 0, table.concat(grounded, "; ", 1, math.min(#grounded, 4)))

	-- seat: a model built anywhere (raised, off to the side) lands on the point
	local m = Instance.new("Model")
	local a = Instance.new("Part")
	a.Size = Vector3.new(2, 4, 2)
	a.CFrame = CFrame.new(50, 30, -20)
	a.Parent = m
	local hb = Instance.new("Part")
	hb.Size = Vector3.new(6, 6, 6)
	hb.Transparency = 1
	hb.CFrame = CFrame.new(50, 25, -20)
	hb.Parent = m
	GalleryLayout.seat(m, Vector3.new(0, 1, 0))
	check(T .. "seat: the bottom of what draws lands on the point (an invisible hitbox doesn't count), anchored", math.abs(a.CFrame.Position.Y - 3) < 1e-4 and math.abs(a.CFrame.Position.X) < 1e-4 and a.Anchored and math.abs(hb.CFrame.Position.Y + 2) < 1e-4)
	m:Destroy()

	------------------------------------------------------------------------ the layout
	local n = math.max(#items, 20)
	local ps = GalleryLayout.places(n)
	local close = {}
	for i = 1, #ps do
		for j = i + 1, #ps do
			if math.abs(ps[i].x - ps[j].x) < GalleryLayout.CELL - 1e-6 and math.abs(ps[i].z - ps[j].z) < GalleryLayout.CELL - 1e-6 then
				table.insert(close, `{i} x {j}`)
			end
		end
	end
	check(T .. `no two displays share a cell ({n} displays)`, #close == 0, table.concat(close, ", "))
	local f = GalleryLayout.floor(n)
	local off = {}
	for i, p in ps do
		local left = p.x + GalleryLayout.BOARD.dx - GalleryLayout.BOARD.w / 2
		local right = p.x + P.w / 2
		if left < -f.w / 2 or right > f.w / 2 or p.z - P.w / 2 - 2 < 0 or p.z + P.w / 2 > f.d then
			table.insert(off, tostring(i))
		end
	end
	check(T .. "every plinth, board and label stands on the floor", #off == 0, table.concat(off, ", "))
	check(T .. "the gallery stands far off the map (past twice the baseplate)", o.x - f.w / 2 > 2 * World.bounds, `{o.x - f.w / 2} vs {2 * World.bounds}`)

	-- the camera: in front of the model (-Z), far enough for its sphere, looking at it
	local lo, hi = Vector3.new(-2, 0, -1), Vector3.new(2, 3, 1)
	local eye, look = GalleryLayout.frame(lo, hi, 16 / 9, 50)
	local radius = (hi - lo).Magnitude / 2
	local centre = (lo + hi) / 2
	check(T .. "the camera frames the model from its front, outside its sphere", eye.Z < centre.Z and (eye - centre).Magnitude > radius / math.tan(math.rad(25)) and (look - eye).Magnitude > 0)
	-- (the model's centre lands left of the screen's middle: the icon panel takes the right)
	local fwd = (look - eye).Unit
	local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
	check(T .. "the model sits left of the screen's middle (the icon panel is on the right)", (centre - eye):Dot(right) < 0)

	------------------------------------------------------------------------ the tour and the sheet
	local tl, total = GalleryLayout.tour(3)
	local TT = GalleryLayout.TOUR
	local kinds = {}
	for _, s in tl do
		table.insert(kinds, if s.kind == "slate" then "S" else tostring(s.i))
	end
	check(T .. "the tour: slate, item, slate ... item, slate", table.concat(kinds, "") == "S1S2S3S" and math.abs(total - (TT.lead + 3 * (TT.slate + TT.hold) + TT.slate)) < 1e-9, table.concat(kinds, ""))

	local pf, pt = GalleryLayout.page(18, 2)
	local _, pageSecs = GalleryLayout.tour(TT.page)
	check(T .. "the tour's pages: 12 items a page, each films inside Studio's 30 s video_capture", GalleryLayout.pages(18) == 2 and pf == 13 and pt == 18 and GalleryLayout.pages(0) == 1 and select(1, GalleryLayout.page(18, 9)) == 13 and pageSecs < 29.5, `{pf}..{pt}, {pageSecs} s`)

	-- the slate finder on a made-up 8x8 recording of that tour at 30 fps (grey, red, a picture)
	local FPS = 30
	local function frame(kind: string, k: number): string
		local px = {}
		for y = 0, 7 do
			for x = 0, 7 do
				if kind == "red" then
					table.insert(px, string.char(240, 20, 15))
				elseif kind == "grey" then
					table.insert(px, string.char(90, 98, 112))
				else
					-- (a picture: a red prop in it doesn't make it a slate)
					table.insert(px, if x < 3 and y < 3 then string.char(250, 10, 10) else string.char((k * 37 + x * 20) % 256, 120, 60))
				end
			end
		end
		return table.concat(px)
	end
	local stream = {}
	local tAt = 0
	local function add(kind: string, secs: number)
		for _ = 1, math.round(secs * FPS) do
			tAt += 1
			table.insert(stream, frame(kind, tAt))
		end
	end
	add("grey", TT.lead)
	for _, s in tl do
		add(if s.kind == "slate" then "red" else "pic", s.dur)
	end
	add("grey", 1)
	local mask = GallerySheet.slateMask(table.concat(stream), 8, 8)
	local holds = GallerySheet.holds(mask, FPS)
	local inside = #holds == 3
	for k, h in holds do
		local t = GallerySheet.pick(h, FPS)
		local item = tl[2 * k]
		if not (t > item.at and t < item.at + item.dur) then
			inside = false
		end
	end
	check(T .. "the slate finder finds every item's hold and picks a frame inside it", inside, `{#holds} holds`)
	check(T .. "a short red flash is not a slate", #GallerySheet.holds({ false, true, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, true, false }, FPS) == 0)

	-- the crop: the red game view inside a grey Studio window (40 x 30, view at 5,3 size 30 x 24)
	local px = {}
	for y = 0, 29 do
		for x = 0, 39 do
			local red = x >= 5 and x < 35 and y >= 3 and y < 27
			table.insert(px, if red then string.char(250, 5, 5) else string.char(60, 60, 64))
		end
	end
	local cx, cy, cw, ch = GallerySheet.redBox(table.concat(px), 40, 30)
	check(T .. "the crop finds the game view (the slate's red box)", cx == 5 and cy == 3 and cw == 30 and ch == 24, `{cx},{cy} {cw}x{ch}`)
	local idx = GallerySheet.index(items, {})
	local rows = 0
	for _ in string.gmatch(idx, "\n| %d+ |") do
		rows += 1
	end
	check(T .. "the index lists every item (MISSING without a frame)", rows == #items and string.find(idx, "MISSING", 1, true) ~= nil)

	------------------------------------------------------------------------ the wiring
	local server = fs.readFile(dir .. "/server/GalleryService.luau")
	local client = fs.readFile(dir .. "/client/GalleryClient.luau")
	local tour = fs.readFile(dir .. "/client/GalleryTour.luau")
	local raw = ctx.Gen.loadManifest(dir .. "/feature.luau")
	local missing = {}
	for _, d in raw.dev or {} do
		if not string.find(server, `ctx.Dev.register("{d.action}"`, 1, true) then
			table.insert(missing, d.action)
		end
	end
	check(T .. "every Dev button has its server action", #missing == 0 and #(raw.dev or {}) == 4, table.concat(missing, ", "))
	check(T .. "the floor is built only inside a Dev action (go)", select(2, string.gsub(server, "\n%s*ensureFloor%(%)\n", "")) == 1 and string.find(server, "local function go", 1, true) ~= nil)
	check(T .. "the displays are drawn only for devs", string.find(client, "if not isDev() then\n\t\treturn", 1, true) ~= nil)
	check(T .. "the tour puts the camera, the UI and the character back", string.find(tour, "cam.CameraType = camType", 1, true) ~= nil and string.find(tour, "restore()", 1, true) ~= nil and string.find(tour, "Color3.fromRGB(255, 0, 0)", 1, true) ~= nil)
	check(T .. "the tour's attribute is the server's (\"<page>:<token>\")", string.find(server, 'TOUR_ATTR = "GalleryTour"', 1, true) ~= nil and string.find(tour, 'ATTR = "GalleryTour"', 1, true) ~= nil and string.find(server, "`{page}:{os.clock()}`", 1, true) ~= nil and string.find(tour, '"^(%d+):"', 1, true) ~= nil)
end
