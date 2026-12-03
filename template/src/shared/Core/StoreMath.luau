--[[
	The store's rules, PURE: every Robux item in one list (the core's passes and packs from
	Config/Store, each feature's manifest `products` and `passes`), with its real id from
	Config/ProductIds. The server's Core/Store and the Shop window both read this; doctor checks it.

	An item: { key, kind = "pass" | "pack" | "product", name, price, id, icon, desc?,
	           feature? (who sells it), amount? (packs), boost? (passes),
	           shop? (false = not listed in the Shop window: sold only in its feature's window),
           shopHideAttr? (a LocalPlayer attribute: true hides the card, e.g. a bought Starter Pack) }

	  StoreMath.items() / .get(key) / .byId(kind, id)
	  StoreMath.onSale() -> boolean            Config/Store's on-sale switch (false until launch)
	  StoreMath.live(item) -> boolean          a live server may prompt it: a real id AND on sale
	  StoreMath.soon(item, studio) -> boolean  "SOON": a live server that can't sell it yet
	  StoreMath.test(item, studio) -> boolean  "TEST": Studio's free test purchase of such an item
	Every window and the server ask these; none decides SOON or TEST from the id alone
	(tools/checks/onsale).
]]

local Store = require(script.Parent.Parent.Config.Store)
local ProductIds = require(script.Parent.Parent.Config.ProductIds)
local Features = require(script.Parent.Features)

local StoreMath = {}

local cache: { any }? = nil

function StoreMath.items(): { any }
	if cache then
		return cache
	end
	local out = {}
	for key, p in Store.passes do
		table.insert(out, {
			key = key,
			kind = "pass",
			name = p.name,
			price = p.price,
			id = ProductIds.passes[key] or p.passId or 0,
			icon = p.icon,
			desc = p.desc,
			boost = p.boost,
		})
	end
	for _, p in Store.packs do
		table.insert(out, {
			key = p.key,
			kind = "pack",
			name = p.name,
			price = p.price,
			id = ProductIds.products[p.key] or p.productId or 0,
			icon = p.icon,
			amount = p.amount,
		})
	end
	for _, p in Features.collect("products") do
		table.insert(out, {
			key = p.key,
			kind = "product",
			name = p.name,
			price = p.price,
			id = ProductIds.products[p.key] or p.productId or 0,
			icon = p.icon,
			desc = p.desc,
			feature = p.feature,
			shop = p.shop, -- false = sold only in its feature's own window (Skip Day, spin packs)
			shopHideAttr = p.shopHideAttr, -- true on the player = hidden in the Shop (bought once, expired)
		})
	end
	for _, p in Features.collect("passes") do
		table.insert(out, {
			key = p.key,
			kind = "pass",
			name = p.name,
			price = p.price,
			id = ProductIds.passes[p.key] or p.passId or 0,
			icon = p.icon,
			desc = p.desc,
			boost = p.boost,
			feature = p.feature,
			shopHideAttr = p.shopHideAttr,
		})
	end
	table.sort(out, function(a, b)
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		return a.price < b.price
	end)
	cache = out
	return out
end

function StoreMath.get(key: string): any?
	for _, item in StoreMath.items() do
		if item.key == key then
			return item
		end
	end
	return nil
end

-- The item a receipt / pass id belongs to.
function StoreMath.byId(kind: string, id: number): any?
	if id == 0 then
		return nil
	end
	for _, item in StoreMath.items() do
		if item.id == id and (item.kind == "pass") == (kind == "pass") then
			return item
		end
	end
	return nil
end

-- Config/Store's on-sale switch: false until launch (every item SOON live, even with a real id).
function StoreMath.onSale(): boolean
	return Store.onSale == true
end

-- May a live server prompt this item? Only with a Roblox id AND the store on sale (items are
-- created off sale: before launch a prompt would fail).
function StoreMath.live(item: any): boolean
	return item ~= nil and item.id ~= 0 and StoreMath.onSale()
end

-- A live server can't sell it yet ("SOON"); Studio buys it free instead (StoreMath.test).
function StoreMath.soon(item: any, studio: boolean): boolean
	return not studio and not StoreMath.live(item)
end

-- Studio's free test purchase ("TEST"): an item a live server couldn't sell yet.
function StoreMath.test(item: any, studio: boolean): boolean
	return studio == true and item ~= nil and not StoreMath.live(item)
end

-- The cheapest pack that covers `short` currency (the top-up a darkened buy button offers),
-- else the biggest. d = the save (packs may scale with progress).
function StoreMath.topUp(short: number, d: any): any?
	local best, biggest = nil, nil
	for _, p in Store.packs do
		local amount = Store.packAmount(p, d)
		if not biggest or amount > biggest.amount then
			biggest = { key = p.key, amount = amount, price = p.price }
		end
		if amount >= short and (not best or p.price < best.price) then
			best = { key = p.key, amount = amount, price = p.price }
		end
	end
	return best or biggest
end

-- Rule problems (doctor and the checks): prices end in 9 from 19, packs cheaper per unit as
-- they grow, every item named.
function StoreMath.problems(): { string }
	local out = {}
	for _, item in StoreMath.items() do
		if type(item.price) ~= "number" or item.price < 19 and item.price ~= 9 or item.price % 10 ~= 9 then
			table.insert(out, `{item.key}: price {tostring(item.price)} must end in 9 (from R$ 19)`)
		end
		if type(item.name) ~= "string" or item.name == "" then
			table.insert(out, `{item.key}: no name`)
		end
	end
	local prev = nil
	for _, p in Store.packs do
		local per = p.price / p.amount
		if prev and per > prev + 1e-9 then
			table.insert(out, `{p.key}: dearer per unit than the smaller pack`)
		end
		prev = per
	end
	return out
end

return StoreMath
