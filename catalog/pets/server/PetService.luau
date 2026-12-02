--[[
	Pets' server (started by the core with ctx; docs/CONTRACT.md "Server Start").
	Remotes (public endpoints: every argument checked, one change per GAP per player):
	  EquipPet(id) -> { Ok, Reason? }          equip / unequip one pet (Shared PetMath.toggle)
	  EquipBestPets() -> { Ok }                the rarest pets in every slot
	  UnequipPets() -> { Ok }                  none out
	  DeletePets({ id, ... }) -> { Ok, Reason?, Count }
	The player attribute PetsOut ("foo_pup,bar_owl") lists the equipped kinds for every client's
	PetFollow; it's refreshed twice a second, so pets granted anywhere (crates, rewards) show up
	without each source having to tell this service.
	Boosts source "pets": the equipped pets' boosts on the currency (Shared PetMath.boost).
	Passes PetSlots (+2 out) and PetStorage (+50 kept): the core marks them owned; PetMath reads them.
	Dev: petsGive (value = n random pets), petsAll (one of each), petsClear.
]]

local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PetMath = require(Shared.Features.pets.PetMath)
local PetConfig = require(Shared.Features.pets.PetConfig)

local PetService = {}

local GAP = 0.08 -- seconds between two changes from one player (a click storm does nothing)

function PetService.Start(ctx: any)
	local last: { [Player]: number } = {}

	local function tooFast(player: Player): boolean
		local now = os.clock()
		if now - (last[player] or 0) < GAP then
			return true
		end
		last[player] = now
		return false
	end

	ctx.Boosts.addSource("pets", function(d, kind)
		return PetMath.boost(d, kind)
	end)

	-- one change: fn(d) -> (ok, why?, extra?) inside a save update
	local function change(player: Player, fn: (any) -> (boolean, string?, any?)): any
		if tooFast(player) then
			return { Ok = false, Reason = "Slow down" }
		end
		local res = ctx.Data.Update(player, function(d)
			local ok, why, extra = fn(d)
			return { ok = ok, why = why, extra = extra }
		end)
		if not res then
			return { Ok = false, Reason = "Your save is loading" }
		end
		if not res.ok then
			return { Ok = false, Reason = res.why or "Try again" }
		end
		return { Ok = true, Count = res.extra }
	end

	ctx.Remotes.Function("EquipPet").OnServerInvoke = function(player, id)
		return change(player, function(d)
			return PetMath.toggle(d, id)
		end)
	end
	ctx.Remotes.Function("EquipBestPets").OnServerInvoke = function(player)
		return change(player, function(d)
			PetMath.equipBest(d)
			return true
		end)
	end
	ctx.Remotes.Function("UnequipPets").OnServerInvoke = function(player)
		return change(player, function(d)
			PetMath.unequipAll(d)
			return true
		end)
	end
	ctx.Remotes.Function("DeletePets").OnServerInvoke = function(player, ids)
		local res = change(player, function(d)
			return PetMath.delete(d, ids)
		end)
		if res.Ok then
			ctx.Analytics.custom(player, "PetDelete", res.Count or 1)
		end
		return res
	end

	-- PetsOut for the followers (and a fresh save's: Data.OnLoaded)
	local function share(player: Player)
		local d = ctx.Data.Get(player)
		if d and type(d.Pets) == "table" then
			local s = table.concat(PetMath.outKinds(d), ",")
			if player:GetAttribute("PetsOut") ~= s then
				player:SetAttribute("PetsOut", s)
			end
		end
	end
	ctx.Data.OnLoaded(share)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				share(player)
			end
		end
	end)

	local rng = Random.new()
	ctx.Dev.register("petsGive", function(player, value)
		local n = math.clamp(math.floor(tonumber(value) or 3), 1, 50)
		ctx.Data.Update(player, function(d)
			for _ = 1, n do
				PetMath.add(d, PetConfig.pets[rng:NextInteger(1, #PetConfig.pets)].id)
			end
		end)
		share(player)
		return { Ok = true, Count = n }
	end)
	ctx.Dev.register("petsAll", function(player)
		ctx.Data.Update(player, function(d)
			for _, p in PetConfig.pets do
				PetMath.add(d, p.id)
			end
			PetMath.equipBest(d)
		end)
		share(player)
		return { Ok = true, Count = #PetConfig.pets }
	end)
	ctx.Dev.register("petsClear", function(player)
		ctx.Data.Update(player, function(d)
			d.Pets = { NextId = d.Pets.NextId, List = {}, Equipped = {} }
		end)
		share(player)
		return { Ok = true }
	end)

	Players.PlayerRemoving:Connect(function(p)
		last[p] = nil
	end)
end

return PetService
