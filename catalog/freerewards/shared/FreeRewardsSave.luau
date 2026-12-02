--[[
	The free rewards chest's save fragment: d.FreeRewards = { Claimed } (once per account).
]]

local FreeRewardsSave = {}

FreeRewardsSave.field = "FreeRewards"
FreeRewardsSave.default = { Claimed = false }

function FreeRewardsSave.sanitize(v: any, _d: any): any
	return { Claimed = type(v) == "table" and v.Claimed == true }
end

return FreeRewardsSave
