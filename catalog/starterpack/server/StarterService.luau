--[[
	The Starter Pack's server (ported from HarvestHex's StoreService starter parts): the one-time
	offer and the purchase. Rules in shared/StarterMath, contents in shared/StarterConfig.

	  The pop-up: Config.offerAfter seconds into a session, once ever (d.Starter.Shown), never after
	  the pack is bought: the server marks Shown and fires StarterOffer; the client opens the window.
	  The purchase: the core Store (product key Config.key, manifest `products`). Store.onCheck
	  refuses a second purchase BEFORE the prompt; Store.onGrant pays the fixed contents and marks
	  Bought inside the receipt's own save update (never paid twice, never lost).
	Analytics: StarterOffer (the pop-up shown); the purchase is the core's Purchase event.
	Dev: starterOffer (show the pop-up now), starterReset (not bought, not shown).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StarterMath = require(Shared.Features.starterpack.StarterMath)
local RewardMath = require(Shared.Core.RewardMath)

local StarterService = {}

local Config = StarterMath.Config

function StarterService.Start(ctx: any)
	local joined: { [Player]: number } = {}

	ctx.Store.onCheck(Config.key, function(_player, d)
		return StarterMath.canBuy(d.Starter)
	end)
	ctx.Store.onGrant(Config.key, function(player, d, _item, rctx)
		-- (a duplicate receipt is stopped by the core's PurchaseId check, a second purchase by
		-- onCheck; a receipt that still arrives for a bought pack pays: Roblox charged for it)
		d.Starter.Bought = true
		player:SetAttribute(StarterMath.HIDE_ATTR, true) -- (the Shop hides its card: manifest shopHideAttr)
		return RewardMath.apply(d, Config.contents, { now = rctx.now, player = player, rand = math.random })
	end)

	local function offer(player: Player)
		local shown = ctx.Data.Update(player, function(d)
			if d.Starter.Bought or d.Starter.Shown then
				return false
			end
			d.Starter.Shown = true
			return true
		end)
		if shown then
			ctx.Remotes.Event(StarterMath.EVENT):FireClient(player)
			ctx.Analytics.custom(player, "StarterOffer", 1)
		end
		return shown == true
	end

	ctx.Data.OnLoaded(function(player, d)
		joined[player] = os.clock()
		player:SetAttribute(StarterMath.HIDE_ATTR, d.Starter.Bought == true or nil)
	end)
	Players.PlayerRemoving:Connect(function(player)
		joined[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for player, at in joined do
				local d = ctx.Data.Get(player)
				if d and StarterMath.due(d.Starter, os.clock() - at) then
					pcall(offer, player)
				end
			end
		end
	end)

	ctx.Dev.register("starterOffer", function(player)
		ctx.Data.Update(player, function(d)
			d.Starter.Shown = false
		end)
		return { Ok = offer(player) }
	end)
	ctx.Dev.register("starterReset", function(player)
		ctx.Data.Update(player, function(d)
			d.Starter = StarterMath.empty()
		end)
		player:SetAttribute(StarterMath.HIDE_ATTR, nil)
		joined[player] = os.clock()
		return { Ok = true }
	end)
end

return StarterService
