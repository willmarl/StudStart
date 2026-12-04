--[[
	Crates' reward kind (manifest `rewardKinds`): a crate you're GIVEN (the daily calendar, the
	wheel, a quest) waits in d.Crates.Free until you open it at its station, free (the E tile
	says "Open Free"). It never rolls on the spot, so the player always sees the opening.
	  { kind = "crate", crate = "<tier id>", amount = n? }
	The line is keyed (shared/Text "crates.crateOne" / "crates.crateMany"): with a player (the
	server's grant, ctx.player) in that player's language, else the client's own; name(r) is the
	crate's bare name for small slots.
]]

local CrateConfig = require(script.Parent.CrateConfig)
local CrateSave = require(script.Parent.CrateSave)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local function name(r: any): string
	local tier = CrateConfig.byId[r.crate or ""]
	return if tier then tier.name else "Crate"
end

local function label(r: any, player: any?): string
	local n = math.max(1, math.floor(tonumber(r.amount) or 1))
	if n == 1 then
		local one = { crate = name(r) }
		return if player then Loc.forPlayer(player, "crates.crateOne", one) else Loc.t("crates.crateOne", one)
	end
	local many = { n = tostring(n), crate = name(r) }
	return if player then Loc.forPlayer(player, "crates.crateMany", many) else Loc.t("crates.crateMany", many)
end

return {
	crate = {
		apply = function(d, r, ctx)
			local tier = CrateConfig.byId[r.crate or ""]
			if not tier then
				return nil
			end
			local n = math.clamp(math.floor(tonumber(r.amount) or 1), 1, 100)
			local have = tonumber(d.Crates.Free[tier.id]) or 0
			d.Crates.Free[tier.id] = math.min(CrateSave.MAX_FREE, have + n)
			return label(r, ctx and ctx.player)
		end,
		text = label,
		name = name,
	},
}
