--[[
	The game's own server code: the placeholder "Foo" loop. A small grass world, a spawn, and the
	Foo plate: step onto it, +1 currency (x the multiplier stack). It's deliberately tiny: it
	proves the core works (the save, Counters, Boosts, Analytics, the "+N" pop) and gives quests
	and boards something real to count.
	-- TODO(agent): replace the Foo plate with this game's core loop (keep the Counters calls:
	-- quests and leaderboards read them).

	Counters: PlateSteps (steps onto the plate), CurrencyEarned (currency from the plate).
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.Config.Game)
local FooConfig = require(Shared.Game.FooConfig)
local World = require(Shared.Core.World) -- (the generated layout: src/game/world.luau + features' footprints)
local WorldPad = require(Shared.UI.StudKit.Components.WorldPad)
local WorldText = require(Shared.UI.StudKit.Components.WorldText)

local GameServer = {}

local function buildWorld(): BasePart
	local folder = Instance.new("Folder")
	folder.Name = "World"
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = Vector3.new(World.bounds, 2, World.bounds)
	ground.CFrame = CFrame.new(0, -1, 0)
	ground.Color = Color3.fromHex("#5DBB4A")
	ground.Material = Enum.Material.Plastic
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.Parent = folder
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(World.placeOr("game", "spawn", 0, 20).center + Vector3.new(0, 0.5, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Parent = folder
	local plate = WorldPad.new({
		parent = folder,
		name = "FooPlate",
		cframe = CFrame.new(FooConfig.platePosition),
		size = FooConfig.plateSize,
		variant = "gold",
	})
	WorldText.new({
		parent = plate,
		offset = Vector3.new(0, 4, 0),
		size = "station",
		title = "FOO PLATE",
		style = "gold",
		sub = `Step on: +{FooConfig.reward} {Game.currency.name}`,
	})
	folder.Parent = workspace
	return plate
end

-- Is this character's root over the plate (top face, a little above)?
local function onPlate(plate: BasePart, root: BasePart): boolean
	local rel = plate.CFrame:PointToObjectSpace(root.Position)
	local half = plate.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y > 0 and rel.Y < 6
end

function GameServer.Start(ctx: any)
	local plate = buildWorld()
	local was: { [Player]: boolean } = {}
	local last: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(p)
		was[p], last[p] = nil, nil
	end)
	-- Poll (not Touched): "stepping ON" is an edge (off -> on), which Touched can't tell apart
	-- from walking around on the plate.
	task.spawn(function()
		while true do
			task.wait(FooConfig.pollSeconds)
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local now = if root then onPlate(plate, root) else false
				if now and not was[player] and os.clock() - (last[player] or 0) >= FooConfig.cooldown then
					last[player] = os.clock()
					local gained = ctx.Data.Update(player, function(d)
						local n = math.floor(FooConfig.reward * ctx.Boosts.multiplier(d, Game.currency.key))
						d[Game.currency.key] += n
						return n
					end)
					if gained then
						ctx.Counters.add(player, "PlateSteps", 1)
						ctx.Counters.add(player, "CurrencyEarned", gained)
						ctx.Notify.gain(player, gained)
						if ctx.Counters.get(player, "PlateSteps") == 1 then
							ctx.Analytics.funnel(player, 2, "First plate")
						end
					end
				end
				was[player] = now
			end
		end
	end)
end

return GameServer
