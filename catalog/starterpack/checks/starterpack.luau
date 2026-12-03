--!nocheck
-- The Starter Pack's checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local StoreMath = Loader.require(shared.Core.StoreMath)
	local M = Loader.require(shared.Features.starterpack.StarterMath)
	local StarterSave = Loader.require(shared.Features.starterpack.StarterSave)
	local C = M.Config
	local S = "starterpack: "

	-- the save
	local d = Save.template(Save.fragments(shared.Features))
	check(S .. "save field Starter in the template", type(d.Starter) == "table" and d.Starter.Bought == false and d.Starter.Shown == false)
	check(S .. "sanitize repairs junk", StarterSave.sanitize("x").Bought == false and StarterSave.sanitize({ Bought = "yes" }).Bought == false and StarterSave.sanitize({ Bought = true }).Bought == true)

	-- the product: the manifest's matches the config, its price ends in 9, sold in the Shop list
	local item = StoreMath.get(C.key)
	check(S .. "the product is in the store list", item ~= nil and item.kind == "product")
	check(S .. "the manifest price matches the config", item ~= nil and item.price == C.price)
	check(S .. "the price ends in 9", C.price % 10 == 9 and C.price >= 19)
	-- SOON / TEST come from StoreMath (an id AND the store on sale: Config/Store.onSale), never the id alone
	local win = ctx.fs.readFile(ctx.dir .. "/client/StarterWindow.luau")
	check(S .. "the window asks StoreMath.soon / .test", string.find(win, "StoreMath.soon(item, studio)", 1, true) ~= nil and string.find(win, "StoreMath.test(item, studio)", 1, true) ~= nil)

	-- the contents: fixed, known kinds, never random (no paid random items)
	RewardMath.load(shared.Features)
	local known = #C.contents > 0
	for _, r in C.contents do
		if not RewardMath.has(r.kind) then
			known = false
		end
	end
	check(S .. "every line is a registered reward kind", known)
	check(S .. "nothing random for Robux", not M.random())
	check(S .. "a random kind would be caught", M.random({ { kind = "egg", amount = 1 } }))

	-- buy rules and the pop-up
	check(S .. "buyable once", M.canBuy(M.empty()) == true)
	local no, why = M.canBuy({ Bought = true })
	check(S .. "a second purchase is refused", no == false and why == "Already yours")
	check(S .. "the pop-up waits for offerAfter", not M.due(M.empty(), C.offerAfter - 1) and M.due(M.empty(), C.offerAfter))
	check(S .. "the pop-up shows once", not M.due({ Bought = false, Shown = true }, 1e6))
	check(S .. "never after a purchase", not M.due({ Bought = true, Shown = false }, 1e6))

	-- worth: honest (currency lines at the best pack rate), applied grant
	local rate = M.bestRate()
	check(S .. "a best pack rate", rate ~= nil and rate > 0)
	check(S .. "worth = currency at the best rate", M.worth({ { kind = "currency", amount = 1000 } }) == math.floor(1000 * rate))
	check(S .. "a timed boost adds no invented worth", M.worth({ { kind = "boost", boost = "x", seconds = 60 } }) == 0)
	local lines = RewardMath.apply(d, C.contents, { now = 1000 })
	check(S .. "the contents grant", #lines == #C.contents)
end
