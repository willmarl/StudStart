--[[
	The game's own client code (the Foo plate needs none: the server builds it and the core HUD
	shows the "+N"). Start(ctx) runs after the core UI and every feature's client.
	-- TODO(agent): this game's client controllers start here.
]]

local GameClient = {}

function GameClient.Start(_ctx: any) end

return GameClient
