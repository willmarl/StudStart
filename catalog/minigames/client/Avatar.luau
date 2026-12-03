--[[
	Your own avatar in the Mini Games (Spike Dash's runner, Gem Catch's catcher).

	What it draws, best first:
	  1. the real avatar, animated: an R15 rig of your HumanoidDescription in a ViewportFrame +
	     WorldModel, playing Roblox's default R15 run / jump / idle animations through its
	     Animator (a local model in a WorldModel animates on the client). The rig comes from
	     a. Players:CreateHumanoidModelFromDescription on this client, tried once in a pcall
	        (it has been a server-only call: "can only be called by the backend server"), else
	     b. the server (MinigameService's MinigameRig remote): it builds the rig and puts it,
	        scripts stripped, in a disabled ScreenGui "MinigameRig" in your PlayerGui (which
	        replicates to you alone); this clones it.
	     The in-game character is never cloned (a game's character may be a vehicle or carry
	     gear the 2D games shouldn't show).
	  2. until the rig is there, or if both fail: your full-body avatar thumbnail
	     (rbxthumb Avatar 420) with a run bob and a squash on landing.

	  Avatar.new(parent, view) -> handle   view "side" (faces right) | "front" (faces you)
	  handle.frame                         the GuiObject to place (fills its box)
	  handle:Set(state, rate?)             "run" | "air" | "idle" ; rate = the run's speed (1 = normal)
	  handle:Face(dir)                     -1 left, 0 the camera, 1 right ("front" view)
	  handle:Land()                        the squash on landing (the thumbnail)
	  handle:Roll(on)                      Spike Dash's roll: the rig (or thumbnail) spins forward;
	                                       the game shrinks handle.frame to the roll's height, so
	                                       the viewport draws it curled up small
	  handle:Step(dt)                      the thumbnail's bob / the rig's turn (call every frame)
	  handle:Destroy()
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Core.Remotes)

local Avatar = {}

local player = Players.LocalPlayer

-- Roblox's default R15 animations (the Animate script's own ids)
local ANIMS = {
	run = "rbxassetid://913376220",
	air = "rbxassetid://507765000", -- jump
	idle = "rbxassetid://507766388",
}

-- The R15 joints: { Motor6D name, Part0, Part1, the RigAttachment both parts carry }.
-- Players:CreateHumanoidModelFromDescription (client or server) hands back a rig with NO
-- Motor6Ds and no accessory welds: the Humanoid only builds them once the model is in the
-- Workspace, which this one never is (a ViewportFrame's WorldModel). Without joints every
-- animation track plays on nothing and the avatar stands frozen in its A pose, so joint()
-- builds them from the rig attachments, the way the Humanoid would.
local JOINTS = {
	{ "Root", "HumanoidRootPart", "LowerTorso", "RootRigAttachment" },
	{ "Waist", "LowerTorso", "UpperTorso", "WaistRigAttachment" },
	{ "Neck", "UpperTorso", "Head", "NeckRigAttachment" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm", "LeftShoulderRigAttachment" },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm", "LeftElbowRigAttachment" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand", "LeftWristRigAttachment" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm", "RightShoulderRigAttachment" },
	{ "RightElbow", "RightUpperArm", "RightLowerArm", "RightElbowRigAttachment" },
	{ "RightWrist", "RightLowerArm", "RightHand", "RightWristRigAttachment" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg", "LeftHipRigAttachment" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg", "LeftKneeRigAttachment" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot", "LeftAnkleRigAttachment" },
	{ "RightHip", "LowerTorso", "RightUpperLeg", "RightHipRigAttachment" },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg", "RightKneeRigAttachment" },
	{ "RightAnkle", "RightLowerLeg", "RightFoot", "RightAnkleRigAttachment" },
}

-- Gives a jointless rig its Motor6Ds and its accessories their welds (skips any already there).
-- -> how many joints the rig has after.
local function joint(rig: Model): number
	local count = 0
	for _, j in JOINTS do
		local p0, p1 = rig:FindFirstChild(j[2]), rig:FindFirstChild(j[3])
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
			local existing = p1:FindFirstChild(j[1])
			if existing and existing:IsA("Motor6D") then
				count += 1
			else
				local a0, a1 = p0:FindFirstChild(j[4]), p1:FindFirstChild(j[4])
				if a0 and a1 and a0:IsA("Attachment") and a1:IsA("Attachment") then
					local motor = Instance.new("Motor6D")
					motor.Name = j[1]
					motor.Part0, motor.Part1 = p0, p1
					motor.C0, motor.C1 = a0.CFrame, a1.CFrame
					motor.Parent = p1
					count += 1
				end
			end
		end
	end
	-- accessories: weld each Handle to the body part that has its attachment's twin
	for _, accessory in rig:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and not handle:FindFirstChildWhichIsA("JointInstance") then
			for _, ha in handle:GetChildren() do
				local done = false
				if ha:IsA("Attachment") then
					for _, part in rig:GetChildren() do
						local ba = part:IsA("BasePart") and part:FindFirstChild(ha.Name)
						if ba and ba:IsA("Attachment") then
							local weld = Instance.new("Weld")
							weld.Name = "AccessoryWeld"
							weld.Part0, weld.Part1 = part :: BasePart, handle
							weld.C0, weld.C1 = ba.CFrame, ha.CFrame
							weld.Parent = handle
							done = true
							break
						end
					end
				end
				if done then
					break
				end
			end
		end
	end
	return count
end
Avatar.joint = joint

local template: Model? = nil
local loading = false
local waiters: { (Model?) -> () } = {}

local function strip(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") or d:IsA("Sound") then
			d:Destroy()
		end
	end
end

local function fromServer(): Model?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local holder = gui and gui:FindFirstChild("MinigameRig")
	local model = holder and holder:FindFirstChild("Avatar")
	if model and model:IsA("Model") then
		return model
	end
	local ok, result = pcall(function()
		return Remotes.Function("MinigameRig"):InvokeServer()
	end)
	if not (ok and type(result) == "table" and result.Ok) or not gui then
		return nil
	end
	holder = gui:WaitForChild("MinigameRig", 10)
	model = holder and holder:WaitForChild("Avatar", 10)
	return if model and model:IsA("Model") then model else nil
end

local function fromClient(): Model?
	local ok, model = pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserId(math.max(1, player.UserId))
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and typeof(model) == "Instance" and model:IsA("Model") then
		strip(model)
		return model
	end
	return nil
end

-- The rig template, once per session (yields; nil when neither way works).
local function getTemplate(done: (Model?) -> ())
	if template then
		done(template)
		return
	end
	table.insert(waiters, done)
	if loading then
		return
	end
	loading = true
	task.spawn(function()
		local model = fromClient() or fromServer()
		template = model
		loading = false
		local list = waiters
		waiters = {}
		for _, fn in list do
			task.spawn(fn, model)
		end
	end)
end

-- Warm the rig up when the Mini Games window opens, so the first run has it.
function Avatar.Preload()
	getTemplate(function() end)
end

function Avatar.thumbnail(): string
	return `rbxthumb://type=Avatar&id={math.max(1, player.UserId)}&w=420&h=420`
end

function Avatar.new(parent: GuiObject, view: string)
	local self: any = { view = view, state = "idle", rate = 1, face = if view == "side" then 1 else 0, yaw = 0, t = 0, squash = 0, rolling = false, spin = 0 }
	local frame = Instance.new("Frame")
	frame.Name = "Avatar"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromScale(0.1, 0.2)
	frame.ZIndex = 10
	frame.Parent = parent
	self.frame = frame

	-- the thumbnail (shown until the rig is ready)
	local thumb = Instance.new("ImageLabel")
	thumb.Name = "Thumb"
	thumb.BackgroundTransparency = 1
	thumb.Image = Avatar.thumbnail()
	thumb.ScaleType = Enum.ScaleType.Fit
	thumb.AnchorPoint = Vector2.new(0.5, 1)
	thumb.Position = UDim2.fromScale(0.5, 1)
	thumb.Size = UDim2.fromScale(1.5, 1.5) -- (the full-body thumbnail has room around the avatar)
	thumb.ZIndex = 10
	thumb.Parent = frame
	self.thumb = thumb

	-- the roll's ball: a soft disc behind the spinning avatar and a bright ring over it
	local ball = Instance.new("Frame")
	ball.Name = "Ball"
	ball.AnchorPoint = Vector2.new(0.5, 1)
	ball.Position = UDim2.fromScale(0.5, 1.02)
	ball.SizeConstraint = Enum.SizeConstraint.RelativeYY
	ball.Size = UDim2.fromScale(1.12, 1.12)
	ball.BackgroundColor3 = Color3.fromHex("#BFE9FF")
	ball.BackgroundTransparency = 0.45
	ball.ZIndex = 9
	ball.Visible = false
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = ball
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = Color3.new(1, 1, 1)
	ring.Transparency = 0.15
	ring.Parent = ball
	local streak = Instance.new("Frame")
	streak.Name = "Streak"
	streak.AnchorPoint = Vector2.new(0.5, 0.5)
	streak.Position = UDim2.fromScale(0.5, 0.5)
	streak.Size = UDim2.fromScale(0.9, 0.12)
	streak.BackgroundColor3 = Color3.new(1, 1, 1)
	streak.BackgroundTransparency = 0.3
	streak.BorderSizePixel = 0
	streak.ZIndex = 11
	streak.Parent = ball
	ball.Parent = frame

	function self:Set(state: string, rate: number?)
		self.rate = rate or self.rate
		if state == self.state and not rate then
			return
		end
		local changed = state ~= self.state
		self.state = state
		if self.tracks then
			if changed then
				for name, track in self.tracks do
					if name == state then
						track:Play(0.12)
					elseif track.IsPlaying then
						track:Stop(0.12)
					end
				end
			end
			local track = self.tracks[state]
			if track and state == "run" then
				track:AdjustSpeed(self.rate)
			end
		end
	end

	function self:Face(dir: number)
		self.face = dir
	end

	function self:Land()
		self.squash = 1
	end

	function self:Roll(on: boolean)
		if on and not self.rolling then
			self.spin = 0
		end
		self.rolling = on
	end

	function self:Step(dt: number)
		self.t += dt * (if self.state == "run" then 9 * self.rate else 2.5)
		self.squash = math.max(0, self.squash - dt * 5)
		self.spin = if self.rolling then self.spin + dt * 900 else 0
		ball.Visible = self.rolling
		if self.rolling then
			streak.Rotation = self.spin
		end
		if self.rig and self.reframe then
			self.reframe[2] -= dt
			if self.reframe[2] <= 0 then
				local fn = self.reframe[1]
				self.reframe = nil
				self.rig:PivotTo(self.base * CFrame.Angles(0, math.rad(self.yaw), 0))
				fn()
			end
		end
		if self.rig then
			-- turn toward where it moves ("front": left / right / you), eased; a roll spins it
			-- forward in the screen's plane (the camera looks along +Z: a turn about Z)
			local target = if self.view == "side" then 90 else self.face * 75
			self.yaw += (target - self.yaw) * math.min(1, dt * 12)
			self.rig:PivotTo(self.base * CFrame.Angles(0, 0, math.rad(self.spin)) * CFrame.Angles(0, math.rad(self.yaw), 0))
		elseif self.rolling then
			thumb.Size = UDim2.fromScale(1.5, 1.5)
			thumb.Position = UDim2.fromScale(0.5, 1)
			thumb.Rotation = self.spin
		else
			-- the thumbnail: a run bob, a squash on landing, a lean while it moves
			local bob = if self.state == "run" then math.abs(math.sin(self.t)) * 0.06 else if self.state == "idle" then math.sin(self.t) * 0.015 else 0
			local sx = 1 + self.squash * 0.18 + (if self.state == "air" then -0.06 else 0)
			local sy = 1 - self.squash * 0.18 + (if self.state == "air" then 0.08 else 0)
			thumb.Size = UDim2.fromScale(1.5 * sx, 1.5 * sy)
			thumb.Position = UDim2.fromScale(0.5, 1 - bob)
			thumb.Rotation = if self.view == "front" then self.face * 8 else (if self.state == "run" then 6 else 0)
		end
	end

	function self:Destroy()
		self.dead = true
		frame:Destroy()
	end

	-- the real avatar, once its rig is there
	getTemplate(function(model: Model?)
		if not model or self.dead then
			return
		end
		local ok, err = pcall(function()
			local vp = Instance.new("ViewportFrame")
			vp.Name = "View"
			vp.BackgroundTransparency = 1
			vp.Ambient = Color3.fromRGB(200, 200, 210)
			vp.LightColor = Color3.new(1, 1, 1)
			vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
			vp.AnchorPoint = Vector2.new(0.5, 1)
			vp.Position = UDim2.fromScale(0.5, 1)
			vp.Size = UDim2.fromScale(1.6, 1.15) -- (wider than the box: a run's swinging arms)
			vp.ZIndex = 10
			local world = Instance.new("WorldModel")
			world.Parent = vp
			local rig = model:Clone()
			strip(rig)
			-- the joints (a description-made rig has none here: see JOINTS); no joints, no animation
			if joint(rig) < #JOINTS then
				warn(`Minigames: the avatar rig has {joint(rig)}/{#JOINTS} joints; some limbs won't animate`)
			end
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = rig:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid then
				error("no root")
			end
			for _, p in rig:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = p == root
					p.CanCollide = false
				end
			end
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			rig.Parent = world
			rig:PivotTo(CFrame.new())
			self.base = CFrame.new()
			-- the camera: in front of the rig (it faces -Z), framing its body's height with a
			-- little room. Looking along +Z, the screen's right is world -X: a yaw of +90 faces
			-- right. Framed from the body parts only (not accessories), and framed again once
			-- the joints have settled (a fresh clone's parts can sit apart for a frame or two,
			-- which made the whole-model box ~3x too tall: a tiny avatar).
			local camera = Instance.new("Camera")
			camera.FieldOfView = 30
			camera.Parent = vp
			vp.CurrentCamera = camera
			local function frameRig()
				local lo, hi = math.huge, -math.huge
				for _, part in rig:GetChildren() do
					if part:IsA("BasePart") and part ~= root then
						lo = math.min(lo, part.Position.Y - part.Size.Y / 2)
						hi = math.max(hi, part.Position.Y + part.Size.Y / 2)
					end
				end
				if hi <= lo or hi - lo > 12 then
					lo, hi = -3, 2.5 -- (a standard R15's)
				end
				local h = math.max(3, hi - lo)
				local dist = (h * 0.6) / math.tan(math.rad(15))
				local mid = Vector3.new(0, (lo + hi) / 2, 0)
				camera.CFrame = CFrame.lookAt(mid + Vector3.new(0, 0.3, -dist), mid)
			end
			frameRig()
			self.reframe = { frameRig, 0.35 }
			-- on screen BEFORE the tracks load: a track loaded while its Animator is outside the
			-- DataModel never advances (it sat at 0 s: the frozen pose), even once it's parented
			vp.Parent = frame
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			local tracks = {}
			for name, id in ANIMS do
				local anim = Instance.new("Animation")
				anim.AnimationId = id
				local track = animator:LoadAnimation(anim)
				track.Looped = name ~= "air"
				tracks[name] = track
			end
			self.rig, self.tracks = rig, tracks
			self.yaw = if self.view == "side" then 90 else 0
			thumb.Visible = false
			local current = self.state
			self.state = ""
			self:Set(current)
		end)
		if not ok then
			warn(`Minigames: avatar rig failed ({err}); showing the thumbnail`)
		end
	end)
	return self
end

return Avatar
