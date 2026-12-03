--[[
	Free Rewards' client start (the station in the world; there is no HUD entry):
	  - the plate: the server sets the LocalPlayer attribute FreeRewardsOnPad (Shared FreeStation
	    .PAD_ATTR) while your character stands on it. Stepping ON opens the window
	    (App.open("freerewards")); stepping off closes it, only if it is still the open one
	    (FreeRewardsState). Standing still after closing it doesn't reopen it: only the next step
	    on does (an edge, not a state: FreeStation.edge), like the crates' pads. While you stand on
	    it its label hides (it would float between the camera and the chest).
	  - your own view of the station (workspace.FreeRewards, built by the server for everyone):
	    unclaimed it glows, sparkles and wears the "FREE!" badge; once YOUR FreeRewardsClaimed is
	    true it stops glowing and its label says "Claimed" (FreeStation.setClaimed, local only:
	    the server's parts aren't changed for anyone else).
	Web analogy: a client-side effect on one user's session flag; the shared page stays the same.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FreeStation = require(Shared.Features.freerewards.FreeStation)
local FreeRewardsState = require(script.Parent.FreeRewardsState)

local FreeRewardsClient = {}

local CLAIMED = "FreeRewardsClaimed"

-- the plate's label (workspace.FreeRewards.Pad.FreeLabel) shown or hidden
local function showLabel(show: boolean)
	local folder = Workspace:FindFirstChild("FreeRewards")
	local pad = folder and folder:FindFirstChild("Pad")
	local label = pad and pad:FindFirstChild("FreeLabel")
	if label and label:IsA("BillboardGui") then
		label.Enabled = show
	end
end

function FreeRewardsClient.Start(ctx: any)
	local player = Players.LocalPlayer

	-- the plate: open on the step on, close on the step off (only our own window)
	local was = player:GetAttribute(FreeStation.PAD_ATTR) == true
	player:GetAttributeChangedSignal(FreeStation.PAD_ATTR):Connect(function()
		local now = player:GetAttribute(FreeStation.PAD_ATTR) == true
		showLabel(not now)
		local action = FreeStation.edge(was, now, FreeRewardsState.open)
		if action == "open" then
			ctx.App.open("freerewards")
		elseif action == "close" then
			ctx.App.open(nil)
		end
		was = now
	end)

	-- the station's look for this player (the attribute is nil until the save loads: the
	-- station keeps the look the server built, the unclaimed one)
	local shown: boolean? = nil
	local function apply()
		local folder = Workspace:FindFirstChild("FreeRewards")
		local claimed = player:GetAttribute(CLAIMED)
		if folder and type(claimed) == "boolean" and claimed ~= shown then
			FreeStation.setClaimed(folder, claimed)
			shown = claimed
		end
	end
	player:GetAttributeChangedSignal(CLAIMED):Connect(apply)
	Workspace.ChildAdded:Connect(function(c)
		if c.Name == "FreeRewards" then
			shown = nil
			task.defer(apply) -- (its parts arrive with it; defer one step to be sure)
		end
	end)
	apply()
end

return FreeRewardsClient
