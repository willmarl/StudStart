--[[
	GameOwner.id() -> the user id of the game's owner (0 when unknown), server only.

	A user-owned game: game.CreatorId. A GROUP-owned game: the group's owner, looked up once with
	GroupService:GetGroupInfoAsync (cached; a failed lookup retries at most every 60 s and answers
	0 meanwhile). Before 2026-12-01 the owner check read game.CreatorId only for user-owned
	games, so moving the game to a group put the owner back on the leaderboards.

	Features get it as ctx.Owner (docs/CONTRACT.md): the leaderboards and mini-game boards keep
	the owner off them with it.
]]

local GroupService = game:GetService("GroupService")

local GameOwner = {}

local RETRY = 60
local cached: number? = nil
local lastTry = -math.huge
local pending = false

function GameOwner.id(): number
	if cached then
		return cached
	end
	if game.CreatorType ~= Enum.CreatorType.Group then
		cached = if game.CreatorType == Enum.CreatorType.User then game.CreatorId else 0
		return cached :: number
	end
	if pending then -- (a lookup is running: wait for it rather than answer 0 meanwhile)
		repeat
			task.wait()
		until not pending
		return cached or 0
	end
	if game.CreatorId <= 0 or os.clock() - lastTry < RETRY then
		return 0
	end
	lastTry = os.clock()
	pending = true
	local ok, info = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	pending = false
	local owner = ok and type(info) == "table" and type(info.Owner) == "table" and tonumber(info.Owner.Id)
	if owner and owner > 0 then
		cached = owner
		return owner
	end
	warn(`GameOwner: no owner for group {game.CreatorId} ({if ok then "no Owner field" else tostring(info)})`)
	return 0
end

-- Look it up as the server starts, so the first board pass doesn't yield on it (and a call
-- from a context that can't yield finds it cached).
task.spawn(GameOwner.id)

return GameOwner
