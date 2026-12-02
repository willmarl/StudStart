--[[
	The Mini Games' client start (docs/CONTRACT.md "Client Start"):
	  - the arcade: stepping onto the "MINI GAMES" pad in the AFK Pit opens the window (once per
	    step on; step off and on again to reopen it after closing)
	  - death or a respawn gives the keys back (client/Input) and closes the window
	  - Studio: PlayerGui.MinigamesApi (BindableFunction: "open" | "play" id | "top" id) for MCP
	    tests: opens the window straight on a game (the window's props.arg)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local AfkPitMath = require(Shared.Features.afkpit.AfkPitMath)
local MinigameMath = require(Shared.Features.minigames.MinigameMath)
local Input = require(script.Parent.Input)

local MinigamesClient = {}

local player = Players.LocalPlayer

-- Is the character's root standing on the arcade pad (AfkPitMath.layout().arcade)?
local function onArcade(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local slot = AfkPitMath.layout().arcade
	local rel = root.Position - slot.center
	return math.abs(rel.X) <= slot.size.X / 2 and math.abs(rel.Z) <= slot.size.Z / 2 and rel.Y > 0 and rel.Y < 8
end

function MinigamesClient.Start(ctx: any)
	-- the arcade pad: an edge (off -> on) opens the window
	task.spawn(function()
		local was = false
		while true do
			task.wait(0.2)
			local now = onArcade()
			if now and not was then
				ctx.App.open("minigames")
			end
			was = now
		end
	end)

	-- death or a respawn: the keys come back, the window goes
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				if Input.holding() then
					Input.releaseAll()
					ctx.App.open(nil)
				end
			end)
		end
	end
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		if Input.holding() then
			Input.releaseAll()
			ctx.App.open(nil)
		end
		watch(character)
	end)

	if RunService:IsStudio() then
		local api = Instance.new("BindableFunction")
		api.Name = "MinigamesApi"
		api.OnInvoke = function(action: string, id: string?)
			if action == "open" then
				ctx.App.open("minigames")
			elseif (action == "play" or action == "top") and MinigameMath.game(id) then
				ctx.App.open(nil)
				task.defer(ctx.App.open, "minigames", { kind = action, id = id })
			end
			return { Ok = true }
		end
		api.Parent = player:WaitForChild("PlayerGui")
	end
end

return MinigamesClient
