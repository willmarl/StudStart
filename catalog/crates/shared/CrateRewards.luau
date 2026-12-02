--[[
	Crates' reward kind (manifest `rewardKinds`): a crate you're GIVEN (the daily calendar, the
	wheel, a quest) waits in d.Crates.Free until you open it at its station, free (the E tile
	says "Open Free"). It never rolls on the spot, so the player always sees the opening.
	  { kind = "crate", crate = "<tier id>", amount = n? }
]]

local CrateConfig = require(script.Parent.CrateConfig)
local CrateSave = require(script.Parent.CrateSave)

local function label(r: any): string
	local tier = CrateConfig.byId[r.crate or ""]
	local n = math.max(1, math.floor(tonumber(r.amount) or 1))
	local name = if tier then tier.name else "Crate"
	return if n == 1 then `+1 {name}` else `+{n} {name}s`
end

return {
	crate = {
		apply = function(d, r, _ctx)
			local tier = CrateConfig.byId[r.crate or ""]
			if not tier then
				return nil
			end
			local n = math.clamp(math.floor(tonumber(r.amount) or 1), 1, 100)
			local have = tonumber(d.Crates.Free[tier.id]) or 0
			d.Crates.Free[tier.id] = math.min(CrateSave.MAX_FREE, have + n)
			return label(r)
		end,
		text = label,
	},
}
