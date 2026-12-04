--[[
	Crates' server (started by the core with ctx; docs/CONTRACT.md "Server Start").
	Builds the world: workspace.Crates.Stations (one vehicle + crate per tier, Shared
	CrateStationBuilder) and workspace.Crates.Pads (a StudKit WorldPad per tier with the attribute
	CrateId and a floating title; standing on it opens that tier's window, client/CratesClient).

	Remote (a public endpoint: every argument checked, one open at a time per player, GAP apart):
	  OpenCrate(tierId, count, free?) -> { Ok, Reason?, List = { { Id, Kind, Pity } }, Best }
	    count = 1 or CrateConfig.many (10); ALL of them or none (Shared CrateMath.open: the
	    currency or the free crates and the pet room are checked first). Soft currency only.
	Counters CratesOpened; analytics: the currency sink "Crate", CrateOpen (Tier, Best rarity),
	CratePity when pity forced a pet. Dev: cratesPityNear, cratesFree (value = n of each tier).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local CrateConfig = require(Shared.Features.crates.CrateConfig)
local CrateMath = require(Shared.Features.crates.CrateMath)
local Builder = require(Shared.Features.crates.CrateStationBuilder)
local PetConfig = require(Shared.Features.pets.PetConfig)
local WorldPad = require(Shared.UI.StudKit.Components.WorldPad)
local WorldText = require(Shared.UI.StudKit.Components.WorldText)
local Format = require(Shared.UI.StudKit.Core.Format)

local CrateService = {}

local function buildWorld()
	local root = Instance.new("Folder")
	root.Name = "Crates"
	local stations = Instance.new("Folder")
	stations.Name = "Stations"
	stations.Parent = root
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = root
	for i, tier in CrateConfig.tiers do
		Builder.build(i).Parent = stations
		local pad = WorldPad.new({
			parent = pads,
			name = "CratePad_" .. tier.id,
			cframe = CFrame.new(tier.pad.x, CrateConfig.floorY + 0.2, tier.pad.z),
			size = Vector3.new(CrateConfig.pad, 0.4, CrateConfig.pad),
			variant = tier.hue,
		})
		pad:SetAttribute("CrateId", tier.id)
		-- the tier title over the pad's BACK edge, above head height (Studio, 2026-11-30: at 4 studs
		-- over the pad's centre it filled the screen behind your character and hid the station)
		WorldText.new({
			parent = pad,
			offset = Vector3.new(0, 8.5, -CrateConfig.pad / 2),
			size = 2.2,
			title = string.upper(tier.name),
			style = tier.style,
			sub = `{Format.commas(tier.cost)} {Game.currency.name}`,
			subStyle = "gold",
		})
	end
	root.Parent = workspace
end

function CrateService.Start(ctx: any)
	buildWorld()
	local busy: { [Player]: boolean } = {}
	local last: { [Player]: number } = {}
	local rng = Random.new()

	ctx.Remotes.Function("OpenCrate").OnServerInvoke = function(player, tierId, count, free)
		if type(tierId) ~= "string" or not CrateConfig.byId[tierId] then
			return { Ok = false, Reason = "No such crate" }
		end
		if count ~= 1 and count ~= CrateConfig.many then
			return { Ok = false, Reason = "Try again" }
		end
		if free ~= nil and type(free) ~= "boolean" then
			return { Ok = false, Reason = "Try again" }
		end
		if busy[player] or os.clock() - (last[player] or 0) < CrateConfig.gap then
			return { Ok = false, Reason = "Too fast" }
		end
		busy[player] = true
		last[player] = os.clock()
		local tier = CrateConfig.byId[tierId]
		local res = ctx.Data.Update(player, function(d)
			local list, why = CrateMath.open(d, tierId, count, function()
				return rng:NextNumber()
			end, free == true, player) -- (a refusal in the player's language: the client shows it as is)
			return { list = list, why = why, balance = d[Game.currency.key] }
		end)
		busy[player] = nil
		if not res then
			return { Ok = false, Reason = "Your save is loading" }
		elseif not res.list then
			return { Ok = false, Reason = res.why }
		end
		local list = res.list
		ctx.Counters.add(player, "CratesOpened", #list)
		ctx.Counters.add(player, "PetsGot", #list)
		if not free then
			ctx.Analytics.sink(player, tier.cost * #list, res.balance, "Crate")
		end
		local best = CrateMath.best(list)
		local bestDef = PetConfig.byId[best.Kind]
		ctx.Analytics.custom(player, "CrateOpen", #list, { `Tier - {tier.id}`, `Best - {bestDef.rarity}`, if free then "Free - Yes" else "Free - No" })
		for _, e in list do
			if e.Pity then
				ctx.Analytics.custom(player, "CratePity", 1, { `Tier - {tier.id}` })
			end
		end
		return { Ok = true, List = list, Best = best }
	end

	ctx.Dev.register("cratesPityNear", function(player)
		ctx.Data.Update(player, function(d)
			for _, t in CrateConfig.tiers do
				d.Crates.Pity[t.id] = t.pity - 1
			end
		end)
		return { Ok = true }
	end)
	ctx.Dev.register("cratesFree", function(player, value)
		local n = math.clamp(math.floor(tonumber(value) or 1), 1, 100)
		ctx.Rewards.grant(player, (function()
			local list = {}
			for _, t in CrateConfig.tiers do
				table.insert(list, { kind = "crate", crate = t.id, amount = n })
			end
			return list
		end)(), "Dev", { toast = true, icon = "chest" })
		return { Ok = true }
	end)

	Players.PlayerRemoving:Connect(function(p)
		busy[p], last[p] = nil, nil
	end)
end

return CrateService
