--[[
	The ONE "trailer active" flag (the vault's Launch/Trailer.md: "one flag that every timed
	pop-up honours, not a list of names"). The catalog feature `trailer` (the trailer director)
	sets it on the player it films; without that feature nothing ever sets it and every answer
	here is false, so any feature may ask it freely.

	  Trailer.active(player?) -> boolean   a shot is running (from its first red slate frame to its
	                                       end slate): stay quiet. No toast, offer, invite card,
	                                       banner or window of your own. (Client: player defaults
	                                       to the LocalPlayer. Server: pass the player.)
	  Trailer.musicHeld(player?) -> boolean  a shot is running OR trailer mode is on: no music
	                                       (SFX stay on: the trailer has its own track)
	  Trailer.pinnedSeed() -> number?      Studio only: the world seed an agent pinned for the
	                                       takes (Workspace attribute TrailerWorldSeed, set in Edit
	                                       before Play). A procedural world reads it at Start:
	                                       `local seed = Trailer.pinnedSeed() or Random.new():NextInteger(1, 1e9)`

	The core honours it already: the App drops toasts and "+N" pops while it is set (and opens
	only the windows a shot asks for), Sounds holds the music. A feature that draws its OWN
	pop-up (a ScreenGui of its own, a timed offer, a banner) checks Trailer.active first.
	Web analogy: a single `document.body.dataset.recording` flag every modal checks before it opens.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Trailer = {}

-- Player attributes, set by the trailer feature's server (they replicate to that player's client)
Trailer.SHOT_ATTR = "TrailerShot" -- the running shot's id (nil between shots)
Trailer.MODE_ATTR = "TrailerMode" -- true from the first shot until "Trailer: music back"
-- Workspace attribute (Studio, Edit datamodel, before Play): the world seed the takes are framed in
Trailer.SEED_ATTR = "TrailerWorldSeed"

local function who(player: Player?): Player?
	return player or Players.LocalPlayer
end

function Trailer.active(player: Player?): boolean
	local p = who(player)
	return p ~= nil and p:GetAttribute(Trailer.SHOT_ATTR) ~= nil
end

function Trailer.musicHeld(player: Player?): boolean
	local p = who(player)
	return p ~= nil and (p:GetAttribute(Trailer.SHOT_ATTR) ~= nil or p:GetAttribute(Trailer.MODE_ATTR) == true)
end

function Trailer.pinnedSeed(): number?
	if not RunService:IsStudio() then
		return nil
	end
	local v = Workspace:GetAttribute(Trailer.SEED_ATTR)
	return if type(v) == "number" then v else nil
end

-- (a client helper: fn() runs whenever the flag or trailer mode changes for the LocalPlayer)
function Trailer.watch(fn: () -> ()): () -> ()
	local p = Players.LocalPlayer
	if not p then
		return function() end
	end
	local a = p:GetAttributeChangedSignal(Trailer.SHOT_ATTR):Connect(fn)
	local b = p:GetAttributeChangedSignal(Trailer.MODE_ATTR):Connect(fn)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

return Trailer
