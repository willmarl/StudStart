--[[
	GAME-OWNED: the Roblox ids of products and passes created on Roblox, by key. A feature's copy
	keeps productId = 0; its real id lives here, so updating a feature never loses an id.
	`lune run doctor` lists every item still at 0.

	  ProductIds.products = { DailySkip = 1234567890 }
	  ProductIds.passes = { Coins2 = 123456 }
]]

return {
	products = {},
	passes = {},
}
