--[[
	What the trailer's camera films: the game fills this in where its subjects aren't the default.

	  TrailerSubjects.player() -> CFrame?
	      the player's frame: by default the character's root part. A vehicle game returns its
	      car's pivot (the car model, not the seated character), a top-down game its avatar.
	  TrailerSubjects.target(name) -> Instance?
	      a `target` shot's subject: by default the first Model or BasePart in the Workspace
	      whose attribute TrailerTarget equals `name`. The game's Dev lever that spawns a boss or
	      a foe for a shot tags it: model:SetAttribute("TrailerTarget", "boss").
	  TrailerSubjects.facing(inst) -> Vector3
	      the way a target faces (its pivot's LookVector by default). A model whose face is its
	      pivot's side returns that (or the shot's orbit angles say where the face is).

	client/TrailerCam calls these every frame (target lookups are rescanned at most twice a second).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local TrailerSubjects = {}

function TrailerSubjects.player(): CFrame?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.CFrame
	end
	return nil
end

function TrailerSubjects.target(name: string?): Instance?
	if not name then
		return nil
	end
	for _, d in Workspace:GetDescendants() do
		if (d:IsA("Model") or d:IsA("BasePart")) and d:GetAttribute("TrailerTarget") == name then
			return d
		end
	end
	return nil
end

function TrailerSubjects.facing(inst: Instance): Vector3
	return (inst :: any):GetPivot().LookVector
end

return TrailerSubjects
