--[[
	The gallery tour: films every display once for the contact sheet (the feature's CAPTURE.md).
	The server's galleryTour Dev action sets the player attribute GalleryTour ("<page>:<token>");
	this client then runs GalleryLayout.tour over that page (12 items): red slate, item 1, red
	slate, item 2, ..., red slate. An agent records each page with Studio's video_capture (30 s
	at most: hence pages) and the game's `lune run tools/gallery/sheet` cuts one frame per item
	at the slates into contact sheets.

	Each item: the camera frames its model (GalleryLayout.frame: the left 62% of the screen) and a
	panel on the right shows the icon the UI shows for it, big, with its name, id, kind and any
	problem (red). Every other ScreenGui, the core UI, the mouse, the gallery's labels and icon
	boards and the character are hidden while it runs, and put back after.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GalleryLayout = require(Shared.Features.devgallery.GalleryLayout)

local GalleryTour = {}

GalleryTour.ATTR = "GalleryTour"
GalleryTour.running = false

local RED = Color3.fromRGB(255, 0, 0)

local function newText(parent: Instance, y: number, h: number, size: number, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -40, 0, h)
	t.Position = UDim2.new(0, 20, 0, y)
	t.Font = Enum.Font.GothamBold
	t.TextSize = size
	t.TextWrapped = true
	t.TextColor3 = colour
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = parent
	return t
end

-- The tour's own ScreenGui: the slate and the icon panel.
local function makeGui(): (ScreenGui, Frame, any)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GalleryTour"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	gui.ScreenInsets = Enum.ScreenInsets.None
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.fromScale(1, 0)
	panel.Size = UDim2.fromScale(0.38, 1)
	panel.BackgroundColor3 = Color3.fromHex("#1E2229")
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local box = Instance.new("Frame")
	box.Name = "IconBox"
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 70)
	-- (a square in the space between the counter and the info block, whatever the screen size:
	-- Studio's video_capture films at about 672 x 480)
	box.Size = UDim2.new(0.84, 0, 1, -(70 + 250))
	box.BackgroundColor3 = Color3.fromHex("#2B3038")
	box.BorderSizePixel = 0
	box.Parent = panel
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.Parent = box
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromScale(0.9, 0.9)
	icon.Position = UDim2.fromScale(0.05, 0.05)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = box
	local noIcon = newText(box, 0, 0, 24, Color3.fromHex("#FFD27A"))
	noIcon.Size = UDim2.fromScale(1, 1)
	noIcon.Position = UDim2.fromScale(0, 0)
	noIcon.TextXAlignment = Enum.TextXAlignment.Center
	local counter = newText(panel, 16, 40, 28, Color3.fromHex("#AAB4C0"))
	local info = Instance.new("Frame")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.AnchorPoint = Vector2.new(0, 1)
	info.Position = UDim2.fromScale(0, 1)
	info.Size = UDim2.new(1, 0, 0, 240)
	info.Parent = panel
	-- (the name: up to two lines, scaled down to fit; never clipped)
	local name = newText(info, 0, 76, 40, Color3.new(1, 1, 1))
	name.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 40
	cap.Parent = name
	local id = newText(info, 80, 30, 24, Color3.fromHex("#DDE3EA"))
	local kind = newText(info, 112, 30, 24, Color3.fromHex("#AAB4C0"))
	kind.TextScaled = true
	local kindCap = Instance.new("UITextSizeConstraint")
	kindCap.MaxTextSize = 24
	kindCap.Parent = kind
	local notes = newText(info, 146, 80, 22, Color3.fromHex("#FF5A5A"))
	local slate = Instance.new("Frame")
	slate.Name = "Slate"
	slate.BackgroundColor3 = RED
	slate.BorderSizePixel = 0
	slate.Size = UDim2.fromScale(1, 1)
	slate.ZIndex = 100
	slate.Visible = false
	slate.Parent = gui
	return gui, slate, { icon = icon, noIcon = noIcon, counter = counter, name = name, id = id, kind = kind, notes = notes }
end

-- Hides everything but the tour; returns the function that puts it all back.
local function hideAll(gallery: any): () -> ()
	local undo = {}
	local me = Players.LocalPlayer
	local pg = me:FindFirstChildOfClass("PlayerGui")
	for _, g in (pg and pg:GetChildren()) or {} do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "GalleryTour" then
			g.Enabled = false
			table.insert(undo, function()
				g.Enabled = true
			end)
		end
	end
	for _, t in { Enum.CoreGuiType.All } do
		local was = StarterGui:GetCoreGuiEnabled(t)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
		table.insert(undo, function()
			pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, was)
		end)
	end
	local mouse = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false
	table.insert(undo, function()
		UserInputService.MouseIconEnabled = mouse
	end)
	-- (the labels, and every icon board: the panel shows the icon, and a neighbour's board
	-- behind a model would read as its icon)
	for _, x in (gallery.root and gallery.root:GetDescendants()) or {} do
		if (x:IsA("BillboardGui") or x:IsA("SurfaceGui")) and x.Enabled then
			x.Enabled = false
			table.insert(undo, function()
				x.Enabled = true
			end)
		elseif x:IsA("BasePart") and x.Name == "IconBoard" then
			local was = x.LocalTransparencyModifier
			x.LocalTransparencyModifier = 1
			table.insert(undo, function()
				x.LocalTransparencyModifier = was
			end)
		end
	end
	local char = me.Character
	for _, p in (char and char:GetDescendants()) or {} do
		if p:IsA("BasePart") or p:IsA("Decal") then
			local was = (p :: any).LocalTransparencyModifier
			;(p :: any).LocalTransparencyModifier = 1
			table.insert(undo, function()
				(p :: any).LocalTransparencyModifier = was
			end)
		end
	end
	return function()
		for i = #undo, 1, -1 do
			undo[i]()
		end
	end
end

function GalleryTour.run(gallery: any, page: number)
	if GalleryTour.running then
		return
	end
	GalleryTour.running = true
	local t0 = os.clock()
	while not gallery.built and os.clock() - t0 < 30 do
		task.wait(0.2)
	end
	local all = gallery.displays
	if not gallery.built or #all == 0 then
		warn("[DevGallery] tour: the gallery isn't drawn (Dev > Gallery: go first)")
		GalleryTour.running = false
		return
	end
	local from, to = GalleryLayout.page(#all, page)
	local list = {}
	for i = from, to do
		table.insert(list, all[i])
	end
	-- the icons load before the first frame is filmed
	local ids = {}
	for _, d in list do
		if d.image then
			table.insert(ids, d.image)
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, ids)

	local me = Players.LocalPlayer
	local gui, slate, ui = makeGui()
	gui.Parent = me:WaitForChild("PlayerGui")
	local restore = hideAll(gallery)
	local cam = Workspace.CurrentCamera
	local camType, camCF, fov = cam.CameraType, cam.CFrame, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50

	local function show(i: number)
		local d = list[i]
		local size = cam.ViewportSize
		local eye, look = GalleryLayout.frame(d.lo, d.hi, size.X / math.max(size.Y, 1), cam.FieldOfView)
		cam.CFrame = CFrame.lookAt(eye, look)
		ui.counter.Text = `{from + i - 1} / {#all}`
		ui.name.Text = d.item.name
		ui.id.Text = d.item.id
		ui.kind.Text = `{d.item.kind or ""}{if d.model then "" else " | icon only"}`
		ui.notes.Text = table.concat(d.notes, "\n")
		ui.icon.Image = d.image or ""
		ui.noIcon.Text = if d.image then "" else (d.why or "no icon")
	end

	-- first frame: item 1 framed (the lead), then the timeline; deadlines on one clock, no drift
	show(1)
	local timeline = GalleryLayout.tour(#list)
	local start = os.clock()
	for k, step in timeline do
		local wait = start + step.at - os.clock()
		if wait > 0 then
			task.wait(wait)
		end
		if step.kind == "slate" then
			-- (the next item is framed behind the slate: its hold starts already drawn)
			slate.Visible = true
			local nextItem = timeline[k + 1]
			if nextItem and nextItem.kind == "item" then
				show(nextItem.i)
			end
		else
			slate.Visible = false
		end
	end
	task.wait(GalleryLayout.TOUR.slate)
	slate.Visible = false
	gui:Destroy()
	cam.CameraType = camType
	cam.CFrame = camCF
	cam.FieldOfView = fov
	restore()
	GalleryTour.running = false
end

function GalleryTour.Start(gallery: any)
	local me = Players.LocalPlayer
	me:GetAttributeChangedSignal(GalleryTour.ATTR):Connect(function()
		local v = me:GetAttribute(GalleryTour.ATTR)
		local page = tonumber(string.match(tostring(v), "^(%d+):")) or 1
		task.spawn(GalleryTour.run, gallery, page)
	end)
end

return GalleryTour
