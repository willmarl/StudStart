--[[
	The trailer's player input: a shot's `pilot` keys ({ t, gas 0..1, steer -1..1, jump? }) drive
	the real character through Humanoid:Move, the same path the thumbstick takes, so the footage
	is the game's own movement (its speed, its animations, its jumps).

	gas walks forward, steer turns the walk to the side; both in the frame the character faced
	when the pilot took over (TrailerPilot.begin), so a dolly or orbit camera doesn't swing the
	direction. jump = true jumps (held keys jump again on landing).

	A vehicle game drives its car instead: replace set / release with writes to its own input
	table (SpiritDrift: the car's CarInput.touch = { stick, x = steer, y = -gas, drift }), and
	available() with "the car is spawned".

	TrailerPilot.available() -> boolean
	TrailerPilot.begin()        the heading the keys are relative to (the character's now)
	TrailerPilot.set(key)
	TrailerPilot.release()      the input let go
]]

local Players = game:GetService("Players")

local TrailerPilot = {}

local frame: CFrame? = nil

local function humanoid(): Humanoid?
	local char = Players.LocalPlayer.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	return h
end

local function rootCFrame(): CFrame?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.CFrame else nil
end

function TrailerPilot.available(): boolean
	local h = humanoid()
	return h ~= nil and h.Health > 0
end

function TrailerPilot.begin()
	local cf = rootCFrame()
	if cf then
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if look.Magnitude < 1e-3 then
			look = Vector3.new(0, 0, -1)
		end
		frame = CFrame.lookAt(Vector3.zero, look.Unit)
	else
		frame = CFrame.identity
	end
end

function TrailerPilot.set(key: any)
	local h = humanoid()
	if not h then
		return
	end
	if not frame then
		TrailerPilot.begin()
	end
	local gas = math.clamp(tonumber(key.gas) or 0, 0, 1)
	local steer = math.clamp(tonumber(key.steer) or 0, -1, 1)
	local f = frame :: CFrame
	local dir = f.LookVector * gas + f.RightVector * steer
	h:Move(if dir.Magnitude > 1 then dir.Unit else dir, false)
	if key.jump == true then
		h.Jump = true
	end
end

function TrailerPilot.release()
	local h = humanoid()
	if h then
		h:Move(Vector3.zero, false)
		h.Jump = false
	end
	frame = nil
end

return TrailerPilot
