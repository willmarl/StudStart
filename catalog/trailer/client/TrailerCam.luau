--[[
	The trailer's subject frames and camera pose. A frame is a flat CFrame (no pitch or roll) at
	the subject, facing its way; a move's offsets ({ right, up, back }, studs) live in it
	(shared/TrailerMath.camAt).

	  TrailerCam.new(shot, anchors) -> cam    cam:pose(u, dt) -> CFrame?, fov?
	Subjects (client/TrailerSubjects finds them): player (its heading smoothed, so a sharp turn
	doesn't whip the camera), fight (the same frame: the look offset points at the action ahead),
	target (the model tagged TrailerTarget = shot.target; its position and facing eased), world
	(the server's anchor point and yaw). A missing subject falls back to the player (`missing`
	says which, for the client's warning).
]]

local TrailerSubjects = require(script.Parent:WaitForChild("TrailerSubjects"))
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrailerMath = require(Shared.Features.trailer.TrailerMath)

local TrailerCam = {}
TrailerCam.__index = TrailerCam

local function flat(pos: Vector3, dir: Vector3): CFrame
	local d = Vector3.new(dir.X, 0, dir.Z)
	if d.Magnitude < 1e-3 then
		d = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(pos, pos + d.Unit)
end

function TrailerCam.new(shot: any, anchors: any)
	local self = setmetatable({}, TrailerCam)
	self.shot = shot
	self.anchors = anchors or {}
	self.yaw = nil :: Vector3?
	self.pos = nil :: Vector3?
	self.target = nil :: Instance?
	self.scanAt = 0
	self.missing = nil :: string?
	return self
end

-- the subject's frame this frame
function TrailerCam:frame(dt: number): CFrame?
	local subject = self.shot.subject
	local anchors = self.anchors
	if subject == "world" then
		if typeof(anchors.point) == "Vector3" then
			return CFrame.new(anchors.point) * CFrame.Angles(0, tonumber(anchors.yaw) or 0, 0)
		end
		self.missing = "world anchor"
	end
	if subject == "target" then
		if not (self.target and self.target.Parent) and os.clock() >= self.scanAt then
			self.scanAt = os.clock() + 0.5
			self.target = TrailerSubjects.target(anchors.target or self.shot.target)
		end
		local t = self.target
		if t then
			local p = (t :: any):GetPivot().Position
			local k = 1 - math.exp(-6 * dt)
			self.pos = if self.pos then (self.pos :: Vector3):Lerp(p, k) else p
			-- eased: a target turning to face something would whip a far camera round
			local head = TrailerSubjects.facing(t)
			local ky = 1 - math.exp(-2.5 * dt)
			self.yaw = if self.yaw then (self.yaw :: Vector3):Lerp(head, ky) else head
			return flat(self.pos :: Vector3, self.yaw :: Vector3)
		end
		self.missing = `target {tostring(self.shot.target)}`
	end
	-- player / fight (and the fallback)
	local cf = TrailerSubjects.player()
	if not cf then
		return nil
	end
	local look = cf.LookVector
	local k = 1 - math.exp(-3 * dt)
	self.yaw = if self.yaw then (self.yaw :: Vector3):Lerp(look, k) else look
	return flat(cf.Position, self.yaw :: Vector3)
end

-- the camera at u (0..1 of the move): nil for the chase camera (the game's own keeps running)
function TrailerCam:pose(u: number, dt: number): (CFrame?, number?)
	local cam = self.shot.cam
	local eye, look = TrailerMath.camAt(cam, u)
	if not eye or not look then
		return nil, nil
	end
	local f = self:frame(dt)
	if not f then
		return nil, nil
	end
	local e = f:PointToWorldSpace(Vector3.new(eye[1], eye[2], eye[3]))
	local l = f:PointToWorldSpace(Vector3.new(look[1], look[2], look[3]))
	if (l - e).Magnitude < 0.1 then
		return nil, nil
	end
	return CFrame.lookAt(e, l), cam.fov
end

return TrailerCam
