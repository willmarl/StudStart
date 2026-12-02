--[[
	The crate stations' opening, client side (ported from HarvestHex's EggStationController, which
	ported DigPower's CrateController). The server builds the stations (server/CrateService with
	Shared CrateStationBuilder); this plays one when you open its crate: the vehicle lifts, the
	crate shakes, the lid pops off with a puff. Only you see it (local CFrames), only while your
	camera is within CrateConfig.near, and every part goes back exactly where the server put it.
	While a station plays, its model carries the local attribute Playing = true.

	The camera frames the station for the opening (Scriptable, a short move from the pad's side,
	a three-quarter view) and then hands back your own camera exactly as it was; the pad's
	floating title hides meanwhile. Reduced motion: no camera move.

	  CrateStations.Start()
	  CrateStations.Play(tierId, onPop?, onDone?) -> boolean   false = nothing played (too far,
	                      not loaded, already playing): the window shows its reveal straight away
	  CrateStations.CanPlay(tierId) -> boolean
	  CrateStations.padPart(tierId) -> BasePart?
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Motion = require(Shared.UI.StudKit.Core.Motion)
local CrateConfig = require(Shared.Features.crates.CrateConfig)
local Builder = require(Shared.Features.crates.CrateStationBuilder)

local CrateStations = {}

local FRAME_IN = 0.35 -- seconds of the camera move onto the station
local FRAME_DIST = 16 -- the framing camera's distance from the crate (studs, flat)
local FRAME_UP = 6 -- and its height over the crate
local FRAME_YAW = math.rad(30) -- off the pad-to-station axis (a three-quarter view)
local FRAME_LOOK_DOWN = 1.5 -- aims this far under the crate's centre (more vehicle in frame)

type Entry = { part: BasePart, orig: CFrame, group: string }
type Station = { model: Model, index: number, parts: { Entry }, emitters: { ParticleEmitter }, center: Vector3, playing: boolean }
local stations: { [string]: Station } = {}

local function gather(model: Model)
	local index = model:GetAttribute("CrateIndex")
	local id = model:GetAttribute("CrateId")
	if type(index) ~= "number" or type(id) ~= "string" then
		return
	end
	local entries, emitters = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local group = d:GetAttribute("Anim")
			if type(group) == "string" then
				table.insert(entries, { part = d, orig = d.CFrame, group = group })
			end
		elseif d:IsA("ParticleEmitter") and d.Parent and d.Parent.Name == "Puff" then
			table.insert(emitters, d)
		end
	end
	stations[id] = { model = model, index = index, parts = entries, emitters = emitters, center = Builder.center(index), playing = false }
end

function CrateStations.Start()
	task.spawn(function()
		local root = Workspace:WaitForChild("Crates", 60)
		local folder = root and root:WaitForChild("Stations", 60)
		if not folder then
			return
		end
		local function add(child: Instance)
			if child:IsA("Model") and child:GetAttribute("CrateId") ~= nil then
				gather(child)
			end
		end
		for _, child in folder:GetChildren() do
			add(child)
		end
		folder.ChildAdded:Connect(function(child)
			task.wait() -- (let its parts replicate)
			add(child)
		end)
	end)
end

local function nearStation(tierId: string): Station?
	local camera = Workspace.CurrentCamera
	local station = stations[tierId]
	if not (camera and station) or station.playing or not station.model.Parent then
		return nil
	end
	if (camera.CFrame.Position - station.center).Magnitude >= CrateConfig.near then
		return nil
	end
	return station
end

function CrateStations.CanPlay(tierId: string): boolean
	return nearStation(tierId) ~= nil
end

function CrateStations.padPart(tierId: string): BasePart?
	local root = Workspace:FindFirstChild("Crates")
	local pads = root and root:FindFirstChild("Pads")
	if not pads then
		return nil
	end
	for _, pad in pads:GetChildren() do
		if pad:IsA("BasePart") and pad:GetAttribute("CrateId") == tierId then
			return pad
		end
	end
	return nil
end

-- The camera onto the station for the opening; returns a restore function (nil when the camera
-- stays yours: reduced motion).
local function frameCamera(station: Station, tierId: string): (() -> ())?
	local camera = Workspace.CurrentCamera
	if not camera or Motion.reduced() then
		return nil
	end
	local pad = CrateStations.padPart(tierId)
	local flat = if pad then (pad.Position - station.center) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, 1)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
	dir = CFrame.Angles(0, FRAME_YAW, 0):VectorToWorldSpace(dir)
	local goal = CFrame.lookAt(station.center + dir * FRAME_DIST + Vector3.new(0, FRAME_UP, 0), station.center - Vector3.new(0, FRAME_LOOK_DOWN, 0))
	local hidden = {}
	if pad then
		for _, d in pad:GetDescendants() do
			if d:IsA("BillboardGui") and d.Enabled then
				d.Enabled = false
				table.insert(hidden, d)
			end
		end
	end
	local savedType, savedCFrame, savedSubject = camera.CameraType, camera.CFrame, camera.CameraSubject
	camera.CameraType = Enum.CameraType.Scriptable
	local from = camera.CFrame
	local started = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - started) / FRAME_IN, 0, 1)
		k = k * k * (3 - 2 * k)
		camera.CFrame = from:Lerp(goal, k)
	end)
	return function()
		conn:Disconnect()
		for _, d in hidden do
			d.Enabled = true
		end
		camera.CFrame = savedCFrame
		camera.CameraSubject = savedSubject
		camera.CameraType = savedType
	end
end

function CrateStations.Play(tierId: string, onPop: (() -> ())?, onDone: (() -> ())?): boolean
	local station = nearStation(tierId)
	if not station then
		return false
	end
	local duration = Builder.Duration
	local popAt = Builder.PopAt
	station.playing = true
	station.model:SetAttribute("Playing", true)
	local restore = frameCamera(station, tierId)
	local started = os.clock() + (if restore then FRAME_IN else 0) -- (the camera arrives first)
	local popped = false
	local function place(t: number)
		local lift, shake, lid = Builder.pose(station.index, t)
		for _, e in station.parts do
			if e.group == "Lift" then
				e.part.CFrame = lift * e.orig
			elseif e.group == "Crate" then
				e.part.CFrame = lift * shake * e.orig
			elseif e.group == "Lid" then
				e.part.CFrame = lift * shake * lid * e.orig
			end
		end
	end
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t < 0 then
			return
		end
		if not popped and t >= popAt then
			popped = true
			for _, emitter in station.emitters do
				emitter:Emit(if emitter.Name == "Burst" then 28 else 20)
			end
			if onPop then
				task.spawn(onPop)
			end
		end
		if t >= duration then
			connection:Disconnect()
			for _, e in station.parts do
				e.part.CFrame = e.orig
			end
			station.playing = false
			station.model:SetAttribute("Playing", nil)
			if restore then
				restore()
			end
			if onDone then
				task.spawn(onDone)
			end
			return
		end
		if not pcall(place, t) then
			started = os.clock() - duration -- (a bad pose: snap back next frame)
		end
	end)
	return true
end

return CrateStations
