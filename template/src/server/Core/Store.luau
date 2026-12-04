--[[
	Robux: prompts, ProcessReceipt, passes. Items come from Shared/Core/StoreMath (the core's
	passes and packs + every feature's products). A feature that sells something registers what a
	purchase GIVES:

	  Store.onGrant(key, fn(player, d, item, ctx) -> lines?)   runs INSIDE the save update that
	      records the receipt (so a grant and its receipt are saved together: never paid twice,
	      never lost). ctx = { purchaseId, studio, now }. Return lines for the purchase toast.
	  Store.onCheck(key, fn(player, d, item) -> (ok, reason?))  may refuse BEFORE the prompt
	      (e.g. "Claim today's reward first"); the server checks again on grant only via onGrant.

	Rules: an item a live server can't sell yet (id 0, or Config/Store `onSale` false: items are
	created off sale; StoreMath.live) is "SOON" on a live server and a FREE test purchase in Studio.
	ProcessReceipt is idempotent per PurchaseId (d.Purchases). Passes: owned = d.Passes[key],
	set on purchase and re-checked on join (UserOwnsGamePassAsync).
	Web analogy: ProcessReceipt is the payment provider's webhook; d.Purchases its idempotency keys.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StoreMath = require(Shared.Core.StoreMath)
local StoreConfig = require(Shared.Config.Store)
local Game = require(Shared.Config.Game)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local Format = require(Shared.UI.StudKit.Core.Format)
local Data = require(script.Parent.Data)
local Analytics = require(script.Parent.Analytics)
local Notify = require(script.Parent.Notify)

local Store = {}

local STUDIO = RunService:IsStudio()
local grants: { [string]: (Player, any, any, any) -> { string }? } = {}
local checks: { [string]: (Player, any, any) -> (boolean, string?) } = {}
local lastPrompt: { [Player]: number } = {}

function Store.onGrant(key: string, fn: (Player, any, any, any) -> { string }?)
	grants[key] = fn
end

function Store.onCheck(key: string, fn: (Player, any, any) -> (boolean, string?))
	checks[key] = fn
end

-- What an item gives, inside the save update. Returns the lines (or nil = nothing to grant).
local function give(player: Player, d: any, item: any, ctx: any): { string }?
	if item.kind == "pack" then
		local pack = nil
		for _, p in StoreConfig.packs do
			if p.key == item.key then
				pack = p
			end
		end
		local n = if pack then StoreConfig.packAmount(pack, d) else item.amount
		d[Game.currency.key] += n
		-- (a keyed sentence in the buyer's language: Config/Text, docs/localization.md)
		return { Loc.forPlayer(player, "core.currencyGain", { amount = Format.commas(n), currency = Game.currency.name }) }
	end
	if item.kind == "pass" then
		d.Passes[item.key] = true
	end
	local fn = grants[item.key]
	if fn then
		return fn(player, d, item, ctx) or {}
	end
	if item.kind == "pass" then
		return { item.name }
	end
	warn(`Store: no grant registered for {item.key} (Store.onGrant)`)
	return nil
end

-- Grants a purchase once per purchaseId. Returns true when it is granted (now or before).
function Store.grant(player: Player, item: any, purchaseId: string, price: number): boolean
	local res = Data.Update(player, function(d)
		if d.Purchases[purchaseId] then
			return { already = true }
		end
		local before = d[Game.currency.key]
		local lines = give(player, d, item, { purchaseId = purchaseId, studio = STUDIO, now = os.time() })
		if lines == nil then
			return nil
		end
		d.Purchases[purchaseId] = os.time()
		d.Robux += price
		return { lines = lines, gained = d[Game.currency.key] - before, balance = d[Game.currency.key] }
	end)
	if res == nil then
		return false
	end
	if not res.already then
		Analytics.custom(player, "Purchase", price, { `Item - {item.key}`, `Kind - {item.kind}` })
		if res.gained > 0 then
			Analytics.source(player, res.gained, res.balance, item.key, "IAP")
		end
		Remotes.Event("Purchased"):FireClient(player, item.key, item.name)
		Notify.toast(player, table.concat(res.lines, ", "), "success", item.icon)
	end
	return true
end

local function prompt(player: Player, key: unknown): any
	if type(key) ~= "string" then
		return { Ok = false, Reason = "Try again" }
	end
	local now = os.clock()
	if now - (lastPrompt[player] or 0) < 1 then
		return { Ok = false, Reason = "One moment" }
	end
	lastPrompt[player] = now
	local item = StoreMath.get(key)
	local d = Data.Get(player)
	if not item then
		return { Ok = false, Reason = "Not for sale" }
	elseif not d then
		return { Ok = false, Reason = "Your save is loading" }
	elseif item.kind == "pass" and d.Passes[item.key] then
		return { Ok = false, Reason = "You already own it" }
	end
	local check = checks[item.key]
	if check then
		local ok, reason = check(player, d, item)
		if not ok then
			return { Ok = false, Reason = reason or "Not right now" }
		end
	end
	if not StoreMath.live(item) then
		if not STUDIO then
			return { Ok = false, Reason = "Coming soon!" }
		end
		print(`[Store] Studio test purchase (free; id {item.id}, on sale {StoreMath.onSale()}): {item.key} for {player.Name}`)
		local ok = Store.grant(player, item, `studio-{player.UserId}-{os.clock()}`, 0)
		return { Ok = ok, Simulated = true }
	end
	if item.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, item.id)
	else
		MarketplaceService:PromptProductPurchase(player, item.id)
	end
	return { Ok = true }
end

local function processReceipt(info: any)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player or not Data.WaitFor(player, 10) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local item = StoreMath.byId("product", info.ProductId)
	if not item then
		warn(`Store: receipt for unknown product {info.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok = Store.grant(player, item, tostring(info.PurchaseId), info.CurrencySpent or item.price)
	return if ok then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

function Store.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	Remotes.Function("StorePrompt").OnServerInvoke = prompt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		local item = StoreMath.byId("pass", passId)
		if bought and item then
			Store.grant(player, item, `pass-{passId}`, item.price)
		end
	end)
	-- passes bought on the website (or before a data loss) are re-checked on every join
	Data.OnLoaded(function(player, d)
		for _, item in StoreMath.items() do
			if item.kind == "pass" and item.id ~= 0 and not d.Passes[item.key] then
				local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.id)
				if ok and owns then
					Store.grant(player, item, `pass-{item.id}`, 0)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastPrompt[player] = nil
	end)
end

return Store
