--[[
	Builds a pet from parts: chunky, studded, toy-like (StudKit's stud look), from its config's
	`look` (Shared/Features/pets/PetConfig). No meshes or uploads, so a new pet is one config row.
	Used for the pets that follow you (client/PetFollow), the cards' 3D art (PetArt, through
	StudKit ModelView) and crate reveals. Deterministic: the checks count its parts.

	  PetBuilder.build(kind) -> Model   feet on y = 0, facing -Z, PrimaryPart "Body", every part
	                                    anchored, non-colliding, non-touching (pets never block)
	  PetBuilder.height(kind) -> studs  the built model's height (the follow bob, the labels)
]]

local PetConfig = require(script.Parent.PetConfig)

local PetBuilder = {}

local PLASTIC = Enum.Material.Plastic
local SMOOTH = Enum.Material.SmoothPlastic

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or PLASTIC
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Massless = true
	p.Parent = model
	return p
end

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromHex("#1B1B24")

-- Two glossy eyes (a white ball with a dark pupil) on a head facing -Z.
local function eyes(model: Model, head: CFrame, headSize: Vector3, s: number)
	for _, side in { -1, 1 } do
		local at = head * CFrame.new(side * headSize.X * 0.24, headSize.Y * 0.08, -headSize.Z / 2 + 0.02)
		part(model, "Eye", Vector3.new(0.42, 0.42, 0.42) * s, at, WHITE, Enum.PartType.Ball, SMOOTH)
		part(model, "Pupil", Vector3.new(0.26, 0.26, 0.26) * s, at * CFrame.new(0, -0.02 * s, -0.12 * s), INK, Enum.PartType.Ball, SMOOTH)
	end
end

local function pup(model: Model, look: any, s: number): BasePart
	local color, accent = Color3.fromHex(look.color), Color3.fromHex(look.accent)
	local body = part(model, "Body", Vector3.new(1.6, 1.2, 2.0) * s, CFrame.new(0, 1.15 * s, 0.1 * s), color)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(model, "Leg", Vector3.new(0.45, 0.65, 0.45) * s, CFrame.new(x * 0.5 * s, 0.33 * s, (z * 0.65 + 0.1) * s), color)
		end
	end
	local headSize = Vector3.new(1.4, 1.25, 1.2) * s
	local head = CFrame.new(0, 2.0 * s, -0.75 * s)
	part(model, "Head", headSize, head, color)
	part(model, "Snout", Vector3.new(0.7, 0.45, 0.35) * s, head * CFrame.new(0, -0.28 * s, -headSize.Z / 2 - 0.1 * s), accent)
	part(model, "Nose", Vector3.new(0.24, 0.18, 0.12) * s, head * CFrame.new(0, -0.14 * s, -headSize.Z / 2 - 0.3 * s), INK, nil, SMOOTH)
	eyes(model, head, headSize, s)
	local ears = look.ears or "tall"
	for _, x in { -1, 1 } do
		if ears == "tall" then
			part(model, "Ear", Vector3.new(0.32, 0.8, 0.22) * s, head * CFrame.new(x * 0.42 * s, 0.95 * s, 0.1 * s) * CFrame.Angles(0, 0, x * math.rad(-10)), color)
			part(model, "EarInner", Vector3.new(0.18, 0.5, 0.06) * s, head * CFrame.new(x * 0.42 * s, 0.9 * s, -0.03 * s) * CFrame.Angles(0, 0, x * math.rad(-10)), accent)
		elseif ears == "round" then
			part(model, "Ear", Vector3.new(0.5, 0.5, 0.22) * s, head * CFrame.new(x * 0.55 * s, 0.68 * s, 0.1 * s), accent, Enum.PartType.Ball)
		elseif ears == "floppy" then
			part(model, "Ear", Vector3.new(0.3, 0.85, 0.45) * s, head * CFrame.new(x * 0.78 * s, 0.05 * s, 0.05 * s) * CFrame.Angles(0, 0, x * math.rad(12)), accent)
		end
	end
	part(model, "Tail", Vector3.new(0.3, 0.3, 0.8) * s, CFrame.new(0, 1.55 * s, 1.35 * s) * CFrame.Angles(math.rad(35), 0, 0), accent)
	return body
end

local function bird(model: Model, look: any, s: number): BasePart
	local color, accent = Color3.fromHex(look.color), Color3.fromHex(look.accent)
	local body = part(model, "Body", Vector3.new(1.7, 1.7, 1.7) * s, CFrame.new(0, 1.2 * s, 0), color, Enum.PartType.Ball)
	part(model, "Belly", Vector3.new(1.3, 1.2, 0.8) * s, CFrame.new(0, 1.05 * s, -0.5 * s), color:Lerp(WHITE, 0.45), Enum.PartType.Ball)
	local headSize = Vector3.new(1.25, 1.25, 1.25) * s
	local head = CFrame.new(0, 2.35 * s, -0.25 * s)
	part(model, "Head", headSize, head, color, Enum.PartType.Ball)
	part(model, "Beak", Vector3.new(0.4, 0.3, 0.5) * s, head * CFrame.new(0, -0.1 * s, -0.7 * s), accent, nil, SMOOTH)
	eyes(model, head, headSize * Vector3.new(1, 1, 0.9), s)
	for _, x in { -1, 1 } do
		part(model, "Wing", Vector3.new(0.25, 1.0, 1.2) * s, CFrame.new(x * 0.85 * s, 1.3 * s, 0.1 * s) * CFrame.Angles(0, 0, x * math.rad(-12)), color:Lerp(INK, 0.15))
		part(model, "Foot", Vector3.new(0.35, 0.3, 0.5) * s, CFrame.new(x * 0.4 * s, 0.15 * s, -0.1 * s), accent, nil, SMOOTH)
	end
	part(model, "Tail", Vector3.new(0.9, 0.25, 0.7) * s, CFrame.new(0, 1.35 * s, 0.95 * s) * CFrame.Angles(math.rad(25), 0, 0), accent)
	return body
end

function PetBuilder.build(kind: string): Model
	local def = PetConfig.byId[kind] or PetConfig.pets[1]
	local look = def.look or {}
	local s = look.size or 1
	local model = Instance.new("Model")
	model.Name = def.id
	local body = if look.shape == "bird" then bird(model, look, s) else pup(model, look, s)
	model.PrimaryPart = body
	model:SetAttribute("PetKind", def.id)
	return model
end

function PetBuilder.height(kind: string): number
	local def = PetConfig.byId[kind] or PetConfig.pets[1]
	local look = def.look or {}
	return (if look.shape == "bird" then 3.0 else 2.9) * (look.size or 1)
end

-- Parts in one pet (the checks: a crowd of pets must stay cheap).
function PetBuilder.partCount(kind: string): number
	local m = PetBuilder.build(kind)
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	m:Destroy()
	return n
end

return PetBuilder
