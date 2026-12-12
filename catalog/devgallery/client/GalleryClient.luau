--[[
	The Dev Gallery's client side: once the server has built the gallery floor (a dev pressed
	Dev > "Gallery: go"), a dev's client draws one display per item on it (GalleryItems.list(), in
	GalleryLayout.places order): a plinth with the item's model seated on it, a board on the
	model's left with the icon the UI shows for it, and a label (name, id | kind). Only for devs
	(Studio or Config/Game.admins); normal players' clients draw nothing.

	A RED label is a problem to fix: the model failed to build, it's too big for its cell, or its
	icon key is unknown. The tour for the contact sheet (client/GalleryTour) films these displays.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local GalleryItems = require(Shared.Features.devgallery.GalleryItems)
local GalleryLayout = require(Shared.Features.devgallery.GalleryLayout)
local GalleryTour = require(script.Parent.GalleryTour)

local GalleryClient = {}

GalleryClient.displays = {} :: { any } -- { item, model?, lo, hi, notes, image? } in order (the tour reads them)
GalleryClient.built = false

local function isDev(): boolean
	local me = Players.LocalPlayer
	return RunService:IsStudio() or (me ~= nil and table.find(Game.admins, me.UserId) ~= nil)
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(colour)
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function text(parent: Instance, y: number, h: number, s: string, size: number, colour: Color3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, h)
	t.Position = UDim2.fromOffset(0, y)
	t.Font = Enum.Font.GothamBold
	t.Text = s
	t.TextSize = size
	t.TextScaled = false
	t.TextWrapped = true
	t.TextColor3 = colour
	t.TextStrokeTransparency = 0.4
	t.Parent = parent
end

local function label(parent: Instance, at: CFrame, title: string, sub: string, bad: boolean)
	local anchor = part(parent, "Label", Vector3.new(0.2, 0.2, 0.2), at, "#FFFFFF")
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 56)
	bb.StudsOffset = Vector3.new(0, 1.5, 0)
	bb.MaxDistance = 70
	bb.Parent = anchor
	text(bb, 0, 28, title, 20, if bad then Color3.fromHex("#FF5A5A") else Color3.new(1, 1, 1))
	text(bb, 28, 26, sub, 14, if bad then Color3.fromHex("#FFB0B0") else Color3.fromHex("#DDE3EA"))
end

-- The board beside the model: the icon the UI shows for the item, and its name.
local function board(parent: Instance, cf: CFrame, item: any, image: string?, why: string?)
	local B = GalleryLayout.BOARD
	local p = part(parent, "IconBoard", Vector3.new(B.w, B.h, 0.4), cf, "#2B3038")
	p.CanCollide = false
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0
	sg.Parent = p
	local W = B.w * 50
	if image then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = image
		img.ScaleType = Enum.ScaleType.Fit
		img.Size = UDim2.fromOffset(W - 60, W - 60)
		img.Position = UDim2.fromOffset(30, 16)
		img.Parent = sg
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(W, 80)
	holder.Position = UDim2.fromOffset(0, W - 40)
	holder.Parent = sg
	text(holder, 0, 34, item.name, 30, Color3.new(1, 1, 1))
	text(holder, 34, 40, image and (item.icon or "") or (why or ""), 20, if image then Color3.fromHex("#AAB4C0") else Color3.fromHex("#FFD27A"))
end

local function build(floor: BasePart)
	if GalleryClient.built then
		return
	end
	local o = GalleryLayout.ORIGIN
	local base = CFrame.new(o.x, o.y, o.z)
	local root = Instance.new("Model")
	root.Name = "GalleryArt"
	local items = GalleryItems.list()
	local places = GalleryLayout.places(#items)
	local P = GalleryLayout.PLINTH
	local out = {}
	for i, item in items do
		local at = places[i]
		local m = Instance.new("Model")
		m.Name = string.format("%03d_%s", i, item.id)
		local notes = {}
		local plinth = part(m, "Plinth", Vector3.new(P.w, P.h, P.w), base * CFrame.new(at.x, P.h / 2, at.z), "#9AA5B4")
		local top = (base * CFrame.new(at.x, P.h, at.z)).Position
		local model: Model? = nil
		if item.build then
			local ok, res = pcall(item.build)
			if ok and typeof(res) == "Instance" then
				model = res
				res.Name = "Model"
				GalleryLayout.seat(res, top)
				res.Parent = m
			else
				table.insert(notes, `build failed: {if ok then "not a model" else tostring(res)}`)
			end
		end
		local lo, hi = nil, nil
		if model then
			lo, hi = GalleryLayout.extents(model)
			if lo and hi and not GalleryLayout.fits(hi - lo) then
				table.insert(notes, "too big for its cell (setting cell)")
			end
			if not lo then
				table.insert(notes, "nothing in it draws")
			end
		end
		if not (lo and hi) then
			-- (no model: the camera frames the plinth and the board)
			lo, hi = plinth.Position - plinth.Size / 2, plinth.Position + plinth.Size / 2 + Vector3.new(0, 3, 0)
		end
		local image, why = GalleryItems.iconImage(item.icon)
		if item.icon ~= nil and not image then
			table.insert(notes, why :: string)
		end
		local B = GalleryLayout.BOARD
		board(m, base * CFrame.new(at.x + B.dx, B.h / 2, at.z), item, image, why)
		local bad = #notes > 0
		local sub = if bad then table.concat(notes, "; ") else `{item.id} | {item.kind or ""}{if model then "" else " | icon only"}`
		label(m, base * CFrame.new(at.x, P.h, at.z - P.w / 2 - 1), item.name, sub, bad)
		m.Parent = root
		table.insert(out, { item = item, model = model, lo = lo, hi = hi, notes = notes, image = image, why = why, display = m })
		if bad then
			warn(`[DevGallery] {item.id}: {table.concat(notes, "; ")}`)
		end
	end
	root.Parent = floor.Parent
	GalleryClient.displays = out
	GalleryClient.root = root
	GalleryClient.built = true
end

function GalleryClient.Start(_ctx: any)
	if not isDev() then
		return
	end
	local function watch(folder: Instance)
		local floor = folder:WaitForChild("Floor", 30)
		if floor and floor:IsA("BasePart") then
			build(floor)
		end
	end
	local f = Workspace:FindFirstChild("DevGallery")
	if f then
		task.spawn(watch, f)
	end
	Workspace.ChildAdded:Connect(function(c)
		if c.Name == "DevGallery" then
			task.spawn(watch, c)
		end
	end)
	GalleryTour.Start(GalleryClient)
end

return GalleryClient
