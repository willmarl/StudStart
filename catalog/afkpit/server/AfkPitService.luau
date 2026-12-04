--[[
	The AFK Pit's server (started by the core with ctx; DigPower's Practice Pit, without the
	excavator). It builds the pit (Shared AfkPitMath.layout: a sand floor, six spot pads with their
	labels, the sign) under workspace.AfkPit, and pays every Tick:

	  a player standing on an unlocked spot gets rate x the spot's Mult x the multiplier stack
	  (whole units; the fraction carries), the "+N" by the counter (Notify.gain) and over their
	  head (the AfkPitGain event: client AfkPitClient), d.AfkPit.Seconds / Earned and the counters
	  AfkSeconds / CurrencyEarned, in ONE save update a tick.
	  On a locked spot: one toast per visit ("Needs 3 Rebirths" / "Unlock it in the Shop"); a Robux
	  spot's pad has a ProximityPrompt "Unlock" (the client prompts the pass, AfkPitClient).

	Player attribute AfkSpot = the spot paying you now (0 = none). The pay is logged as one economy
	source "AfkPit" per AnalyticsEvery seconds (and when you leave), not per tick.
	Dev: afkpitGo (value = spot 1-6: puts you on it), afkpitPasses (own the pit's passes).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local StoreMath = require(Shared.Core.StoreMath)
local WorldPad = require(Shared.UI.StudKit.Components.WorldPad)
local WorldText = require(Shared.UI.StudKit.Components.WorldText)
local WorldSign = require(Shared.UI.StudKit.Components.WorldSign)
local Loc = require(Shared.Core.Loc)
local AfkPitMath = require(Shared.Features.afkpit.AfkPitMath)

local Config = AfkPitMath.Config

local AfkPitService = {}

local function build(): Folder
	local layout = AfkPitMath.layout()
	local folder = Instance.new("Folder")
	folder.Name = "AfkPit"
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = layout.floor.size
	floor.CFrame = CFrame.new(layout.floor.center)
	floor.Color = Color3.fromHex("#E8C987") -- (sand, like the Practice Pit's)
	floor.Material = Enum.Material.Plastic
	floor.TopSurface = Enum.SurfaceType.Smooth
	floor.Parent = folder
	for _, spot in layout.spots do
		local tier = Config.Tiers[spot.tier]
		local pad = WorldPad.new({
			parent = folder,
			name = `Spot{spot.tier}`,
			cframe = CFrame.new(spot.center),
			size = spot.size,
			variant = tier.Color,
		})
		pad:SetAttribute("AfkTier", spot.tier)
		local price = if tier.Pass then (StoreMath.get(tier.Pass) or {}).price else nil
		WorldText.new({
			parent = pad,
			offset = Vector3.new(0, 5, 0),
			size = "station",
			title = tier.Name,
			style = tier.Color,
			sub = `x{tier.Mult}  {AfkPitMath.requirement(spot.tier, price)}`,
		})
		if tier.Pass then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Unlock"
			prompt.ActionText = "Unlock"
			prompt.ObjectText = `{tier.Name}: R$ {price or "?"}`
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("Pass", tier.Pass)
			prompt.Parent = pad
		end
	end
	WorldSign.new({
		parent = folder,
		name = "Sign",
		cframe = layout.sign,
		size = Vector2.new(26, 7),
		title = "AFK PIT",
		sub = `Stand on a spot: {Game.currency.name} every second`,
		icon = "timer",
		variant = "gold",
	})
	folder.Parent = workspace
	return folder
end

function AfkPitService.Start(ctx: any)
	build()
	local key = Game.currency.key
	local carry: { [Player]: number } = {}
	local warned: { [Player]: number } = {} -- the locked spot last toasted (one toast a visit)
	local pending: { [Player]: number } = {} -- pay not yet logged to analytics
	local loggedAt: { [Player]: number } = {}

	local function flush(player: Player)
		local n = pending[player]
		if n and n > 0 then
			local d = ctx.Data.Get(player)
			ctx.Analytics.source(player, n, if d then d[key] else 0, "AfkPit", "Gameplay")
		end
		pending[player] = 0
		loggedAt[player] = os.clock()
	end

	local function tick(player: Player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tier = if root and humanoid and humanoid.Health > 0 then AfkPitMath.spotAt(root.Position) else nil
		local d = ctx.Data.Get(player)
		if not tier or not d then
			warned[player] = nil
			if player:GetAttribute("AfkSpot") ~= 0 then
				player:SetAttribute("AfkSpot", 0)
			end
			return
		end
		local ok, why = AfkPitMath.unlocked(d, tier)
		if not ok then
			if warned[player] ~= tier then
				warned[player] = tier
				local t = Config.Tiers[tier]
				-- (keyed, in the player's language: the toast shows as is)
				local text = if why == "pass"
					then Loc.forPlayer(player, "afkpit.unlockInShop", { spot = t.Name })
					elseif (t.Rebirths or 0) == 1 then "Needs 1 Rebirth"
					else Loc.forPlayer(player, "afkpit.needsRebirths", { n = tostring(t.Rebirths or 0) })
				ctx.Notify.toast(player, text, "info", "lock")
			end
			player:SetAttribute("AfkSpot", 0)
			return
		end
		warned[player] = nil
		player:SetAttribute("AfkSpot", tier)
		local paid = ctx.Data.Update(player, function(save)
			local whole, rest = AfkPitMath.earn(carry[player] or 0, tier, ctx.Boosts.multiplier(save, key), Config.Tick)
			carry[player] = rest
			save.AfkPit.Seconds += Config.Tick
			save.Counters.AfkSeconds = (save.Counters.AfkSeconds or 0) + Config.Tick
			if whole > 0 then
				save[key] += whole
				save.AfkPit.Earned += whole
				save.Counters.CurrencyEarned = (save.Counters.CurrencyEarned or 0) + whole
			end
			return whole
		end)
		if paid and paid > 0 then
			ctx.Notify.gain(player, paid)
			ctx.Remotes.Event("AfkPitGain"):FireClient(player, paid)
			pending[player] = (pending[player] or 0) + paid
			if os.clock() - (loggedAt[player] or 0) >= Config.AnalyticsEvery then
				flush(player)
			end
		end
	end

	task.spawn(function()
		while true do
			task.wait(Config.Tick)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(tick, player)
				if not ok then
					warn(`[afkpit] tick failed for {player.Name}: {err}`)
				end
			end
		end
	end)

	ctx.Dev.register("afkpitGo", function(player, value)
		local tier = math.clamp(math.floor(tonumber(value) or 1), 1, #Config.Tiers)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return { Ok = false, Reason = "No character" }
		end
		local spot = AfkPitMath.layout().spots[tier]
		player.Character:PivotTo(CFrame.new(spot.center + Vector3.new(0, 3.5, 0)))
		return { Ok = true, Tier = tier }
	end)
	ctx.Dev.register("afkpitPasses", function(player)
		ctx.Data.Update(player, function(d)
			for _, t in Config.Tiers do
				if t.Pass then
					d.Passes[t.Pass] = true
				end
			end
		end)
		return { Ok = true }
	end)

	ctx.Data.OnLoaded(function(player)
		player:SetAttribute("AfkSpot", 0)
		loggedAt[player] = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(p)
		pcall(flush, p)
		carry[p], warned[p], pending[p], loggedAt[p] = nil, nil, nil, nil
	end)
end

return AfkPitService
