--[[
	Server entry (like a backend's main.ts): start the core, then every installed feature in
	`needs` order (Shared/Generated/Registry), then the game's own code. Nothing else lives here;
	`lune run add` never edits this file.

	Every feature's server module gets the same `ctx` (so no feature hunts for require paths):
	  ctx = { Data, Counters, Rewards, Store, Dev, Analytics, Notify, Remotes, Boosts, Features,
	          feature = <its id>, settings = <its manifest settings> }
	and returns nothing from Start (errors are caught and printed, so one broken feature never
	stops the rest).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = script.Parent
local Core = Server:WaitForChild("Core")

local Features = require(Shared.Core.Features)
local Data = require(Core.Data)
local Store = require(Core.Store)
local Dev = require(Core.Dev)

local base = {
	Data = Data,
	Counters = require(Core.Counters),
	Rewards = require(Core.Rewards),
	Store = Store,
	Dev = Dev,
	Analytics = require(Core.Analytics),
	Notify = require(Core.Notify),
	Owner = require(Core.GameOwner),
	Remotes = require(Shared.Core.Remotes),
	Boosts = require(Shared.Core.Boosts),
	Features = Features,
}

local function ctxFor(id: string?): any
	local ctx = table.clone(base)
	ctx.feature = id
	ctx.settings = if id then (Features.get(id).settings or {}) else {}
	return ctx
end

Data.Start()
Store.Start()
Dev.Start()
Players.PlayerAdded:Connect(function(player)
	base.Analytics.funnel(player, 1, "Joined")
end)

local featureFolder = Server:FindFirstChild("Features")
for _, id in Features.list() do
	local entry = Features.get(id)
	if entry.server then
		local ok, err = pcall(function()
			require(featureFolder:WaitForChild(id):WaitForChild(entry.server)).Start(ctxFor(id))
		end)
		if not ok then
			warn(`[Features] {id} failed to start: {err}`)
		end
	end
end

-- The game's own code last (it may use any feature).
local gameFolder = Server:FindFirstChild("Game")
if gameFolder and gameFolder:FindFirstChild("GameServer") then
	require(gameFolder.GameServer).Start(ctxFor(nil))
end
