--[[
	The Dev Gallery's server side: Dev actions only (the Dev panel and the command bar hook, so
	Studio or Config/Game.admins; Core/Dev gates them). Nothing exists until a dev first goes
	there: then a plain floor far off the map (GalleryLayout.ORIGIN). Each dev's own client draws
	the displays on it (client/GalleryClient); normal players' clients never do.

	  galleryGo       build the floor (once), move the player onto its front edge
	  galleryBack     move the player back to the spawn
	  galleryGiveAll  give one of every item: each source's give (pets: petsAll; inventory: one of
	                  each), each own item's give (or GalleryItems.give); says what it couldn't give
	  galleryTour     (value = the page, 1 by default) go there, then the player's client films
	                  that page of the tour (client/GalleryTour, 12 items a page) for the contact
	                  sheet: returns { Ok, Page, Pages, From, To, Count, Total, Seconds } (Seconds:
	                  how long it films; record each page with Studio's video_capture)
]]

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Core.World)
local GalleryItems = require(Shared.Features.devgallery.GalleryItems)
local GalleryLayout = require(Shared.Features.devgallery.GalleryLayout)

local GalleryService = {}

GalleryService.FOLDER = "DevGallery"
GalleryService.TOUR_ATTR = "GalleryTour" -- player attribute: a new number = film the tour now

local function base(): CFrame
	local o = GalleryLayout.ORIGIN
	return CFrame.new(o.x, o.y, o.z)
end

local function ensureFloor(): BasePart
	local folder = Workspace:FindFirstChild(GalleryService.FOLDER)
	if folder and folder:FindFirstChild("Floor") then
		return folder.Floor
	end
	folder = folder or Instance.new("Folder")
	folder.Name = GalleryService.FOLDER
	local n = #GalleryItems.list()
	local f = GalleryLayout.floor(n)
	local p = Instance.new("Part")
	p.Name = "Floor"
	p.Anchored = true
	p.Size = Vector3.new(f.w, 2, f.d)
	-- (the floor's top is the gallery's y)
	p.CFrame = base() * CFrame.new(0, -1, f.cz)
	p.Color = Color3.fromHex("#5A6270") -- (dark grey: bright models and white labels read on it)
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Count", n)
	p.Parent = folder
	folder.Parent = Workspace
	return p
end

local function move(player: Player, cf: CFrame): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum) then
		return false
	end
	if hum.SeatPart then
		hum.Sit = false
	end
	char:PivotTo(cf)
	return true
end

local function go(player: Player): boolean
	ensureFloor()
	-- (the floor's front edge, looking down the rows)
	local at = base() * CFrame.new(0, 4, 4)
	return move(player, CFrame.lookAt(at.Position, at.Position + Vector3.new(0, 0, 1)))
end

function GalleryService.Start(ctx: any)
	ctx.Dev.register("galleryGo", function(player)
		if not go(player) then
			return { Ok = false, Reason = "no character" }
		end
		return { Ok = true }
	end)

	ctx.Dev.register("galleryBack", function(player)
		local spawn = World.placeOr("game", "spawn", 0, 20)
		if not move(player, CFrame.new(spawn.center + Vector3.new(0, 4, 0))) then
			return { Ok = false, Reason = "no character" }
		end
		return { Ok = true }
	end)

	ctx.Dev.register("galleryGiveAll", function(player)
		local given, skipped = 0, {}
		for _, s in GalleryItems.sources do
			if #s.list() > 0 then
				local ok, n = pcall(s.give, player, ctx)
				if ok and type(n) == "number" then
					given += n
				else
					table.insert(skipped, `{s.id} ({if ok then "gave nothing" else tostring(n)})`)
				end
			end
		end
		for _, it in GalleryItems.own do
			local give = it.give or (GalleryItems.give and function(p, c)
				return (GalleryItems.give :: any)(p, it, c)
			end)
			if give then
				local ok, err = pcall(give, player, ctx)
				if ok then
					given += 1
				else
					table.insert(skipped, `{it.id} ({tostring(err)})`)
				end
			else
				table.insert(skipped, it.id)
			end
		end
		return {
			Ok = #skipped == 0,
			Count = given,
			Skipped = skipped,
			Reason = if #skipped > 0 then `no giver for: {table.concat(skipped, ", ")} (GalleryItems.give)` else nil,
		}
	end)

	ctx.Dev.register("galleryTour", function(player, value)
		if not go(player) then
			return { Ok = false, Reason = "no character" }
		end
		local n = #GalleryItems.list()
		local pages = GalleryLayout.pages(n)
		local page = math.clamp(math.floor(tonumber(value) or 1), 1, pages)
		local from, to = GalleryLayout.page(n, page)
		local _, total = GalleryLayout.tour(to - from + 1)
		-- ("<page>:<token>": a new value each time, so the same page can be filmed again)
		player:SetAttribute(GalleryService.TOUR_ATTR, `{page}:{os.clock()}`)
		return { Ok = true, Page = page, Pages = pages, From = from, To = to, Count = to - from + 1, Total = n, Seconds = total }
	end)
end

return GalleryService
