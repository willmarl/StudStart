--[[
	The pets that follow players (every player's, drawn on each client). The server shares each
	player's equipped kinds as the attribute PetsOut; this builds those pets (Shared PetBuilder)
	and walks them along their owner's path (Shared PetTrail: breadcrumbs + a spring), with a
	small hop while moving. Purely visual and local: anchored parts, no physics, no network.
	Budget: at most MAX_PETS drawn, the nearest owners first (a full server stays smooth), and
	none for owners farther than MAX_DIST.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PetTrail = require(Shared.Features.pets.PetTrail)
local PetBuilder = require(Shared.Features.pets.PetBuilder)

local PetFollow = {}

local MAX_PETS = 40
local MAX_DIST = 160
local OMEGA = 9 -- spring stiffness (1 / response time)
local TURN = 10 -- radians per second
local HOP = 0.35 -- studs of hop while walking

type Pet = { kind: string, model: Model, pos: Vector3, vel: Vector3, yaw: number, phase: number }
type Owner = { kinds: { string }, pets: { Pet }, trail: { Vector3 }, sig: string }

local owners: { [Player]: Owner } = {}
local folder: Folder? = nil

local function parse(s: any): { string }
	local out = {}
	if type(s) == "string" then
		for word in string.gmatch(s, "[^,]+") do
			table.insert(out, word)
		end
	end
	return out
end

local function clear(o: Owner)
	for _, p in o.pets do
		p.model:Destroy()
	end
	o.pets = {}
end

local function build(o: Owner, root: BasePart)
	clear(o)
	for i, kind in o.kinds do
		local model = PetBuilder.build(kind)
		model.Parent = folder
		local start = root.Position - root.CFrame.LookVector * (3 + i * 2)
		table.insert(o.pets, { kind = kind, model = model, pos = start, vel = Vector3.zero, yaw = 0, phase = i * 0.7 })
	end
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	-- which owners get pets this frame
	local list = {}
	for player, o in owners do
		local root = rootOf(player)
		if root then
			table.insert(list, { key = player, dist = if player == Players.LocalPlayer then 0 else (root.Position - eye).Magnitude, count = #o.kinds })
		end
	end
	local drawn = PetTrail.budget(list, MAX_PETS, MAX_DIST)
	local now = os.clock()
	for player, o in owners do
		local root = rootOf(player)
		if not root or not drawn[player] then
			if #o.pets > 0 then
				clear(o)
			end
			o.trail = {}
			continue
		end
		if #o.pets ~= #o.kinds then
			build(o, root)
		end
		-- the owner's feet: the root is about 3 studs up
		local feet = root.Position - Vector3.new(0, 3, 0)
		PetTrail.push(o.trail, feet)
		local facing = root.CFrame.LookVector
		local moving = root.AssemblyLinearVelocity.Magnitude > 2
		for i, p in o.pets do
			local target, dir = PetTrail.target(o.trail, feet, i, facing)
			if (p.pos - target).Magnitude > PetTrail.snapDistance then
				p.pos, p.vel = target, Vector3.zero
			else
				p.pos, p.vel = PetTrail.spring(p.pos, p.vel, target, OMEGA, dt)
			end
			local want = if moving then math.atan2(-dir.X, -dir.Z) else math.atan2(-(feet.X - p.pos.X), -(feet.Z - p.pos.Z))
			p.yaw = PetTrail.turn(p.yaw, want, TURN, dt)
			local hop = if moving then math.abs(math.sin((now + p.phase) * 9)) * HOP else 0
			p.model:PivotTo(CFrame.new(p.pos + Vector3.new(0, hop, 0)) * CFrame.Angles(0, p.yaw, 0))
		end
	end
end

local function watch(player: Player)
	local o: Owner = { kinds = {}, pets = {}, trail = {}, sig = "" }
	owners[player] = o
	local function refresh()
		local s = player:GetAttribute("PetsOut")
		if s ~= o.sig then
			o.sig = if type(s) == "string" then s else ""
			o.kinds = parse(s)
			clear(o) -- (rebuilt next frame with the new kinds)
		end
	end
	player:GetAttributeChangedSignal("PetsOut"):Connect(refresh)
	refresh()
end

function PetFollow.Start()
	local f = Instance.new("Folder")
	f.Name = "PetsFollowing"
	f.Parent = Workspace
	folder = f
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		local o = owners[p]
		if o then
			clear(o)
		end
		owners[p] = nil
	end)
	RunService.RenderStepped:Connect(step)
end

return PetFollow
