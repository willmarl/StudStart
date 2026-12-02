--[[
	Rewards, the server half: grant a reward list to a player in ONE save update (nothing
	half-granted), log the currency it paid, and return the lines for the player.

	  Rewards.grant(player, list, source, opts?) -> (ok, lines)
	      list   { { kind = "currency", amount = 50 }, { kind = "boost", boost = "Coins", seconds = 600 } }
	      source the analytics sku ("Daily", "Quest", "Plate"...); opts = { toast = true, txType = "TimedReward" }
	  Rewards.register(kind, { apply, text })   prefer the manifest's `rewardKinds` (both sides)
	  Rewards.text(r), Rewards.lines(list)      previews (Shared/Core/RewardMath)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local Data = require(script.Parent.Data)
local Analytics = require(script.Parent.Analytics)
local Notify = require(script.Parent.Notify)

local Rewards = {}

Rewards.register = RewardMath.register
Rewards.text = RewardMath.text
Rewards.lines = RewardMath.lines

local rng = Random.new()

function Rewards.grant(player: Player, list: { any }, source: string, opts: any?): (boolean, { string })
	local o = opts or {}
	local res = Data.Update(player, function(d)
		local lines, gained = RewardMath.apply(d, list, {
			now = os.time(),
			player = player,
			rand = function()
				return rng:NextNumber()
			end,
		})
		return { lines = lines, gained = gained, balance = d[Game.currency.key] }
	end)
	if not res then
		return false, {}
	end
	if res.gained > 0 then
		Analytics.source(player, res.gained, res.balance, source, o.txType or "TimedReward")
	end
	if o.toast and #res.lines > 0 then
		Notify.toast(player, table.concat(res.lines, ", "), "success", o.icon or "gift")
	end
	return true, res.lines
end

return Rewards
