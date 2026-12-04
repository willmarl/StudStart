--[[
	The world leaderboards' rules, PURE (ported from DigPower's LiveMath board parts + BoardPanel
	via HarvestHex's BoardMath): the score a save shows on a board, who stays off the boards, the
	rank past the top 50, the "Your rank" line, the rows as one attribute string, made-up rows
	for Studio previews. The server (server/BoardService) and the client (client/BoardClient)
	share them; checks/leaderboards runs them in Lune.

	  scoreOf(board, d) -> number?          the save's score on that board (nil = none)
	  offBoards(userId, ownerId, extra) -> bool
	  rankIn(values, mine, finished) -> (rank, atLeast)   values: the board's scores, highest first
	  youLine({ rank?, atLeast?, inList?, hidden?, player? }) -> "Your rank: #12" ... (a keyed
	                                        sentence, shared/Text; player: the server builds it in
	                                        that player's language)
	  valueText(n) -> "5.2M"
	  encode(list) / decode(text)           { { name, value, userId } } <-> one attribute string
	  mockRows(n, seed) -> rows             Placeholder rows (UserId <= 0, invented names)
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)
local Format = require(script.Parent.Parent.Parent.UI.StudKit.Core.Format)
local Loc = require(script.Parent.Parent.Parent.Core.Loc)

local BoardMath = {}

BoardMath.MAX = 2 ^ 53

-- The save's score on a board: a counter, the balance or Robux spent (whole, 0..2^53).
function BoardMath.scoreOf(board: any, d: any): number?
	if type(d) ~= "table" then
		return nil
	end
	local v
	if board.Stat == "@robux" then
		v = d.Robux
	elseif board.Stat == "@currency" then
		v = d[Game.currency.key]
	else
		v = type(d.Counters) == "table" and d.Counters[board.Stat] or 0
	end
	local n = tonumber(v)
	if n == nil or n ~= n then
		return 0
	end
	return math.clamp(math.floor(n), 0, BoardMath.MAX)
end

-- The owner, the admins and the Hidden list stay off the live boards.
function BoardMath.offBoards(userId: number, ownerId: number?, extra: { [any]: any }?): boolean
	if ownerId and ownerId > 0 and userId == ownerId then
		return true
	end
	local e = extra or {}
	return e[userId] == true or table.find(e, userId) ~= nil
end

--[[
	A score's rank among a board's values read so far (highest first): 1 + how many are higher.
	Below everything read while more is unread: (#values + 1, atLeast = true): "#1,001+".
]]
function BoardMath.rankIn(values: { number }, mine: number, finished: boolean): (number, boolean)
	local higher = 0
	for _, v in values do
		if v > mine then
			higher += 1
		else
			break
		end
	end
	if higher == #values and not finished then
		return #values + 1, true
	end
	return higher + 1, false
end

function BoardMath.valueText(n: number): string
	return Format.short(math.max(0, n or 0))
end

-- The "Your rank" line under a post (each player sees their own).
function BoardMath.youLine(o: any): string
	if o.hidden then
		return "Your rank: hidden"
	elseif o.rank then
		local rank = `{Format.commas(o.rank)}{if o.atLeast then "+" else ""}`
		if o.player then
			return Loc.forPlayer(o.player, "leaderboards.yourRank", { rank })
		end
		return Loc.t("leaderboards.yourRank", { rank })
	end
	return "Not ranked yet"
end

-- The rows as one attribute string: a line per row, fields name, value and userId split by a tab.
local function clean(s: any): string
	return (string.gsub(tostring(s or ""), "[\t\n\r]", " "))
end

function BoardMath.encode(list: { any }): string
	local lines = {}
	for i, entry in list do
		lines[i] = `{clean(entry.name)}\t{clean(entry.value)}\t{math.floor(tonumber(entry.userId) or 0)}`
	end
	return table.concat(lines, "\n")
end

function BoardMath.decode(text: any): { any }
	local list = {}
	if type(text) ~= "string" or text == "" then
		return list
	end
	for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
		local name, value, id = string.match(line, "^([^\t]*)\t([^\t]*)\t?(%-?%d*)$")
		if name then
			table.insert(list, { name = name, value = value, userId = tonumber(id) or 0 })
		end
	end
	return list
end

-- Made-up rows for Studio previews and trailers: Placeholder rows (UserId <= 0 never shows a
-- real face), invented names, falling values. Deterministic per seed.
local NAMES = { "StudStar", "BrickBoss", "PlateKing", "Zoomer", "LuckyLad", "NovaNinja", "Pixel", "TurboTess", "Blocky", "Sprout", "Comet", "Mango" }
function BoardMath.mockRows(n: number, seed: number?): { any }
	local rows = {}
	local value = 1e7 * (1 + ((seed or 1) % 7) / 10)
	for i = 1, n do
		value = math.floor(value * (0.72 + ((i * 37 + (seed or 1)) % 20) / 100))
		local name = NAMES[(i - 1) % #NAMES + 1] .. (if i > #NAMES then tostring(i) else "")
		table.insert(rows, { Rank = i, UserId = -i, Name = name, Value = value, Placeholder = true })
	end
	return rows
end

return BoardMath
