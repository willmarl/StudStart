--[[
	Creates (server) or finds (client) every remote: the core's below plus each installed
	feature's (its manifest `remotes`, via the generated Registry). A feature never edits this file.

	Web terms: a RemoteFunction is an RPC endpoint (request -> response), a RemoteEvent a
	websocket message. Every client -> server call is a PUBLIC endpoint: validate every argument.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Features = require(script.Parent.Features)

local FOLDER = "Remotes"

-- The core's own remotes.
local CORE_FUNCTIONS = {
	"GetSave", -- () -> the save snapshot (Core/State asks once at start; then "Save" pushes)
	"StorePrompt", -- (key) -> { Ok, Reason?, Simulated? }: buy a pass / product (Server/Core/Store)
	"Dev", -- (action, value?) -> any: a Dev panel button (Studio / Config/Game.admins only)
}
local CORE_EVENTS = {
	"Save", -- server -> client (snapshot): your save changed
	"Toast", -- server -> client (text, kind?, icon?): a toast ("info" | "success" | "error" | "levelUp")
	"Gain", -- server -> client (amount, kind?): a "+N" pop by the currency counter
	"Setting", -- client -> server (key, value): a saved preference (Music, Sfx)
	"Purchased", -- server -> client (key, name): a Robux purchase landed (the purchase flash)
}

local Remotes = {}

local function names(): ({ string }, { string })
	local fns, evs = Features.remotes()
	local allF, allE = table.clone(CORE_FUNCTIONS), table.clone(CORE_EVENTS)
	table.move(fns, 1, #fns, #allF + 1, allF)
	table.move(evs, 1, #evs, #allE + 1, allE)
	return allF, allE
end

Remotes.names = names

local folder: Folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER) :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER
	end
	local fns, evs = names()
	for _, n in fns do
		if not folder:FindFirstChild(n) then
			local r = Instance.new("RemoteFunction")
			r.Name = n
			r.Parent = folder
		end
	end
	for _, n in evs do
		if not folder:FindFirstChild(n) then
			local r = Instance.new("RemoteEvent")
			r.Name = n
			r.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER) :: Folder
end

function Remotes.Function(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

function Remotes.Event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
