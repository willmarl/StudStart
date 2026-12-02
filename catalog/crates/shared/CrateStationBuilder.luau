--[[
	Builds the three crate stations from primitive Parts: a cartoony vehicle presenting its
	crate (chunky shapes, safety yellow, studded Plastic bodywork, black/yellow chevron bands,
	smooth tyres and glass). Ported from DigPower's CrateStationBuilder (the code that shipped),
	with the stations' places from Shared/Features/crates/CrateConfig. Pure and deterministic,
	so the Lune checks count its parts and test the opening animation's poses.

	  1 (bronze)  a small forklift holding a wooden crate up on its forks
	  2 (silver)  a wheel loader with a riveted steel crate in its raised bucket
	  3 (gold)    a dump truck with a golden crate in its bed (gem inlays, a glow, sparkles)
	-- TODO(agent): re-theme the vehicles and crates for this game if construction doesn't fit
	-- (keep the contract below: the client animates by it).

	THE CONTRACT (server/CrateService builds, client/CrateStations plays):
	  Model "CrateStation<i>" with the attributes CrateIndex = i and CrateId = the tier's id
	  parts with the attribute Anim move in the opening:
	    "Lift"  the vehicle's moving part (forks / boom + bucket / bed)
	    "Crate" the crate's body (also carried by the lift)
	    "Lid"   the crate's lid (also shaken with the crate, carried by the lift)
	  the crate's body "CrateBody" has an Attachment "Puff" with a ParticleEmitter "Puff" (and a
	  "Burst" for gold): the client Emits them as the lid pops
	  .rig(i), .pose(i, t) -> (liftDelta, shakeDelta, lidDelta): world-space deltas, identity at
	  t <= 0 and t >= .Duration; .PopAt; .center(i) (the crate's centre at rest)
]]

local CrateConfig = require(script.Parent.CrateConfig)

local CrateStationBuilder = {}

local PLASTIC = Enum.Material.Plastic -- (studded: the hub's MaterialVariant)
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

local C = {
	Yellow = Color3.fromHex("#ffc61a"),
	YellowDark = Color3.fromHex("#e09f00"),
	Hazard = Color3.fromHex("#1e1e1e"),
	Tyre = Color3.fromHex("#262626"),
	Hub = Color3.fromHex("#9a9ea6"),
	Steel = Color3.fromHex("#a9adb3"),
	Chrome = Color3.fromHex("#d6dadf"),
	Gunmetal = Color3.fromHex("#5b5d61"),
	Dark = Color3.fromHex("#313235"),
	Seat = Color3.fromHex("#2a2a2a"),
	Glass = Color3.fromHex("#8fd0ff"),
	Beacon = Color3.fromHex("#ff8a1a"),
	Lamp = Color3.fromHex("#fff3c4"),
	-- the crates
	Plank = Color3.fromHex("#c89155"),
	PlankDark = Color3.fromHex("#a8743f"),
	WoodGap = Color3.fromHex("#4a2e16"),
	Batten = Color3.fromHex("#7a4b24"),
	Stencil = Color3.fromHex("#3a2210"),
	Plate = Color3.fromHex("#7f95ab"),
	PlateLight = Color3.fromHex("#a9bccd"),
	PlateDark = Color3.fromHex("#3f4c5a"),
	Rivet = Color3.fromHex("#d5dee8"),
	Gold = Color3.fromHex("#ffbf1f"),
	GoldDeep = Color3.fromHex("#d98a00"),
	GoldPale = Color3.fromHex("#ffe35c"),
	BedSteel = Color3.fromHex("#6e737b"),
	Gem = { Color3.fromHex("#3de8ff"), Color3.fromHex("#ff3d6e"), Color3.fromHex("#5dff7a"), Color3.fromHex("#b45dff") },
}
CrateStationBuilder.Colors = C

-- The vehicles' scale (their parts are written in Scale-1 studs) and each crate's size.
local SCALE = { 1.3, 1.35, 1.3 }
local CRATE_SIZE = { 5, 5.6, 6 }
local LID = 0.45 -- a lid's thickness
CrateStationBuilder.CrateSize = CRATE_SIZE

type Opts = { Class: string?, Material: Enum.Material?, Shape: Enum.PartType?, Solid: boolean?, Anim: string?, Reflectance: number?, Transparency: number? }

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: Opts?): BasePart
	local o: Opts = opts or {}
	local p = Instance.new(o.Class or "Part") :: BasePart
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = o.Material or PLASTIC
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.Shape then
		(p :: Part).Shape = o.Shape
	end
	if o.Reflectance then
		p.Reflectance = o.Reflectance
	end
	if o.Transparency then
		p.Transparency = o.Transparency
	end
	-- only the big shapes collide; the detail is visual
	p.CanCollide = o.Solid == true
	p.CanQuery = o.Solid == true
	p.CanTouch = false
	if p.Material == NEON then
		p.CastShadow = false
	end
	if o.Anim then
		p:SetAttribute("Anim", o.Anim)
	end
	p.Parent = parent
	return p
end

-- A black band on a face with yellow chevron chips; `cf` is the band's
-- centre, its -Z pointing out of the face.
local function chevrons(parent: Instance, cf: CFrame, width: number, height: number, chips: number, anim: string?)
	newPart(parent, "ChevronBand", Vector3.new(width, height, 0.1), cf, C.Hazard, { Anim = anim })
	local gap = width / chips
	for i = 1, chips do
		local x = -width / 2 + gap * (i - 0.5)
		newPart(parent, "Chevron", Vector3.new(height * 0.42, height * 0.8, 0.06), cf * CFrame.new(x, 0, -0.07) * CFrame.Angles(0, 0, math.rad(40)), C.Yellow, { Anim = anim })
	end
end

-- A stencil on a face: an invisible card with a SurfaceGui showing `text`.
local function stencil(parent: Instance, cf: CFrame, size: Vector2, text: string, color: Color3, anim: string?, stroke: Color3?)
	local card = newPart(parent, "Stencil", Vector3.new(size.X, size.Y, 0.05), cf, color, { Transparency = 1, Anim = anim })
	card.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextTransparency = 0.05
	if stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = stroke
		s.Parent = label
	end
	label.Parent = gui
	gui.Parent = card
	return card
end

------------------------------------------------------------------------ crates
-- Each crate is built standing on `base` (its bottom centre, front -Z).
-- Returns the body part (it carries the puff).

local function woodenCrate(parent: Instance, base: CFrame, S: number): BasePart
	local H = S - LID -- the box below the lid
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- the dark core shows through the gaps between the planks
	local body = newPart(parent, "CrateBody", Vector3.new(S - 0.3, H - 0.05, S - 0.3), at(0, H / 2, 0), C.WoodGap, { Anim = "Crate", Solid = true })
	-- three rows of planks, each one part wrapping all four sides
	local gap = 0.22
	local ph = (H - 2 * gap) / 3
	for i = 0, 2 do
		newPart(parent, "Planks", Vector3.new(S - 0.1, ph, S - 0.1), at(0, ph / 2 + i * (ph + gap), 0), if i == 1 then C.PlankDark else C.Plank, { Anim = "Crate" })
	end
	-- darker corner battens, standing a little proud of the planks
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			newPart(parent, "Batten", Vector3.new(0.55, H, 0.55), at(x * (S / 2 - 0.25), H / 2, z * (S / 2 - 0.25)), C.Batten, { Anim = "Crate" })
		end
	end
	-- a diagonal brace across each side
	local span = math.sqrt((S - 0.8) ^ 2 + (H - 0.6) ^ 2)
	local angle = math.atan2(H - 0.6, S - 0.8)
	for _, x in { -1, 1 } do
		newPart(parent, "Brace", Vector3.new(0.12, 0.5, span), at(x * (S / 2 - 0.01), H / 2, 0) * CFrame.Angles(angle * x, 0, 0), C.Batten, { Anim = "Crate" })
	end
	-- the stencilled "?" on the front
	stencil(parent, at(0, H / 2, -(S / 2 - 0.05) - 0.04), Vector2.new(S * 0.62, H * 0.86), "?", C.Stencil, "Crate")
	-- the lid: a plank slab with two battens across it
	newPart(parent, "Lid", Vector3.new(S + 0.1, LID, S + 0.1), at(0, H + LID / 2, 0), C.PlankDark, { Anim = "Lid" })
	for _, z in { -1, 1 } do
		newPart(parent, "LidBatten", Vector3.new(S + 0.12, 0.14, 0.55), at(0, H + LID + 0.05, z * S * 0.28), C.Batten, { Anim = "Lid" })
	end
	return body
end

local function steelCrate(parent: Instance, base: CFrame, S: number): BasePart
	local H = S - LID
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local body = newPart(parent, "CrateBody", Vector3.new(S - 0.2, H - 0.3, S - 0.2), at(0, 0.3 + (H - 0.3) / 2, 0), C.Plate, { Anim = "Crate", Solid = true, Material = METAL })
	newPart(parent, "Skid", Vector3.new(S + 0.05, 0.35, S + 0.05), at(0, 0.175, 0), C.PlateDark, { Anim = "Crate", Material = METAL })
	-- two reinforcing bands round all four sides
	local bands = { H * 0.3, H * 0.74 }
	for _, y in bands do
		newPart(parent, "Band", Vector3.new(S, 0.5, S), at(0, y, 0), C.PlateLight, { Anim = "Crate", Material = METAL })
	end
	-- reinforced corners
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			newPart(parent, "Corner", Vector3.new(0.6, H, 0.6), at(x * (S / 2 - 0.22), H / 2, z * (S / 2 - 0.22)), C.PlateDark, { Anim = "Crate", Material = METAL })
		end
	end
	-- rivets along the bands: three on the front, one each side
	local d = 0.3
	for _, y in bands do
		for i = -1, 1 do
			newPart(parent, "Rivet", Vector3.new(d, d, d), at(i * S * 0.27, y, -S / 2 - 0.02), C.Rivet, { Anim = "Crate", Material = METAL, Shape = Enum.PartType.Ball })
		end
		for _, x in { -1, 1 } do
			newPart(parent, "Rivet", Vector3.new(d, d, d), at(x * (S / 2 + 0.02), y, 0), C.Rivet, { Anim = "Crate", Material = METAL, Shape = Enum.PartType.Ball })
		end
	end
	-- a dark plate with a yellow "?" between the bands
	local plateH = bands[2] - bands[1] - 0.6
	newPart(parent, "Badge", Vector3.new(S * 0.42, plateH, 0.08), at(0, (bands[1] + bands[2]) / 2, -S / 2 + 0.06), C.PlateDark, { Anim = "Crate", Material = METAL })
	stencil(parent, at(0, (bands[1] + bands[2]) / 2, -S / 2 + 0.01), Vector2.new(S * 0.4, plateH * 0.95), "?", C.Yellow, "Crate")
	-- the lid with its handle
	newPart(parent, "Lid", Vector3.new(S + 0.1, LID, S + 0.1), at(0, H + LID / 2, 0), C.PlateLight, { Anim = "Lid", Material = METAL })
	newPart(parent, "LidHandle", Vector3.new(S * 0.4, 0.25, 0.45), at(0, H + LID + 0.12, 0), C.PlateDark, { Anim = "Lid", Material = METAL })
	return body
end

local function goldenCrate(parent: Instance, base: CFrame, S: number): BasePart
	local H = S - LID
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local shiny = { Anim = "Crate", Material = METAL }
	local body = newPart(parent, "CrateBody", Vector3.new(S - 0.2, H - 0.3, S - 0.2), at(0, 0.3 + (H - 0.3) / 2, 0), C.Gold, { Anim = "Crate", Solid = true, Material = METAL })
	newPart(parent, "Skid", Vector3.new(S + 0.05, 0.35, S + 0.05), at(0, 0.175, 0), C.GoldDeep, shiny)
	for _, y in { H * 0.22, H * 0.82 } do
		newPart(parent, "Band", Vector3.new(S, 0.45, S), at(0, y, 0), C.GoldPale, shiny)
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			newPart(parent, "Corner", Vector3.new(0.65, H, 0.65), at(x * (S / 2 - 0.22), H / 2, z * (S / 2 - 0.22)), C.GoldDeep, shiny)
		end
	end
	-- gem inlays: a big cyan diamond in a deep-gold setting on the front,
	-- smaller ones on the sides and the back
	local mid = H * 0.52
	local diamond = CFrame.Angles(0, 0, math.rad(45))
	newPart(parent, "GemSetting", Vector3.new(1.55, 1.55, 0.14), at(0, mid, -S / 2 + 0.04) * diamond, C.GoldDeep, shiny)
	newPart(parent, "Gem", Vector3.new(1.1, 1.1, 0.24), at(0, mid, -S / 2 - 0.02) * diamond, C.Gem[1], { Anim = "Crate", Material = NEON })
	local sides = {
		{ CFrame.new(S / 2 - 0.02, mid, 0) * CFrame.Angles(0, -math.pi / 2, 0), C.Gem[2] },
		{ CFrame.new(-S / 2 + 0.02, mid, 0) * CFrame.Angles(0, math.pi / 2, 0), C.Gem[3] },
		{ CFrame.new(0, mid, S / 2 - 0.02) * CFrame.Angles(0, math.pi, 0), C.Gem[4] },
	}
	for _, side in sides do
		newPart(parent, "Gem", Vector3.new(0.85, 0.85, 0.2), base * side[1] * diamond, side[2], { Anim = "Crate", Material = NEON })
	end
	-- the lid, with a jewel on top
	newPart(parent, "Lid", Vector3.new(S + 0.1, LID, S + 0.1), at(0, H + LID / 2, 0), C.GoldDeep, { Anim = "Lid", Material = METAL })
	newPart(parent, "LidTop", Vector3.new(S - 0.8, 0.12, S - 0.8), at(0, H + LID + 0.06, 0), C.Gold, { Anim = "Lid", Material = METAL })
	newPart(parent, "Jewel", Vector3.new(0.9, 0.9, 0.9), at(0, H + LID + 0.45, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), C.Gem[1], { Anim = "Lid", Material = NEON })
	-- a soft warm glow and a few sparkles
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromHex("#ffd36a")
	glow.Range = 14
	glow.Brightness = 1.4
	glow.Shadows = false
	glow.Parent = body
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.fromHex("#fff6c8"), Color3.fromHex("#ffd23f"))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.55), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Lifetime = NumberRange.new(0.6, 1.1)
	sparkles.Speed = NumberRange.new(0.4, 1.2)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rate = 5
	sparkles.LockedToPart = true
	sparkles.Parent = body
	return body
end

local CRATE = { woodenCrate, steelCrate, goldenCrate }

-- The lid-pop puff, on the body's top.
local function addPuff(body: BasePart, S: number, index: number)
	local attach = Instance.new("Attachment")
	attach.Name = "Puff"
	attach.Position = Vector3.new(0, body.Size.Y / 2 + LID, 0)
	attach.Parent = body
	local puff = Instance.new("ParticleEmitter")
	puff.Name = "Puff"
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	local tint = if index == 1 then Color3.fromHex("#e8d2b0") elseif index == 2 then Color3.fromHex("#dfe7ef") else Color3.fromHex("#fff0b0")
	puff.Color = ColorSequence.new(Color3.new(1, 1, 1), tint)
	puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, S * 0.35), NumberSequenceKeypoint.new(1, S * 0.9) })
	puff.Lifetime = NumberRange.new(0.45, 0.7)
	puff.Speed = NumberRange.new(5, 10)
	puff.SpreadAngle = Vector2.new(70, 70)
	puff.Drag = 6
	puff.Rate = 0
	puff.Enabled = false
	puff.Parent = attach
	if index == 3 then
		local burst = Instance.new("ParticleEmitter")
		burst.Name = "Burst"
		burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		burst.Color = ColorSequence.new(Color3.fromHex("#fff6c8"), Color3.fromHex("#ffc83a"))
		burst.LightEmission = 1
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		burst.Lifetime = NumberRange.new(0.5, 0.8)
		burst.Speed = NumberRange.new(8, 14)
		burst.SpreadAngle = Vector2.new(60, 60)
		burst.Acceleration = Vector3.new(0, -20, 0)
		burst.Rate = 0
		burst.Enabled = false
		burst.Parent = attach
	end
end

----------------------------------------------------------------------- vehicles
-- Each returns where its crate stands (bottom centre, in the vehicle's
-- frame, Scale-1 studs) and the lift's pivot (a hinge whose X axis is the
-- tilt axis, or nil for a straight raise).

type Kit = {
	part: (name: string, size: Vector3, cf: CFrame, color: Color3, opts: Opts?) -> BasePart,
	wheel: (x: number, y: number, z: number, diameter: number, width: number, hub: Color3) -> (),
	chevrons: (cf: CFrame, width: number, height: number, chips: number, anim: string?) -> (),
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end
local v = Vector3.new
local FACE_OUT = { L = CFrame.Angles(0, math.pi / 2, 0), R = CFrame.Angles(0, -math.pi / 2, 0), B = CFrame.Angles(0, math.pi, 0) }

-- 1. A small forklift, forks up with the wooden crate on them.
local FORK_Y = 2.7 -- the tines' underside at rest (the crate held up)
local function forklift(k: Kit): (CFrame, CFrame?)
	-- wheels: big drive wheels under the mast, small steer wheels at the back
	for _, side in { -1, 1 } do
		k.wheel(side * 1.85, 1.0, -1.4, 2.0, 0.9, C.Hub)
		k.wheel(side * 1.75, 0.8, 2.3, 1.6, 0.8, C.Hub)
	end
	k.part("Body", v(3.2, 1.5, 4.6), at(0, 1.55, 0.5), C.Yellow, { Solid = true })
	k.part("Counterweight", v(3.4, 2.1, 1.3), at(0, 2.0, 2.85), C.Gunmetal, { Solid = true })
	k.part("CounterweightTop", v(3.4, 0.6, 1.3), at(0, 3.35, 2.85), C.Gunmetal, { Class = "WedgePart" })
	k.chevrons(at(0, 2.1, 3.5) * FACE_OUT.B, 3.4, 0.6, 4)
	k.part("Seat", v(1.3, 0.35, 1.2), at(0, 2.45, 1.0), C.Seat, { Material = SMOOTH })
	k.part("SeatBack", v(1.3, 1.1, 0.3), at(0, 3.1, 1.65), C.Seat, { Material = SMOOTH })
	k.part("SteeringColumn", v(0.2, 1.1, 0.2), at(0, 2.75, -0.55) * CFrame.Angles(math.rad(-25), 0, 0), C.Dark, { Material = SMOOTH })
	k.part("SteeringWheel", v(0.12, 0.9, 0.9), at(0, 3.3, -0.3) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(math.rad(25), 0, 0), C.Dark, { Shape = Enum.PartType.Cylinder, Material = SMOOTH })
	-- the overhead guard: four posts and a roof, a chevron band on its front edge, a beacon
	for _, x in { -1, 1 } do
		for _, z in { -0.95, 2.0 } do
			k.part("GuardPost", v(0.25, 3.1, 0.25), at(x * 1.4, 3.75, z), C.Dark, { Material = SMOOTH })
		end
	end
	k.part("Roof", v(3.1, 0.3, 3.3), at(0, 5.45, 0.5), C.Yellow, { Solid = true })
	k.chevrons(at(0, 5.45, -1.17), 3.1, 0.3, 5)
	k.part("Beacon", v(0.55, 0.45, 0.55), at(0.9, 5.82, 1.6), C.Beacon, { Material = NEON })
	for _, x in { -1, 1 } do
		k.part("Headlight", v(0.35, 0.35, 0.12), at(x * 1.4, 4.9, -1.12), C.Lamp, { Material = NEON })
	end
	-- the mast: two rails, a crossbar and the lift cylinder
	for _, x in { -1, 1 } do
		k.part("MastRail", v(0.35, 6.4, 0.45), at(x * 1.05, 3.6, -2.25), C.Steel, { Material = METAL, Solid = true })
	end
	k.part("MastTop", v(2.45, 0.35, 0.45), at(0, 6.7, -2.25), C.Steel, { Material = METAL })
	k.part("LiftCylinder", v(0.35, 4.0, 0.35), at(0, 2.6, -2.0), C.Chrome, { Material = METAL })
	-- the carriage and forks (they rise when the crate opens)
	local lift = { Anim = "Lift", Material = METAL }
	k.part("Carriage", v(2.7, 1.0, 0.25), at(0, FORK_Y + 0.5, -2.65), C.Gunmetal, lift)
	k.part("LoadBackrest", v(2.7, 1.5, 0.15), at(0, FORK_Y + 1.75, -2.65), C.Dark, { Anim = "Lift", Material = METAL, Transparency = 0.2 })
	for _, x in { -0.75, 0.75 } do
		k.part("ForkShank", v(0.32, 1.3, 0.2), at(x, FORK_Y + 0.65, -2.88), C.Hazard, lift)
		k.part("ForkTine", v(0.4, 0.18, 4.4), at(x, FORK_Y + 0.09, -5.1), C.Hazard, lift)
	end
	return at(0, FORK_Y + 0.18, -5.1), nil
end

-- 2. A wheel loader, the steel crate in its raised bucket.
local BOOM_PIVOT = Vector3.new(0, 3.5, -1.1)
local BOOM_LENGTH = 3.4
local BOOM_DROP = math.rad(-14) -- below level at rest (negative: raised, the bucket held up)
local function loader(k: Kit): (CFrame, CFrame?)
	for _, side in { -1, 1 } do
		k.wheel(side * 2.25, 1.3, -2.1, 2.6, 1.2, C.YellowDark)
		k.wheel(side * 2.25, 1.3, 2.7, 2.6, 1.2, C.YellowDark)
	end
	k.part("FrontFrame", v(3.0, 1.4, 2.8), at(0, 1.9, -2.0), C.Yellow, { Solid = true })
	k.part("Joint", v(1.4, 0.9, 1.0), at(0, 1.8, 0.0), C.Dark, { Material = METAL })
	k.part("RearBody", v(3.6, 2.2, 4.2), at(0, 2.3, 2.6), C.Yellow, { Solid = true })
	k.part("Grille", v(2.8, 1.2, 0.1), at(0, 2.6, 4.72), C.Dark, { Material = SMOOTH })
	k.chevrons(at(0, 1.55, 4.75) * FACE_OUT.B, 3.6, 0.6, 4)
	k.part("Exhaust", v(1.5, 0.35, 0.35), at(1.15, 4.1, 3.6), C.Dark, { Shape = Enum.PartType.Cylinder, Material = METAL }).CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	-- the cab: a yellow box with big windows, a dark roof and a beacon
	k.part("Cab", v(2.8, 2.5, 2.4), at(0, 4.65, 1.25), C.Yellow, { Solid = true })
	k.part("Windshield", v(2.3, 1.45, 0.1), at(0, 4.95, 0.02), C.Glass, { Material = GLASS, Transparency = 0.35 })
	for _, x in { -1, 1 } do
		k.part("SideWindow", v(0.1, 1.45, 1.8), at(x * 1.42, 4.95, 1.25), C.Glass, { Material = GLASS, Transparency = 0.35 })
	end
	k.part("CabRoof", v(3.1, 0.3, 2.7), at(0, 6.05, 1.25), C.Dark, { Material = SMOOTH })
	k.part("Beacon", v(0.5, 0.45, 0.5), at(-0.9, 6.42, 1.9), C.Beacon, { Material = NEON })
	for _, x in { -1, 1 } do
		k.part("Headlight", v(0.4, 0.35, 0.12), at(x * 1.0, 6.0, -0.13), C.Lamp, { Material = NEON })
	end
	-- the boom: two arms from the pivot to the bucket, a cross tube, two lift rams
	local lift = { Anim = "Lift" }
	local dir = Vector3.new(0, -math.sin(BOOM_DROP), -math.cos(BOOM_DROP))
	local tip = BOOM_PIVOT + dir * BOOM_LENGTH
	for _, x in { -1, 1 } do
		k.part("BoomTower", v(0.9, 1.5, 1.0), at(x * 2.2, 2.9, -1.1), C.Dark, { Material = METAL })
	end
	for _, x in { -1, 1 } do
		local a, b = BOOM_PIVOT + Vector3.new(x * 2.45, 0, 0), tip + Vector3.new(x * 2.45, 0, 0)
		k.part("BoomArm", v(0.45, 0.65, BOOM_LENGTH + 0.4), CFrame.lookAt((a + b) / 2, b), C.Yellow, { Anim = "Lift", Solid = true })
		local r0, r1 = Vector3.new(x * 1.3, 1.8, -2.4), BOOM_PIVOT + dir * (BOOM_LENGTH * 0.6) + Vector3.new(x * 1.3, -0.3, 0)
		k.part("BoomRam", v(0.35, 0.35, (r1 - r0).Magnitude), CFrame.lookAt((r0 + r1) / 2, r1), C.Chrome, { Anim = "Lift", Material = METAL })
	end
	k.part("BoomCross", v(4.9, 0.45, 0.45), CFrame.new(BOOM_PIVOT + dir * (BOOM_LENGTH * 0.6)), C.Dark, { Anim = "Lift", Material = METAL })
	-- the bucket: floor, back, sides, a steel cutting edge with three teeth
	local floorY = tip.Y - 1.0
	local bz = tip.Z - 2.1 -- the floor's centre
	k.part("BucketFloor", v(4.6, 0.3, 4.4), at(0, floorY, bz), C.Gunmetal, { Anim = "Lift", Material = METAL, Solid = true })
	k.part("BucketBack", v(4.5, 2.2, 0.3), at(0, floorY + 1.05, tip.Z + 0.05), C.Yellow, lift) -- (inside the floor's edges: no z-fighting)
	for _, x in { -1, 1 } do
		k.part("BucketSide", v(0.3, 1.2, 4.4), at(x * 2.3, floorY + 0.55, bz), C.Yellow, lift)
	end
	k.part("BucketEdge", v(4.7, 0.25, 0.45), at(0, floorY - 0.05, bz - 2.3), C.Steel, { Anim = "Lift", Material = METAL })
	for i = -1, 1 do
		k.part("Tooth", v(0.4, 0.22, 0.55), at(i * 1.5, floorY - 0.02, bz - 2.75), C.Steel, { Anim = "Lift", Material = METAL })
	end
	return at(0, floorY + 0.15, bz), CFrame.new(BOOM_PIVOT)
end

-- 3. A dump truck, the golden crate in its bed. (Built along its own -Z;
-- the station turns it side on.)
local BED_HINGE = Vector3.new(0, 3.0, 5.6)
local function dumpTruck(k: Kit): (CFrame, CFrame?)
	for _, side in { -1, 1 } do
		k.wheel(side * 2.75, 1.4, -4.0, 2.8, 1.3, C.Hub)
		k.wheel(side * 2.75, 1.4, 3.3, 2.8, 1.3, C.Hub)
	end
	k.part("Chassis", v(2.8, 0.8, 12.5), at(0, 2.0, -1.05), C.Dark, { Material = METAL, Solid = true })
	-- the cab and its nose
	k.part("Cab", v(5.0, 3.0, 3.0), at(0, 4.4, -4.2), C.Yellow, { Solid = true })
	k.part("Hood", v(5.0, 1.8, 1.5), at(0, 3.5, -6.45), C.Yellow, { Solid = true })
	k.part("Grille", v(3.4, 1.2, 0.1), at(0, 3.45, -7.22), C.Dark, { Material = SMOOTH })
	for _, x in { -1, 1 } do
		k.part("Headlight", v(0.6, 0.5, 0.12), at(x * 2.0, 3.6, -7.22), C.Lamp, { Material = NEON })
		k.part("Fender", v(1.5, 0.35, 3.2), at(x * 2.75, 3.0, -4.0), C.Yellow)
		k.part("SideWindow", v(0.1, 1.3, 1.9), at(x * 2.52, 4.75, -4.4), C.Glass, { Material = GLASS, Transparency = 0.35 })
	end
	k.chevrons(at(0, 2.2, -7.35), 5.4, 0.7, 6) -- the front bumper
	k.part("Windshield", v(4.4, 1.4, 0.1), at(0, 4.85, -5.73), C.Glass, { Material = GLASS, Transparency = 0.35 })
	k.part("LightBar", v(2.2, 0.35, 0.5), at(0, 6.08, -4.9), C.Beacon, { Material = NEON })
	k.part("Exhaust", v(3.0, 0.4, 0.4), at(-2.95, 5.5, -2.45), C.Chrome, { Shape = Enum.PartType.Cylinder, Material = METAL }).CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	-- the hoist ram: a barrel on the chassis, its rod in the bed (it slides out as the bed tips)
	k.part("RamBarrel", v(0.6, 0.8, 0.6), at(0, 2.6, -1.3), C.Gunmetal, { Material = METAL })
	k.part("RamRod", v(0.35, 2.0, 0.35), at(0, 2.0, -1.3), C.Chrome, { Anim = "Lift", Material = METAL })
	-- the bed (it tips about its back edge)
	local bed = { Anim = "Lift" }
	k.part("BedFloor", v(5.4, 0.4, 7.6), at(0, 3.2, 1.8), C.Gunmetal, { Anim = "Lift", Material = METAL, Solid = true })
	for _, x in { -1, 1 } do
		k.part("BedSide", v(0.35, 2.4, 7.6), at(x * 2.55, 4.6, 1.8), C.BedSteel, { Anim = "Lift", Solid = true, Material = METAL })
		k.chevrons(at(x * 2.75, 4.0, 1.8) * (if x < 0 then FACE_OUT.L else FACE_OUT.R), 7.0, 0.6, 7, "Lift")
	end
	k.part("BedFront", v(5.4, 3.0, 0.35), at(0, 4.9, -1.85), C.BedSteel, { Anim = "Lift", Material = METAL })
	k.part("Canopy", v(5.5, 0.3, 1.9), at(0, 6.3, -2.9), C.Yellow, bed) -- (over the bed front's top and sides: no z-fighting)
	k.part("Tailgate", v(5.4, 2.4, 0.3), at(0, 4.6, 5.5), C.Yellow, bed)
	return at(0, 3.4, 1.6), CFrame.new(BED_HINGE)
end

local VEHICLE = { forklift, loader, dumpTruck }
CrateStationBuilder.VehicleNames = { "Forklift", "Wheel Loader", "Dump Truck" }

-- The station's frame: its origin on the floor, turned by its yaw (0 = its front faces -Z).
function CrateStationBuilder.frame(index: number): CFrame
	local st = CrateConfig.tiers[index].station
	return CFrame.new(st.x, CrateConfig.floorY, st.z) * CFrame.Angles(0, math.rad(st.yaw or 0), 0)
end

type Rig = { Crate: CFrame, Lid: CFrame, Hinge: CFrame?, Kind: string }
local rigs: { [number]: Rig } = {}

function CrateStationBuilder.build(index: number): Model
	local model = Instance.new("Model")
	model.Name = "CrateStation" .. index
	model:SetAttribute("CrateIndex", index)
	model:SetAttribute("CrateId", CrateConfig.tiers[index].id)
	local O = CrateStationBuilder.frame(index)
	local s = SCALE[index]
	local function scaled(cf: CFrame): CFrame
		return O * CFrame.new(cf.Position * s) * cf.Rotation
	end
	local kit: Kit = {
		part = function(name, size, cf, color, opts)
			return newPart(model, name, size * s, scaled(cf), color, opts)
		end,
		wheel = function(x, y, z, diameter, width, hub)
			newPart(model, "Tyre", Vector3.new(width, diameter, diameter) * s, scaled(at(x, y, z)), C.Tyre, { Shape = Enum.PartType.Cylinder, Material = SMOOTH, Solid = true })
			newPart(model, "Hub", Vector3.new(width + 0.08, diameter * 0.45, diameter * 0.45) * s, scaled(at(x, y, z)), hub, { Shape = Enum.PartType.Cylinder, Material = METAL })
		end,
		chevrons = function(cf, width, height, chips, anim)
			chevrons(model, scaled(cf), width * s, height * s, chips, anim)
		end,
	}
	local crateAt, hinge = VEHICLE[index](kit)
	local base = scaled(crateAt)
	local S = CRATE_SIZE[index]
	local body = CRATE[index](model, base, S)
	addPuff(body, S, index)
	rigs[index] = {
		Crate = base,
		Lid = base * CFrame.new(0, S - LID / 2, 0),
		Hinge = if hinge then scaled(hinge) else nil,
		Kind = if hinge then "tilt" else "raise",
	}
	model.PrimaryPart = body
	return model
end

-- The animation's pivots in world space (the crate's base, the lid's
-- centre, the lift's hinge), as built.
function CrateStationBuilder.rig(index: number): Rig
	if not rigs[index] then
		CrateStationBuilder.build(index):Destroy()
	end
	return rigs[index]
end

-- The crate's centre at rest (the camera frames it; the reveal's sound plays there).
function CrateStationBuilder.center(index: number): Vector3
	local rig = CrateStationBuilder.rig(index)
	return (rig.Crate * CFrame.new(0, CRATE_SIZE[index] / 2, 0)).Position
end

---------------------------------------------------------------------- the animation
-- One opening, ≤ 1.5 s so repeated opening stays quick:
--   0    - 0.35  the vehicle acts (forks rise / boom lifts / bed tips)
--   0.3  - 0.72  the crate shakes, harder and harder
--   0.72         the lid pops with a puff (the client plays crate_open)
--   0.72 - 1.15  the lid flies up, flips and drops back on
--   0.85 - 1.3   the vehicle settles back
CrateStationBuilder.Duration = 1.3
CrateStationBuilder.PopAt = 0.72
local LIFT = { 1.1, math.rad(9), math.rad(16) } -- studs up (forklift), radians (loader, truck)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- How far the vehicle's lift is out at t (0-1).
function CrateStationBuilder.liftAmount(t: number): number
	if t <= 0 or t >= CrateStationBuilder.Duration then
		return 0
	end
	return smooth(t / 0.35) * (1 - smooth((t - 0.85) / 0.45))
end

-- The pose at t, as world-space deltas on the as-built parts:
--   lift parts:  liftDelta * orig
--   crate parts: liftDelta * shakeDelta * orig
--   lid parts:   liftDelta * shakeDelta * lidDelta * orig
-- Returns liftDelta, shakeDelta, lidDelta.
function CrateStationBuilder.pose(index: number, t: number): (CFrame, CFrame, CFrame)
	local rig = CrateStationBuilder.rig(index)
	local a = CrateStationBuilder.liftAmount(t)
	local liftDelta = CFrame.identity
	if rig.Kind == "raise" then
		liftDelta = CFrame.new(0, LIFT[index] * a, 0)
	elseif rig.Hinge and a > 0 then
		local h = rig.Hinge :: CFrame
		liftDelta = h * CFrame.Angles(LIFT[index] * a, 0, 0) * h:Inverse()
	end
	local shakeDelta = CFrame.identity
	if t > 0.3 and t < 0.8 then
		local u = (t - 0.3) / 0.5
		local amp = math.rad(7) * math.min(1, u * 1.6) * (1 - smooth((u - 0.8) / 0.2))
		local w = math.sin((t - 0.3) * 2 * math.pi * 9)
		local r = rig.Crate
		shakeDelta = r * CFrame.Angles(amp * 0.4 * math.cos((t - 0.3) * 2 * math.pi * 7), 0, amp * w) * r:Inverse()
	end
	local lidDelta = CFrame.identity
	local pop = CrateStationBuilder.PopAt
	if t > pop and t < pop + 0.43 then
		local u = (t - pop) / 0.43
		local S = CRATE_SIZE[index]
		local l = rig.Lid
		lidDelta = l * CFrame.new(0, S * 0.75 * 4 * u * (1 - u), 0) * CFrame.Angles(math.rad(-40) * math.sin(math.pi * u), 0, math.rad(12) * math.sin(math.pi * u)) * l:Inverse()
	end
	return liftDelta, shakeDelta, lidDelta
end

-- How many parts a station has (for the part budget; HubBuilder adds a 4-part sign).
function CrateStationBuilder.partCount(index: number): number
	local model = CrateStationBuilder.build(index)
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	model:Destroy()
	return n
end

-- One crate alone (for a ViewportFrame): its bottom centre at the origin, front -Z.
function CrateStationBuilder.crateModel(index: number): Model
	local model = Instance.new("Model")
	model.Name = "Crate" .. index
	local body = CRATE[index](model, CFrame.new(), CRATE_SIZE[index])
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Light") then
			d:Destroy()
		end
	end
	model.PrimaryPart = body
	return model
end

return CrateStationBuilder
