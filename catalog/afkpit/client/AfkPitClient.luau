--[[
	The AFK Pit's client (docs/CONTRACT.md "Client Start"):
	  - the floating "+N" over your head each time a spot pays (the AfkPitGain event): a StudKit
	    WorldText that rises and fades, at most a few at once (DigPower's Pit kept its "+N" pops
	    in a small zone so AFK training reads as progress)
	  - a Robux spot's "Unlock" prompt (a ProximityPrompt the server puts on the pad) prompts its
	    game pass through the core store (StorePrompt: SOON on a live server until it can sell,
	    StoreMath.live = an id and the store on sale; a free test purchase in Studio)
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local WorldText = require(Shared.UI.StudKit.Components.WorldText)
local Format = require(Shared.UI.StudKit.Core.Format)

local AfkPitClient = {}

local RISE = 2.5 -- studs the "+N" rises
local LIFE = 1.1 -- seconds it shows
local MAX_POPS = 4

local player = Players.LocalPlayer
local live: { BillboardGui } = {}

local function pop(amount: number)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	if #live >= MAX_POPS then
		local oldest = table.remove(live, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	local gui = WorldText.new({
		parent = head,
		offset = Vector3.new(0, 2.2, 0),
		size = 1.6,
		title = `+{Format.short(amount)}`,
		style = Game.currency.style or "gold",
		alwaysOnTop = true,
	})
	table.insert(live, gui)
	local started = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - started) / LIFE
		if k >= 1 or not gui.Parent then
			conn:Disconnect()
			local i = table.find(live, gui)
			if i then
				table.remove(live, i)
			end
			gui:Destroy()
			return
		end
		gui.StudsOffsetWorldSpace = Vector3.new(0, 2.2 + RISE * k, 0)
	end)
end

function AfkPitClient.Start(ctx: any)
	ctx.Remotes.Event("AfkPitGain").OnClientEvent:Connect(function(amount)
		if type(amount) == "number" and amount > 0 then
			pop(amount)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local pass = prompt:GetAttribute("Pass")
		if type(pass) ~= "string" or not prompt:IsDescendantOf(workspace:FindFirstChild("AfkPit") or game) then
			return
		end
		task.spawn(function()
			local ok, res = pcall(function()
				return ctx.Remotes.Function("StorePrompt"):InvokeServer(pass)
			end)
			if ok and type(res) == "table" and not res.Ok then
				ctx.App.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end)
end

return AfkPitClient
