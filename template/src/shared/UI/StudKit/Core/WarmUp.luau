--[[
	StudKit/Core/WarmUp: a warm-up at spawn, client only (docs/STYLE.md "Mobile rules").

	Why: the first time a phone draws something new (a particle texture, a material, a light, an
	image) its graphics driver can freeze the game for about a second. Studio never shows it. So
	once per session, a second after you spawn, each new visual is drawn once in front of the
	camera, nearly invisible (~0.97 transparency), for a couple of frames, then removed. No
	loading screen (one held live players 10-15 s): a rare hitch beats a long wait.

	WarmUp.onSpawn(fn): runs fn() once, a second after your character's root exists.
	WarmUp.run(steps): steps = { { name, build = function(at: CFrame, folder: Folder) -> list? } }.
	  Each build makes its visual at `at` (in front of the camera) inside `folder` and returns
	  what to clean up: Instances (destroyed) and / or functions (called, e.g. a React unmount).
	  Everything in `folder` and every returned Instance is ghosted (WarmUp.ghost) before the
	  frames are drawn; returned BaseParts drift a little each frame so trails draw too.
	WarmUp.ghost(root): every part, decal, trail, beam, particle, light and GUI under root at
	  ~0.97 transparency (already more transparent things stay as they are); emitters emit a few.
	WarmUp.gui(element): a kit composition (drawn near-invisible by its own props, e.g.
	  Sparkles `transparency = 0.97`) in its own ScreenGui under the game's Provider, as a step.
	Returns the names it warmed (WarmUp.last), for Studio tests.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Packages = require(script.Parent.Parent.Packages)
local Provider = require(script.Parent.Provider)
local GameTheme = require(script.Parent.Parent.GameTheme)

local WarmUp = {}

WarmUp.TRANSPARENCY = 0.97
WarmUp.FRAMES = 2 -- frames each visual stays drawn
WarmUp.DISTANCE = 12 -- studs in front of the camera
WarmUp.DELAY = 1 -- seconds after the spawn (the world settles first)
WarmUp.last = {} :: { string }

local T = WarmUp.TRANSPARENCY

local function ghostSequence(seq: NumberSequence): NumberSequence
	local keys = {}
	for _, k in seq.Keypoints do
		table.insert(keys, NumberSequenceKeypoint.new(k.Time, math.max(k.Value, T)))
	end
	return NumberSequence.new(keys)
end

local function ghostOne(x: Instance)
	if x:IsA("BasePart") then
		x.Transparency = math.max(x.Transparency, T)
		x.CastShadow = false
	elseif x:IsA("Decal") then -- (Texture is a Decal)
		x.Transparency = math.max(x.Transparency, T)
	elseif x:IsA("Trail") or x:IsA("Beam") then
		x.Transparency = ghostSequence(x.Transparency)
	elseif x:IsA("ParticleEmitter") then
		x.Transparency = ghostSequence(x.Transparency)
		x:Emit(3)
	elseif x:IsA("Light") then
		x.Brightness *= 1 - T
		x.Shadows = false
	elseif x:IsA("TextLabel") or x:IsA("TextButton") then
		x.TextTransparency = math.max(x.TextTransparency, T)
		x.TextStrokeTransparency = math.max(x.TextStrokeTransparency, T)
		x.BackgroundTransparency = math.max(x.BackgroundTransparency, T)
	elseif x:IsA("ImageLabel") or x:IsA("ImageButton") then
		x.ImageTransparency = math.max(x.ImageTransparency, T)
		x.BackgroundTransparency = math.max(x.BackgroundTransparency, T)
	elseif x:IsA("GuiObject") then
		x.BackgroundTransparency = math.max(x.BackgroundTransparency, T)
	end
end

function WarmUp.ghost(root: Instance)
	ghostOne(root)
	for _, x in root:GetDescendants() do
		ghostOne(x)
	end
end

-- A spot `DISTANCE` studs in front of the camera, facing it (everything there is on screen).
function WarmUp.spot(): CFrame
	local cam = workspace.CurrentCamera
	local cf = if cam then cam.CFrame else CFrame.new(0, 10, 0)
	return CFrame.lookAt((cf * CFrame.new(0, 0, -WarmUp.DISTANCE)).Position, cf.Position)
end

function WarmUp.run(steps: { any })
	local folder = Instance.new("Folder")
	folder.Name = "WarmUpClient"
	folder.Parent = workspace
	local at = WarmUp.spot()
	local cleanup: { any } = {}
	local drift: { BasePart } = {}
	local names = {}
	for _, step in steps do
		local ok, out = pcall(step.build, at, folder)
		if ok then
			table.insert(names, step.name)
			for _, x in (if type(out) == "table" then out else {}) do
				table.insert(cleanup, x)
				if typeof(x) == "Instance" then
					WarmUp.ghost(x)
					if x:IsA("BasePart") then
						table.insert(drift, x)
					end
				end
			end
		else
			warn("WarmUp: " .. tostring(step.name) .. " failed: " .. tostring(out))
		end
	end
	WarmUp.ghost(folder)
	for _ = 1, WarmUp.FRAMES do
		RunService.RenderStepped:Wait()
		for _, p in drift do
			if p.Parent then
				p.CFrame += at.RightVector * 0.6
			end
		end
	end
	RunService.RenderStepped:Wait()
	for _, x in cleanup do
		if type(x) == "function" then
			pcall(x)
		elseif typeof(x) == "Instance" then
			x:Destroy()
		end
	end
	folder:Destroy()
	WarmUp.last = names
	if RunService:IsStudio() then
		workspace:SetAttribute("WarmUpDone", table.concat(names, ",")) -- (local only: for Studio tests)
	end
	return names
end

-- A React element (a StudKit composition, drawn near-invisible by its own props) in its own
-- ScreenGui under the game's Provider, for one warm-up step: returns what WarmUp.run cleans up.
-- It waits (a few frames at most) for React to commit, so the frames that follow draw it.
function WarmUp.gui(element: any): { any }
	local gui = Instance.new("ScreenGui")
	gui.Name = "WarmUpGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -10
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = Packages.ReactRoblox.createRoot(gui)
	root:render(Packages.React.createElement(Provider.Provider, Provider.fromGameTheme(GameTheme), { WarmUp = element }))
	for _ = 1, 10 do
		if gui:FindFirstChildWhichIsA("ImageLabel", true) then
			break
		end
		RunService.RenderStepped:Wait()
	end
	return {
		function()
			root:unmount()
		end,
		gui,
	}
end

local spawned = false
function WarmUp.onSpawn(fn: () -> ())
	local player = Players.LocalPlayer
	local function go(char: Model)
		if spawned then
			return
		end
		if not char:WaitForChild("HumanoidRootPart", 10) then
			return
		end
		task.wait(WarmUp.DELAY)
		if spawned then
			return
		end
		spawned = true
		fn()
	end
	if player.Character then
		task.spawn(go, player.Character)
	end
	player.CharacterAdded:Connect(go)
end

return WarmUp
