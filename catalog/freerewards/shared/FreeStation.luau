--[[
	The Free Rewards station in the world, PURE (Instance.new only, no services): a blue
	treasure chest with gold corners, straps and lock on a slate plinth, its lid thrown open over
	a glowing heap of gold (coins and three gems on it, a few coins spilled in front), a
	"FREE!" badge over it; in front, the plate (a StudKit WorldPad) under its label
	"FREE REWARDS / Like + join the group". Ported from DinoDig's chest station, made generic
	(no game props) and lean (about 35 parts: phones draw every part).

	It stands in the feature's "station" world footprint (the manifest's `world`; Shared/Core/World
	gives its place). Like every footprint, its FRONT faces +Z (the spawn side): the plate is in
	front of the chest. Local space: x across, y up from the floor, +Z = the front.
	server/FreeRewardsService builds it and watches the plate (FreeStation.sync), the client opens
	the window from the plate (FreeStation.edge) and shows each player's own claimed look;
	checks/freerewards builds it in Lune.

	  FreeStation.FOOTPRINT                      { w, d }: the manifest's `world` entry (checked equal)
	  FreeStation.place() -> Place               the footprint (a stand-in outside a generated game)
	  FreeStation.frame() -> CFrame              the station's frame (on the floor, front +Z)
	  FreeStation.padCFrame() -> CFrame          the plate's centre (its top 0.4 over the floor)
	  FreeStation.onPad(pos: Vector3) -> boolean a character's root over the plate
	  FreeStation.sync(player, pos: Vector3?) -> boolean   sets the player attribute PAD_ATTR
	                                             to onPad(pos) (nil pos = off); true if it changed
	  FreeStation.edge(was, now, ours) -> "open" | "close" | nil   what the client does when the
	                                             attribute changes (open on the step on; close on
	                                             the step off, only while ours is the open window)
	  FreeStation.build() -> Folder "FreeRewards"   { Station (Model), Pad, PadRim }; the label
	                                             FreeLabel on the Pad, the badge FreeBadge on the heap
	  FreeStation.setClaimed(folder, claimed)    one player's look: unclaimed = the glow, the light,
	                                             the sparkles and the badge; claimed = none of
	                                             them, the label's sub "Claimed"
	  FreeStation.isLit(folder) -> boolean       (checks) whether it shows the unclaimed look
	  FreeStation.ATTACHMENTS                    mounts where a mesh may swap in later

	Rules (vault "3D Models and Meshes", "Performance and Mobile", "Juice and Feel"): the stud
	look on the big masses, SmoothPlastic on trims, Neon on the glow; no two faces share a plane
	(details sit 0.05+ proud or are sunk into what holds them; Shared/Core/Coplanar checks it);
	only the plinth and the chest collide.
	-- TODO(agent): re-colour or re-theme the chest for this game if blue and gold don't fit
	-- (keep the names below: the client and the checks use them).
]]

local World = require(script.Parent.Parent.Parent.Core.World)
local WorldPad = require(script.Parent.Parent.Parent.UI.StudKit.Components.WorldPad)
local WorldText = require(script.Parent.Parent.Parent.UI.StudKit.Components.WorldText)
local Config = require(script.Parent.FreeRewardsConfig)

local FreeStation = {}

FreeStation.FOOTPRINT = { w = 16, d = 24 }
FreeStation.PAD = { x = 0, z = 6.5, size = 8 } -- the plate (local: in front of the plinth)
FreeStation.PLINTH = { x0 = -7, x1 = 7, z0 = -11, z1 = 1 } -- (local)
FreeStation.PAD_ATTR = "FreeRewardsOnPad" -- (player attribute: the server sees you on the plate)
FreeStation.GLOW = "FreeGlow" -- (attribute: a part, light or emitter that glows while unclaimed)
FreeStation.ATTACHMENTS = { "ChestLid", "Treasure", "BadgeMount" }

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local hex = Color3.fromHex
local v = Vector3.new
local rad = math.rad

local C = {
	Slate = hex("#2B3A5C"),
	SlateCap = hex("#3E5480"),
	Blue = hex("#2F6FDB"),
	BlueDark = hex("#1F4FA8"),
	Gold = hex("#F2C14E"),
	GoldDark = hex("#C99A3C"),
	Iron = hex("#1B1F2A"),
	Treasure = hex("#FFD54A"),
	TreasureDim = hex("#B8964E"),
	Inside = hex("#E89A2A"), -- (neon: a lighter gold blows out to white in Studio)
	InsideDim = hex("#7A5634"),
	Ruby = hex("#E8414F"),
	Sapphire = hex("#3FA9F5"),
	Emerald = hex("#3FD17A"),
}
FreeStation.Colors = C

type Opts = { solid: boolean?, material: Enum.Material?, shape: Enum.PartType? }

local SOLID: Opts = { solid = true }
local TRIM: Opts = { material = SMOOTH }
local GLOWING: Opts = { material = NEON }

function FreeStation.place(): any
	local f = FreeStation.FOOTPRINT
	return World.placeOr("freerewards", "station", 0, -40, f.w, f.d)
end

function FreeStation.frame(): CFrame
	local p = FreeStation.place()
	return CFrame.new(p.x, World.floorY, p.z)
end

function FreeStation.padCFrame(): CFrame
	return FreeStation.frame() * CFrame.new(FreeStation.PAD.x, 0.2, FreeStation.PAD.z)
end

function FreeStation.onPad(pos: Vector3): boolean
	local rel = FreeStation.padCFrame():PointToObjectSpace(pos)
	local h = FreeStation.PAD.size / 2
	return math.abs(rel.X) <= h and math.abs(rel.Z) <= h and rel.Y > 0 and rel.Y < 7
end

function FreeStation.sync(player: Instance, pos: Vector3?): boolean
	local on = pos ~= nil and FreeStation.onPad(pos)
	if player:GetAttribute(FreeStation.PAD_ATTR) == on then
		return false
	end
	player:SetAttribute(FreeStation.PAD_ATTR, on)
	return true
end

function FreeStation.edge(was: boolean, now: boolean, ours: boolean): string?
	if now and not was then
		return "open"
	elseif was and not now and ours then
		return "close"
	end
	return nil
end

-- one anchored part; only `solid` ones collide, take queries and cast shadows
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, o: Opts?): BasePart
	local opts: Opts = o or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = opts.material or Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts.shape then
		p.Shape = opts.shape
	end
	local solid = opts.solid == true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p.Parent = parent
	return p
end

-- helpers in a frame's space: box between two corners, ball, coin (a flat cylinder)
local function kit(parent: Instance, base: CFrame): any
	local K = {}
	function K.box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, o: Opts?): BasePart
		return part(parent, name, v(x1 - x0, y1 - y0, z1 - z0), base * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, o)
	end
	function K.ball(name: string, x: number, y: number, z: number, dia: number, color: Color3, o: Opts?): BasePart
		local opts = table.clone(o or {})
		opts.shape = Enum.PartType.Ball
		return part(parent, name, v(dia, dia, dia), base * CFrame.new(x, y, z), color, opts)
	end
	function K.coin(name: string, x: number, y: number, z: number, tilt: number): BasePart
		-- (a cylinder's axis is its X: turned to lie flat, tilted a little)
		return part(parent, name, v(0.18, 1.1, 1.1), base * CFrame.new(x, y, z) * CFrame.Angles(rad(tilt), 0, rad(90)), C.Gold, { material = SMOOTH, shape = Enum.PartType.Cylinder })
	end
	return K
end

local function attach(p: BasePart, name: string, at: CFrame?)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = at or CFrame.new()
	a.Parent = p
end

-- marks a part as glowing while unclaimed (its dim colour once claimed)
local function glow(p: BasePart, dim: Color3): BasePart
	p:SetAttribute(FreeStation.GLOW, true)
	p:SetAttribute("GlowColor", p.Color)
	p:SetAttribute("DimColor", dim)
	return p
end

-- the chest's box (local) and the lid's hinge
local X0, X1, Y0, Y1, ZB, ZF = -4.5, 4.5, 1.0, 5.0, -8, -2
local LID_OPEN = rad(110) -- (past upright: it leans back, the heap shows from the front)

local function buildChest(m: Model): BasePart
	local base = FreeStation.frame()
	local K = kit(m, base)
	local pl = FreeStation.PLINTH

	-- the plinth: a slate slab, a lighter cap the chest stands on, a gold stripe in front
	K.box("Plinth", pl.x0, pl.x1, 0, 0.6, pl.z0, pl.z1, C.Slate, SOLID)
	K.box("PlinthCap", pl.x0 + 0.5, pl.x1 - 0.5, 0.6, 1.0, pl.z0 + 0.5, pl.z1 - 0.5, C.SlateCap, SOLID)
	K.box("PlinthStripe", pl.x0 + 0.4, pl.x1 - 0.4, 0.2, 0.4, pl.z1, pl.z1 + 0.08, C.Gold, TRIM)

	-- the chest: blue, gold corners (wrapping the edges), straps, bands and the lock in front
	K.box("Chest", X0, X1, Y0, Y1, ZB, ZF, C.Blue, SOLID)
	for _, sx in { -1, 1 } do
		local cx = if sx < 0 then X0 else X1
		K.box("Corner", cx - 0.25, cx + 0.25, Y0 - 0.05, Y1 + 0.1, ZF - 0.25, ZF + 0.25, C.Gold, TRIM)
		K.box("Corner", cx - 0.25, cx + 0.25, Y0 - 0.05, Y1 + 0.1, ZB - 0.25, ZB + 0.25, C.Gold, TRIM)
		K.box("Strap", sx * 2.3 - 0.35, sx * 2.3 + 0.35, Y0 + 0.05, Y1 - 0.05, ZF - 0.1, ZF + 0.15, C.Gold, TRIM)
		-- the side handles
		local hx0, hx1 = if sx < 0 then X0 - 0.3 else X1 - 0.05, if sx < 0 then X0 + 0.05 else X1 + 0.3
		K.box("Handle", hx0, hx1, 3.4, 3.8, -5.9, -4.1, C.GoldDark, TRIM)
	end
	K.box("Band", X0 + 0.3, X1 - 0.3, 1.15, 1.5, ZF - 0.1, ZF + 0.1, C.GoldDark, TRIM)
	K.box("Band", X0 + 0.3, X1 - 0.3, 4.4, 4.75, ZF - 0.1, ZF + 0.1, C.GoldDark, TRIM)
	K.box("Lock", -0.75, 0.75, 3.0, 4.6, ZF - 0.1, ZF + 0.22, C.Gold, TRIM)
	K.box("Keyhole", -0.17, 0.17, 3.35, 4.0, ZF + 0.2, ZF + 0.28, C.Iron, TRIM)

	-- the lid, thrown open on its hinge (the chest's back top edge); built closed in its own
	-- frame (origin on the hinge line, +Z forward over the chest, +Y up), then turned back
	local lid = base * CFrame.new(0, Y1, ZB) * CFrame.Angles(-LID_OPEN, 0, 0)
	local L = kit(m, lid)
	local slab = L.box("Lid", X0 - 0.1, X1 + 0.1, 0, 1.0, 0, ZF - ZB + 0.2, C.Blue, SOLID)
	attach(slab, "ChestLid")
	glow(L.box("LidInside", X0 + 0.3, X1 - 0.3, -0.08, 0.02, 0.4, ZF - ZB - 0.3, C.Inside, GLOWING), C.InsideDim)
	L.box("LidRim", X0 - 0.2, X1 + 0.2, -0.05, 1.2, ZF - ZB - 0.15, ZF - ZB + 0.4, C.Gold, TRIM)
	for _, sx in { -1, 1 } do
		L.box("LidStrap", sx * 2.3 - 0.35, sx * 2.3 + 0.35, 0.95, 1.12, 0.1, ZF - ZB, C.Gold, TRIM)
	end

	-- the treasure: a heap of gold over the rim, mounds of it, coins and gems on top
	local heap = glow(K.box("Treasure", X0 + 0.4, X1 - 0.4, Y1 - 0.4, Y1 + 0.35, ZB + 0.4, ZF - 0.4, C.Treasure, GLOWING), C.TreasureDim)
	attach(heap, "Treasure", CFrame.new(0, 0.4, 0))
	attach(heap, "BadgeMount", CFrame.new(0, 6.2, 0))
	for _, b in { { -2.2, -4.6, 2.0 }, { 1.0, -6.0, 2.2 }, { 2.6, -3.9, 1.7 } } do
		glow(K.ball("GoldMound", b[1], Y1 + 0.25, b[2], b[3], C.Treasure, GLOWING), C.TreasureDim)
	end
	for _, c in { { -3.4, -3.0, Y1 + 0.42, 15 }, { -0.4, -3.4, Y1 + 0.95, -20 }, { 1.9, -5.2, Y1 + 1.05, 25 } } do
		K.coin("Coin", c[1], c[3], c[2], c[4])
	end
	for _, g in { { -1.2, -5.4, Y1 + 0.95, C.Ruby }, { 2.2, -3.4, Y1 + 0.75, C.Sapphire }, { -3.0, -4.4, Y1 + 0.8, C.Emerald } } do
		K.ball("Gem", g[1], g[3], g[2], 0.8, g[4], TRIM)
	end
	-- a few coins spilled on the plinth in front of the chest
	for _, c in { { -2.0, -0.6, 10 }, { -0.6, 0.0, -15 }, { 1.4, -0.9, 20 } } do
		K.coin("Coin", c[1], 1.05, c[2], c[3])
	end

	-- the glow and the sparkles (off once this player has claimed)
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 1.6
	light.Color = C.Treasure
	light.Shadows = false
	light:SetAttribute(FreeStation.GLOW, true)
	light.Parent = heap
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkles"
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(1.2, 2)
	sparkle.Speed = NumberRange.new(1.5, 3.5)
	sparkle.SpreadAngle = Vector2.new(45, 45)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Color = ColorSequence.new(hex("#FFF2B0"))
	sparkle.LightEmission = 1
	sparkle.Acceleration = v(0, 1.5, 0)
	sparkle:SetAttribute(FreeStation.GLOW, true)
	sparkle.Parent = heap
	return heap
end

function FreeStation.build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "FreeRewards"
	local m = Instance.new("Model")
	m.Name = "Station"
	local heap = buildChest(m)
	m.Parent = folder
	local pad = WorldPad.new({
		parent = folder,
		name = "Pad",
		cframe = FreeStation.padCFrame(),
		size = v(FreeStation.PAD.size, 0.4, FreeStation.PAD.size),
		variant = "gold",
	})
	pad:SetAttribute("FreeRewardsPad", true)
	local t = Config.text.station
	WorldText.new({ parent = pad, name = "FreeLabel", offset = v(0, 5.2, 0), size = "station", title = t.title, style = "gold", sub = t.sub, width = 16 })
	WorldText.new({ parent = heap, name = "FreeBadge", offset = v(0, 6.2, 0), size = "feature", title = t.badge, style = "lime" })
	return folder
end

function FreeStation.setClaimed(folder: Instance, claimed: boolean)
	for _, d in folder:GetDescendants() do
		if d:GetAttribute(FreeStation.GLOW) then
			if d:IsA("BasePart") then
				d.Material = if claimed then SMOOTH else NEON
				d.Color = (if claimed then d:GetAttribute("DimColor") else d:GetAttribute("GlowColor")) or d.Color
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
				(d :: any).Enabled = not claimed
			end
		end
	end
	local badge = folder:FindFirstChild("FreeBadge", true)
	if badge and badge:IsA("BillboardGui") then
		badge.Enabled = not claimed
	end
	local label = folder:FindFirstChild("FreeLabel", true)
	if label and label:IsA("BillboardGui") then
		local t = Config.text.station
		WorldText.set(label, "sub", { text = if claimed then t.claimed else t.sub, style = if claimed then "lime" else "white" })
	end
end

function FreeStation.isLit(folder: Instance): boolean
	local badge = folder:FindFirstChild("FreeBadge", true)
	local lit, dark = 0, 0
	for _, d in folder:GetDescendants() do
		if d:GetAttribute(FreeStation.GLOW) then
			local on = if d:IsA("BasePart") then d.Material == NEON elseif d:IsA("Light") or d:IsA("ParticleEmitter") then (d :: any).Enabled else false
			if on then
				lit += 1
			else
				dark += 1
			end
		end
	end
	return badge ~= nil and (badge :: BillboardGui).Enabled and lit > 0 and dark == 0
end

return FreeStation
