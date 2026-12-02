--[[
	The game's identity: the one file `lune run new` fills in (name, currency). Everything else
	reads these instead of hard-coding "Coins", so a rename is one edit here.
]]

local Game = {}

Game.name = "{{gameName}}"

-- The soft currency (the one the Foo plate pays, the Shop's packs top up, rewards grant).
-- `key` is the save field and the analytics currency name; `name` is what players read.
Game.currency = { key = "{{currency}}", name = "{{currency}}", icon = "coin", style = "gold" }

-- ProfileStore's DataStore name. Bump the suffix only to start everyone over (never in a live game).
Game.dataStore = "PlayerData_v1"

-- UserIds allowed to use the Dev panel in a live server (Studio always may).
Game.admins = {}

return Game
