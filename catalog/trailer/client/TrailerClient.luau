--[[
	The trailer director, client side (the vault's Launch/Trailer.md). The server says:
	  slate  the screen goes pure red (255, 0, 0) and the shot's UI mode starts; open windows close
	  open   (under the slate) open that window: the shot shows the real one
	  roll   the camera goes to the move's first key under the slate, waits for steady frames
	         (streaming, pooled scenery; at most the shot's steadyMax), the pilot's lead-in (keys
	         with t < 0) gets the player moving, then the slate drops on the move's first frame
	         ("rolled"), the move and the pilot run dur + TAIL, a 1 s red end slate, everything
	         is put back ("done"). A reel's shot (holdEnd) leaves its end slate up for the next.
	  stop   end now (a failed setup, Trailer: stop); Backslash stops a shot from the keyboard
	  slateTest  red for a moment (frame the capture on it)

	From the first red frame to the end slate: the App holds every toast, "+N" pop and window the
	shot doesn't open itself (App.hold + the trailer flag, Shared/Core/Trailer: every timed
	pop-up honours it), TrailerHud hides what the UI mode drops, and the core's Sounds holds the
	music (the flag again; it stays off between shots while trailer mode is on).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrailerShots = require(Shared.Features.trailer.TrailerShots)
local TrailerMath = require(Shared.Features.trailer.TrailerMath)
local TrailerHud = require(script.Parent:WaitForChild("TrailerHud"))
local TrailerPilot = require(script.Parent:WaitForChild("TrailerPilot"))
local TrailerCam = require(script.Parent:WaitForChild("TrailerCam"))

local TrailerClient = {}

local STEADY_FRAMES = 15 -- frames in a row under 1/40 s before the roll
local CAM_BIND = "TrailerCam"
local PILOT_BIND = "TrailerPilot"

function TrailerClient.Start(ctx: any)
	local player = Players.LocalPlayer
	local remote = ctx.Remotes.Event("Trailer")

	local gui = Instance.new("ScreenGui")
	gui.Name = TrailerHud.OWN
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1000000 -- (over every other UI, windows and toasts included)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local slate = Instance.new("Frame")
	slate.Name = "Slate"
	local c = TrailerShots.SLATE
	slate.BackgroundColor3 = Color3.fromRGB(c[1], c[2], c[3])
	slate.BackgroundTransparency = 0
	slate.BorderSizePixel = 0
	slate.Size = UDim2.fromScale(1, 1)
	slate.ZIndex = 100
	slate.Visible = false
	slate.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local cur: any = nil -- { id, shot, restore, camera?, holdEnd }

	-- the App's hold: no toasts or "+N" pops, no window but the shot's own (nil lifts it)
	local function appHold(h: any?)
		local App = ctx.App
		if App and App.hold then
			pcall(App.hold, h)
		end
	end

	local function unbind()
		pcall(RunService.UnbindFromRenderStep, RunService, CAM_BIND)
		pcall(RunService.UnbindFromRenderStep, RunService, PILOT_BIND)
		TrailerPilot.release()
	end

	local function finish(run: any, tell: boolean)
		if cur ~= run then
			return
		end
		cur = nil
		unbind()
		if run.camera then
			-- (a stopped shot too: the game's own camera takes over again)
			local camera = Workspace.CurrentCamera
			camera.CameraType = run.camera.type
			camera.FieldOfView = run.camera.fov
		end
		if run.restore then
			run.restore()
		end
		appHold(nil)
		-- (a reel's shot keeps its end slate up until the next shot's start slate)
		slate.Visible = tell and run.holdEnd == true
		if tell then
			remote:FireServer({ kind = "done", id = run.id })
		end
	end

	local function begin(id: string, holdEnd: boolean?)
		if cur then
			finish(cur, false)
		end
		local shot = TrailerShots.byId[id]
		if not shot then
			return
		end
		slate.Visible = true
		cur = { id = id, shot = shot, holdEnd = holdEnd == true }
		appHold({ windows = TrailerMath.windowsOf(shot) })
		pcall(function()
			ctx.App.open(nil)
		end)
		cur.restore = TrailerHud.apply(shot.ui)
	end

	local function roll(run: any, anchors: any)
		local shot = run.shot
		local camera = Workspace.CurrentCamera
		local tc = TrailerCam.new(shot, anchors)
		local scripted = shot.cam.kind ~= "chase"
		if scripted then
			run.camera = { type = camera.CameraType, fov = camera.FieldOfView }
		end
		local rollAt: number? = nil
		local last = os.clock()

		if scripted then
			RunService:BindToRenderStep(CAM_BIND, Enum.RenderPriority.Camera.Value + 5, function()
				local now = os.clock()
				local dt = math.min(now - last, 0.1)
				last = now
				-- (u = 0 under the slate: the camera already sits at the move's first key)
				local u = if rollAt then math.clamp((now - rollAt) / shot.dur, 0, 1) else 0
				local cf, fov = tc:pose(u, dt)
				if cf then
					camera.CameraType = Enum.CameraType.Scriptable
					camera.CFrame = cf
					if fov then
						camera.FieldOfView = fov
					end
				end
			end)
		end

		-- steady frames under the slate. A shot timed to an event caps the wait (steadyMax): the
		-- event's clock runs while the client waits, and a slow PC hits the full cap every take
		local good, t0 = 0, os.clock()
		local maxWait = tonumber(shot.steadyMax) or TrailerMath.STEADY_MAX
		while good < STEADY_FRAMES and os.clock() - t0 < maxWait and cur == run do
			local dt = RunService.RenderStepped:Wait()
			good = if dt < 1 / 40 then good + 1 else 0
		end
		if cur ~= run then
			return
		end

		-- the pilot (from the first key's t: a negative t is the lead-in under the slate)
		local pilot = shot.pilot or {}
		local lead = if #pilot > 0 then math.max(0, -pilot[1].t) else 0
		local pilotAt = os.clock() + lead
		if #pilot > 0 and TrailerPilot.available() then
			TrailerPilot.begin()
			RunService:BindToRenderStep(PILOT_BIND, Enum.RenderPriority.Input.Value, function()
				TrailerPilot.set(TrailerMath.pilotAt(pilot, os.clock() - pilotAt))
			end)
		elseif #pilot > 0 then
			warn(`[trailer] {run.id}: nothing to drive (client/TrailerPilot.available() is false)`)
		end
		if lead > 0 then
			task.wait(lead)
		end
		if cur ~= run then
			return
		end

		-- roll: the slate drops on the move's first frame
		slate.Visible = false
		rollAt = os.clock()
		remote:FireServer({ kind = "rolled", id = run.id })
		task.wait(shot.dur + TrailerShots.TAIL)
		if cur ~= run then
			return
		end
		-- the end slate (the camera holds its last pose under it)
		slate.Visible = true
		pcall(RunService.UnbindFromRenderStep, RunService, PILOT_BIND)
		TrailerPilot.release()
		task.wait(TrailerShots.END_SLATE)
		if tc.missing then
			warn(`[trailer] {run.id}: the {tc.missing} wasn't found; the camera framed the player`)
		end
		finish(run, true)
	end

	remote.OnClientEvent:Connect(function(msg: any)
		if type(msg) ~= "table" then
			return
		end
		if msg.kind == "slate" then
			begin(msg.id, msg.holdEnd)
		elseif msg.kind == "open" and cur and cur.id == msg.id then
			pcall(function()
				ctx.App.open(msg.window)
			end)
		elseif msg.kind == "roll" and cur and cur.id == msg.id then
			local run = cur
			task.spawn(function()
				local ok, err = pcall(roll, run, msg.anchors)
				if not ok then
					warn(`[trailer] {run.id}: {err}`)
					finish(run, false)
					remote:FireServer({ kind = "stop", id = run.id })
				end
			end)
		elseif msg.kind == "stop" then
			if cur and (msg.id == nil or msg.id == cur.id) then
				finish(cur, false)
			elseif not cur then
				-- (a reel's held end slate, or a slate test: down)
				slate.Visible = false
			end
		elseif msg.kind == "slateTest" then
			if not cur then
				slate.Visible = true
				task.delay(tonumber(msg.dur) or 2, function()
					if not cur then
						slate.Visible = false
					end
				end)
			end
		end
	end)

	-- Backslash stops the shot (the vault's recording steps)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if processed or io.KeyCode ~= Enum.KeyCode.BackSlash or not cur then
			return
		end
		local run = cur
		finish(run, false)
		remote:FireServer({ kind = "stop", id = run.id })
	end)
end

return TrailerClient
