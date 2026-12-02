--[[
	Client entry (like a frontend's main.tsx): the core (save state, sounds, the UI), then every
	installed feature's client module in `needs` order, then the game's own client code.
	`lune run add` never edits this file.

	A feature's client module gets ctx = { State, Remotes, App (open / push), Boosts, Features,
	feature, settings } and may Start controllers (world effects, attribute badges...).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Client = script.Parent
local Core = Client:WaitForChild("Core")

local Features = require(Shared.Core.Features)
local State = require(Core.State)
local App = require(Core.UI.App)

State.Start()
require(Core.Sounds).Start()
App.Start()
-- world text (StudKit WorldText): one shared driver for every floating label
require(Shared.UI.StudKit.Components.WorldText).drive()

local base = {
	State = State,
	Remotes = require(Shared.Core.Remotes),
	App = App,
	Boosts = require(Shared.Core.Boosts),
	Features = Features,
}

local featureFolder = Client:FindFirstChild("Features")
for _, id in Features.list() do
	local entry = Features.get(id)
	if entry.client then
		local ctx = table.clone(base)
		ctx.feature = id
		ctx.settings = entry.settings or {}
		local ok, err = pcall(function()
			require(featureFolder:WaitForChild(id):WaitForChild(entry.client)).Start(ctx)
		end)
		if not ok then
			warn(`[Features] {id} client failed to start: {err}`)
		end
	end
end

local gameFolder = Client:FindFirstChild("Game")
if gameFolder and gameFolder:FindFirstChild("GameClient") then
	local ctx = table.clone(base)
	ctx.settings = {}
	require(gameFolder.GameClient).Start(ctx)
end
