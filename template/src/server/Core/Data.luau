--[[
	Player saves (ProfileStore). The ONE way to change a save is Data.Update(player, fn): fn
	edits the save table in place, and the client gets the new snapshot right after (the "Save"
	remote, batched to one push per frame). Shape and repair: Shared/Core/Save (pure).

	  Data.Get(player) -> save | nil          read only (nil while loading)
	  Data.Update(player, fn) -> ...          fn(save) -> ...; returns fn's results, nil when not loaded
	  Data.WaitFor(player, timeout?) -> save | nil
	  Data.OnLoaded(fn(player, save))         runs for every loaded save (also ones already loaded)
	  Data.OnRelease(fn(player, save))        just before a save is released (player leaving)

	In Studio with no DataStore access ProfileStore runs on a mock store (nothing is kept).
	Web analogy: a session-locked row (one server writes a player's save at a time).
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
-- (Vendor, not Packages: Wally owns any folder named Packages and .gitignore drops it)
local ProfileStore = require(ServerScriptService.Server.Vendor.ProfileStore)
local Game = require(Shared.Config.Game)
local Save = require(Shared.Core.Save)
local Remotes = require(Shared.Core.Remotes)

local Data = {}

local fragments = Save.fragments()
local store = ProfileStore.New(Game.dataStore, Save.template(fragments))
local profiles: { [Player]: any } = {}
local loadedHooks: { (Player, any) -> () } = {}
local releaseHooks: { (Player, any) -> () } = {}
local dirty: { [Player]: boolean } = {}

local function push(player: Player)
	if dirty[player] then
		return
	end
	dirty[player] = true
	task.defer(function()
		dirty[player] = nil
		local p = profiles[player]
		if p and player.Parent then
			Remotes.Event("Save"):FireClient(player, p.Data)
		end
	end)
end

function Data.Get(player: Player): any?
	local p = profiles[player]
	return p and p.Data
end

function Data.Update(player: Player, fn: (any) -> ...any): ...any
	local p = profiles[player]
	if not p then
		return nil
	end
	local results = table.pack(fn(p.Data))
	push(player)
	return table.unpack(results, 1, results.n)
end

function Data.WaitFor(player: Player, timeout: number?): any?
	local t0 = os.clock()
	while player.Parent and not profiles[player] and os.clock() - t0 < (timeout or 30) do
		task.wait(0.1)
	end
	return Data.Get(player)
end

function Data.OnLoaded(fn: (Player, any) -> ())
	table.insert(loadedHooks, fn)
	for player, p in profiles do
		task.spawn(fn, player, p.Data)
	end
end

function Data.OnRelease(fn: (Player, any) -> ())
	table.insert(releaseHooks, fn)
end

-- Wipes a save back to the template (the Dev panel's "Reset save").
function Data.Reset(player: Player)
	Data.Update(player, function(d)
		for k in d do
			d[k] = nil
		end
		for k, v in Save.template(fragments) do
			d[k] = v
		end
	end)
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		player:Kick("Your save couldn't load. Please rejoin.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	Save.sanitize(profile.Data, fragments)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your save was opened on another server. Please rejoin.")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	-- leaderstats: the currency on the player list (Roblox shows it top right)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local value = Instance.new("IntValue")
	value.Name = Game.currency.name
	value.Value = profile.Data[Game.currency.key]
	value.Parent = stats
	stats.Parent = player
	for _, fn in loadedHooks do
		task.spawn(fn, player, profile.Data)
	end
	push(player)
end

function Data.Start()
	Remotes.Function("GetSave").OnServerInvoke = function(player)
		return Data.Get(player)
	end
	Remotes.Event("Setting").OnServerEvent:Connect(function(player, key, value)
		if (key == "Music" or key == "Sfx") and type(value) == "boolean" then
			Data.Update(player, function(d)
				d.Settings[key] = value
			end)
		end
	end)
	-- keep leaderstats in step with the save
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, p in profiles do
				local stats = player:FindFirstChild("leaderstats")
				local v = stats and stats:FindFirstChild(Game.currency.name)
				if v then
					v.Value = p.Data[Game.currency.key]
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local p = profiles[player]
		if p then
			for _, fn in releaseHooks do
				pcall(fn, player, p.Data)
			end
			profiles[player] = nil
			p:EndSession()
		end
	end)
end

return Data
