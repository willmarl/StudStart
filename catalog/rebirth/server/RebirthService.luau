--[[
	Rebirth's server (started by the core with ctx; docs/CONTRACT.md "Server Start"; DigPower's
	ShopService.Rebirth on the one currency):
	  Rebirth () -> { Ok, Reason?, Code? ("max" | "short"), Rebirths? }
	      the client can't ask for a skip: that's the SkipRebirth product (R$ 49), which rebirths
	      the same way without the cost (refused before the prompt at Max).
	Player attributes: Rebirths (the count), RebirthReady (true when you can afford the next one),
	RebirthProgress (RebirthMath.progress: 0..1, the nav button's "57%" / READY badge; nil at Max),
	CanRebirthMore (false at Max: the window hides Skip Rebirth).
	Dev: rebirthAfford (gives the next cost), rebirthNow (a free rebirth), rebirthReset (0).
	Analytics: Rebirth (value = the new count; "Skip - Yes|No"), the cost as a sink "Rebirth".
	-- TODO(agent): anything else a rebirth does in this game (send the player home, rebuild the
	-- world): add it after the save update below.
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local Format = require(Shared.UI.StudKit.Core.Format)
local Loc = require(Shared.Core.Loc)
local RebirthMath = require(Shared.Features.rebirth.RebirthMath)

local RebirthService = {}

function RebirthService.Start(ctx: any)
	local busy: { [Player]: boolean } = {}
	local key = Game.currency.key

	local function share(player: Player)
		local d = ctx.Data.Get(player)
		if not d then
			return
		end
		local r = d.Rebirth.Count
		player:SetAttribute("Rebirths", r)
		player:SetAttribute("RebirthReady", (RebirthMath.can(r, d[key] or 0, false)))
		player:SetAttribute("RebirthProgress", RebirthMath.progress(r, d[key] or 0))
		player:SetAttribute("CanRebirthMore", (RebirthMath.can(r, 0, true)))
	end

	ctx.Boosts.addSource("rebirth", function(d, kind)
		return RebirthMath.boost(d, kind)
	end)

	-- One rebirth (paid or skipped) and everything around it.
	local function rebirth(player: Player, skip: boolean): any
		local res = ctx.Data.Update(player, function(d)
			local ok, why, count, cost = RebirthMath.apply(d, skip)
			return { ok = ok, why = why, count = count, cost = cost, balance = d[key] }
		end)
		if not res then
			return { Ok = false, Reason = "Your save is loading" }
		end
		if not res.ok then
			return {
				Ok = false,
				Code = res.why,
				-- (the client shows the reason as is: in the player's language)
				Reason = if res.why == "max" then "Max rebirths reached!" else Loc.forPlayer(player, "rebirth.needs", { amount = Format.commas(res.cost), currency = Game.currency.name }),
			}
		end
		ctx.Analytics.custom(player, "Rebirth", res.count, { if skip then "Skip - Yes" else "Skip - No" })
		if res.cost > 0 then
			ctx.Analytics.sink(player, res.cost, res.balance, "Rebirth", "Gameplay")
		end
		share(player)
		return { Ok = true, Rebirths = res.count }
	end

	ctx.Remotes.Function("Rebirth").OnServerInvoke = function(player)
		if busy[player] then
			return { Ok = false, Reason = "One moment" }
		end
		busy[player] = true
		local ok, result = pcall(rebirth, player, false)
		busy[player] = nil
		return if ok then result else { Ok = false, Reason = "Try again" }
	end

	-- Skip Rebirth (Robux): refused at Max before the prompt; the grant runs inside the receipt's
	-- save update, so it rebirths there (no second update).
	ctx.Store.onCheck("SkipRebirth", function(_player, d)
		local ok = RebirthMath.can(d.Rebirth.Count, 0, true)
		return ok, if ok then nil else "Max rebirths reached!"
	end)
	ctx.Store.onGrant("SkipRebirth", function(player, d)
		local ok, _, count = RebirthMath.apply(d, true)
		task.defer(share, player)
		if ok then
			ctx.Analytics.custom(player, "SkipRebirth", count)
			return { Loc.forPlayer(player, "rebirth.done", { n = tostring(count), mult = tostring(RebirthMath.mult(count)), currency = Game.currency.name }) }
		end
		return { "Max rebirths reached" }
	end)

	ctx.Dev.register("rebirthAfford", function(player)
		ctx.Data.Update(player, function(d)
			d[key] = math.max(d[key], RebirthMath.cost(d.Rebirth.Count))
		end)
		share(player)
		return { Ok = true }
	end)
	ctx.Dev.register("rebirthNow", function(player)
		return rebirth(player, true)
	end)
	ctx.Dev.register("rebirthReset", function(player)
		ctx.Data.Update(player, function(d)
			d.Rebirth.Count = 0
		end)
		share(player)
		return { Ok = true }
	end)

	ctx.Data.OnLoaded(share)
	-- The badge follows the currency (it changes everywhere): a light poll, one attribute write
	-- only when the answer changes.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local d = ctx.Data.Get(player)
				if d then
					local ready = (RebirthMath.can(d.Rebirth.Count, d[key] or 0, false))
					if player:GetAttribute("RebirthReady") ~= ready then
						player:SetAttribute("RebirthReady", ready)
					end
					local progress = RebirthMath.progress(d.Rebirth.Count, d[key] or 0)
					if player:GetAttribute("RebirthProgress") ~= progress then
						player:SetAttribute("RebirthProgress", progress)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
end

return RebirthService
