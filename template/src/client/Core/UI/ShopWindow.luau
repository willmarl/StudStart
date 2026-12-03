--[[
	The Shop: every Robux item (Shared/Core/StoreMath: the core's passes and currency packs, then
	each feature's products), one StudKit shop card each. A card is the buy button; a pass you own
	says "Owned"; an item a live server can't sell yet (no Roblox id, or the store off sale:
	StoreMath.soon) says SOON there (in Studio it's a free test purchase). Opened by the nav's Shop
	and the currency counter's "+" (arg "packs").
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ItemCard = require(StudKit.Components.ItemCard)
local ScrollGrid = require(StudKit.Components.ScrollGrid)
local StoreMath = require(Shared.Core.StoreMath)
local Remotes = require(Shared.Core.Remotes)

local e = React.createElement

local TITLES = { pass = "Passes", pack = "Currency", product = "Specials" }
local ORDER = { "pass", "pack", "product" }

return function(props: any)
	local save = props.save
	local studio = RunService:IsStudio()
	local function buy(item: any)
		task.spawn(function()
			local res = Remotes.Function("StorePrompt"):InvokeServer(item.key)
			if type(res) == "table" and not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end
	local sections = {}
	for _, kind in ORDER do
		local items = {}
		for _, item in StoreMath.items() do
			-- (shop = false: sold in its feature's own window; shopHideAttr true on the player:
			-- hidden here, e.g. a Starter Pack already bought)
			local hidden = item.shopHideAttr and Players.LocalPlayer and Players.LocalPlayer:GetAttribute(item.shopHideAttr) == true
			if item.kind == kind and item.shop ~= false and not hidden then
				local owned = item.kind == "pass" and save and save.Passes and save.Passes[item.key]
				table.insert(items, e(ItemCard, {
					key = item.key,
					layout = "shop",
					name = item.name,
					image = item.icon,
					sub = item.desc,
					rarity = if kind == "pass" then "Epic" elseif kind == "pack" then "Rare" else "Legendary",
					state = if owned then "owned" else "normal",
					soon = StoreMath.soon(item, studio),
					price = { amount = item.price, currency = "robux" },
					onActivated = if owned then nil else function()
						buy(item)
					end,
				}))
			end
		end
		if #items > 0 then
			table.insert(sections, { title = TITLES[kind], items = items })
		end
	end
	return e(Window, { title = "Shop", icon = "shop", headerVariant = "gold", size = "L", onClose = props.onClose }, {
		Grid = e(ScrollGrid, { sections = sections, cell = Vector2.new(220, 260), gap = 16, Size = UDim2.fromScale(1, 1) }),
	})
end
