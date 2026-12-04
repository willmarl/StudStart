--[[
	The world leaderboards' server (ported from DigPower's GlobalBoardService + LeaderboardService
	via HarvestHex): the global top 50 of each board (shared/BoardConfig) from OrderedDataStores,
	published on the posts for every client to draw (client/BoardClient).

	Writes: each player's changed scores every Config.WriteEvery (120 s) and when they leave. The
	owner, Config/Game.admins and BoardConfig.Hidden are never written (their entries are removed
	on their next visit) and skipped on every read.
	Reads: the top 50 of each board every Config.ReadEvery (300 s), display names in one
	UserService call; then, for "Your rank" past the top 50, pages on to Config.RankDepth while the
	GetSortedAsync budget has room. Any failure backs off (doubling, up to MaxBackoff) and keeps
	the last good cache.
	Studio without API access: the calls fail, so the boards show this server's players (and say
	nothing else changes). A live server never drops to that for good: it retries.

	Publishing (every Config.Refresh s, from the cache: no DataStore calls): each post's "Board"
	part gets its rows as ONE attribute, BoardRows (BoardMath.encode: the whole top 50), set only
	when it changes; each player gets "BoardYou<id>" = their own footer line (BoardMath.youLine, in that
	player's language: a keyed sentence, shared/Text).

	Dev (Studio): boardsMock (value true / false: made-up Placeholder rows on every post, for
	previews and trailers), boardsRefresh (read now).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local UserService = game:GetService("UserService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BoardConfig = require(Shared.Features.leaderboards.BoardConfig)
local BoardMath = require(Shared.Features.leaderboards.BoardMath)
local Game = require(Shared.Config.Game)
local BoardPosts = require(script.Parent.BoardPosts)

local BoardService = {}

function BoardService.Start(ctx: any)
	local boards = BoardConfig.enabled()
	local stores: { [string]: OrderedDataStore } = {}
	local cache: { [string]: { any } } = {} -- board id -> the global top rows { Rank, UserId, Name, Value }
	local source = "none" -- "global" once a read worked, "server" without access
	local deep: { [string]: { values: { number }, mine: { [number]: number }, finished: boolean } } = {}
	local lastWritten: { [Player]: { [string]: number } } = {}
	local backoff = 0
	local mock = false
	local extra = table.clone(BoardConfig.Hidden)
	for _, id in Game.admins do
		extra[id] = true
	end

	local function off(userId: number): boolean
		return BoardMath.offBoards(userId, ctx.Owner.id(), extra)
	end

	local function score(player: Player, board: any): number?
		return BoardMath.scoreOf(board, ctx.Data.Get(player))
	end

	local function fail(err: any)
		backoff = math.clamp(if backoff == 0 then 15 else backoff * 2, 15, BoardConfig.MaxBackoff)
		if source ~= "global" and RunService:IsStudio() then
			source = "server"
		else
			warn(`[leaderboards] OrderedDataStore error ({err}); retrying in {backoff} s, keeping the last top 50`)
		end
	end

	-- One player's changed scores. False on a DataStore error.
	local function write(player: Player): boolean
		if source == "server" or not ctx.Data.Get(player) then
			return true
		end
		lastWritten[player] = lastWritten[player] or {}
		local isOff = off(player.UserId)
		local key = tostring(player.UserId)
		for _, board in boards do
			local store = stores[board.Id]
			if not store then
				continue
			end
			local value = if isOff then nil else score(player, board)
			if value == nil then
				if lastWritten[player][board.Id] ~= -1 then
					local ok, err = pcall(function()
						store:RemoveAsync(key)
					end)
					if not ok then
						fail(err)
						return false
					end
					lastWritten[player][board.Id] = -1
				end
			elseif value > 0 and lastWritten[player][board.Id] ~= value then
				local ok, err = pcall(function()
					store:SetAsync(key, value)
				end)
				if not ok then
					fail(err)
					return false
				end
				lastWritten[player][board.Id] = value
			end
		end
		return true
	end

	-- This server's players as rows (Studio without access, or before the first global read).
	local function serverRows(board: any): { any }
		local rows = {}
		for _, player in Players:GetPlayers() do
			if off(player.UserId) and not RunService:IsStudio() then
				continue
			end
			local value = score(player, board)
			if value and value > 0 then
				table.insert(rows, { UserId = player.UserId, Name = player.DisplayName, Value = value })
			end
		end
		table.sort(rows, function(a, b)
			return a.Value > b.Value
		end)
		for i, row in rows do
			row.Rank = i
		end
		return rows
	end

	-- Read every board's top 50 (and deeper for "Your rank"). True on success.
	local function read(): boolean
		if source == "server" then
			return true
		end
		local tops, ids, seen, pagers, reads = {}, {}, {}, {}, {}
		for _, board in boards do
			local store = stores[board.Id]
			if not store then
				return false
			end
			local ok, pages = pcall(function()
				return store:GetSortedAsync(false, BoardConfig.RankPage)
			end)
			if not ok then
				fail(pages)
				return false
			end
			local rows = {}
			local r = { values = {}, mine = {}, finished = pages.IsFinished }
			for _, entry in pages:GetCurrentPage() do
				local userId = tonumber(entry.key)
				if userId and not off(userId) then
					table.insert(r.values, entry.value)
					r.mine[userId] = entry.value
					if #rows < BoardConfig.Top then
						table.insert(rows, { Rank = #rows + 1, UserId = userId, Value = entry.value })
						if not seen[userId] then
							seen[userId] = true
							table.insert(ids, userId)
						end
					end
				end
			end
			tops[board.Id], pagers[board.Id], reads[board.Id] = rows, pages, r
		end
		local names = {}
		if #ids > 0 then
			local ok, infos = pcall(function()
				return UserService:GetUserInfosByUserIdsAsync(ids)
			end)
			if ok then
				for _, info in infos do
					names[info.Id] = info.DisplayName
				end
			end
		end
		for id, rows in tops do
			for _, row in rows do
				row.Name = names[row.UserId] or "Player"
			end
			cache[id] = rows
		end
		source = "global"
		backoff = 0
		-- deeper, for "Your rank" past the top 50, while the budget has room
		for _, board in boards do
			local pages, r = pagers[board.Id], reads[board.Id]
			while
				not r.finished
				and #r.values < BoardConfig.RankDepth
				and DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetSortedAsync) > #boards + 1
			do
				local ok = pcall(function()
					pages:AdvanceToNextPageAsync()
				end)
				if not ok then
					break
				end
				for _, entry in pages:GetCurrentPage() do
					local userId = tonumber(entry.key)
					if userId and not off(userId) then
						table.insert(r.values, entry.value)
						r.mine[userId] = entry.value
					end
				end
				r.finished = pages.IsFinished
			end
			deep[board.Id] = r
		end
		return true
	end

	-- The rows a post shows now: the mock's, the global top or this server's players.
	local function rowsOf(board: any): { any }
		if mock then
			return BoardMath.mockRows(BoardConfig.Top, #board.Id)
		elseif source == "global" and cache[board.Id] then
			return cache[board.Id]
		end
		return serverRows(board)
	end

	-- One player's footer for one board.
	local function youLine(player: Player, board: any, rows: { any }): string
		for i, row in rows do
			if i > BoardConfig.Top then
				break
			end
			if not row.Placeholder and row.UserId == player.UserId then
				return BoardMath.youLine({ rank = row.Rank or i, player = player })
			end
		end
		if off(player.UserId) and not RunService:IsStudio() then
			return BoardMath.youLine({})
		end
		local r = deep[board.Id]
		if source == "global" and r and not mock then
			local mine = r.mine[player.UserId] or score(player, board)
			if mine and mine > 0 then
				local rank, atLeast = BoardMath.rankIn(r.values, mine, r.finished)
				return BoardMath.youLine({ rank = math.max(rank, #rows + 1), atLeast = atLeast, player = player })
			end
		end
		return BoardMath.youLine({})
	end

	local faces: { [string]: BasePart } = {}

	local function publish()
		for _, board in boards do
			local rows = rowsOf(board)
			local list = {}
			for i, row in rows do
				if i > BoardConfig.Top then
					break
				end
				local userId = tonumber(row.UserId) or 0
				table.insert(list, {
					name = row.Name or "Player",
					value = BoardMath.valueText(row.Value or 0),
					userId = if row.Placeholder or userId <= 0 then 0 else userId,
				})
			end
			local face = faces[board.Id]
			local text = BoardMath.encode(list)
			if face and face:GetAttribute("BoardRows") ~= text then
				face:SetAttribute("BoardRows", text)
			end
			for _, player in Players:GetPlayers() do
				local ok, line = pcall(youLine, player, board, rows)
				if ok and player:GetAttribute("BoardYou" .. board.Id) ~= line then
					player:SetAttribute("BoardYou" .. board.Id, line)
				end
			end
		end
	end
	BoardService.publish = publish

	faces = BoardPosts.build(workspace)
	for _, board in boards do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(board.Store)
		end)
		if ok then
			stores[board.Id] = store
		else
			fail(store)
			break
		end
	end

	ctx.Dev.register("boardsMock", function(_player, value)
		mock = value ~= false
		publish()
		return { Ok = true, Mock = mock }
	end)
	ctx.Dev.register("boardsRefresh", function()
		local ok = read()
		publish()
		return { Ok = ok, Source = source }
	end)

	Players.PlayerRemoving:Connect(function(player)
		if ctx.Data.Get(player) then
			pcall(write, player)
		end
		lastWritten[player] = nil
	end)
	ctx.Data.OnLoaded(function()
		task.defer(publish)
	end)

	-- the posts: refilled from the cache
	task.spawn(function()
		while true do
			local ok, err = pcall(publish)
			if not ok then
				warn(`[leaderboards] {err}`)
			end
			task.wait(BoardConfig.Refresh)
		end
	end)
	-- the DataStore loop: the top 50 at once (a new server never starts on a local list), then
	-- writes every WriteEvery and reads every ReadEvery
	task.spawn(function()
		local lastRead = if read() then os.clock() else -math.huge
		task.wait(10) -- (the players' saves load first)
		while true do
			if backoff > 0 then
				task.wait(backoff)
			end
			for _, player in Players:GetPlayers() do
				if not write(player) then
					break
				end
				task.wait(0.5) -- (spread the writes)
			end
			if os.clock() - lastRead >= BoardConfig.ReadEvery or source == "none" then
				if read() then
					lastRead = os.clock()
				end
			end
			task.wait(BoardConfig.WriteEvery)
		end
	end)
end

return BoardService
