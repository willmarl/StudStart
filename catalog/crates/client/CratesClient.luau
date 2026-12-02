--[[
	Crates' client start: the stations' opening (client/CrateStations) and the pads. Stepping ONTO
	a crate pad opens that tier's window (App.open("crate", tierId)); stepping off closes it (only
	if the crate window is still the open one). Standing still on a pad after closing the window
	doesn't reopen it: only the next step on does (an edge, not a state).
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CrateStations = require(script.Parent.CrateStations)
local CrateState = require(script.Parent.CrateState)

local CratesClient = {}

local POLL = 0.15

-- The tier whose pad this root stands on (over its top face, a little above), or nil.
local function padUnder(root: BasePart): string?
	local crates = Workspace:FindFirstChild("Crates")
	local pads = crates and crates:FindFirstChild("Pads")
	if not pads then
		return nil
	end
	-- (only the pads themselves carry CrateId: each pad's larger rim sits under it too, and
	-- answering "nil" for a rim found first hid the pad; Studio run 2026-11-30)
	for _, pad in pads:GetChildren() do
		local id = pad:GetAttribute("CrateId")
		if pad:IsA("BasePart") and type(id) == "string" then
			local rel = pad.CFrame:PointToObjectSpace(root.Position)
			local half = pad.Size / 2
			if math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y > 0 and rel.Y < 7 then
				return id
			end
		end
	end
	return nil
end

function CratesClient.Start(ctx: any)
	CrateStations.Start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local was: string? = nil
		while true do
			task.wait(POLL)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- (while a station plays, the camera is scripted but the character stays put)
			local now = if root then padUnder(root) else nil
			if now ~= was then
				if now then
					ctx.App.open("crate", now)
				elseif CrateState.open then
					ctx.App.open(nil)
				end
				was = now
			end
		end
	end)
end

return CratesClient
