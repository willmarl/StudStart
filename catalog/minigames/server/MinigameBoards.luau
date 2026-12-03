--[[
	The Mini Games' global Top 10s (Config/Minigames.Board): one OrderedDataStore per game
	(its Store, "Mini_SpikeDash_v1"), keyed by UserId, the value = that player's best score.
	It follows GlobalBoardService's patterns and the vault's rules (Engineering/Leaderboards.md):

	  - scores must always get saved: a new best is queued (Submit) and written WriteDelay
	    seconds later, one write per player per game however many bests landed in between
	    (coalesced); a failed write stays queued and is retried after a backoff (15 s,
	    doubling, up to MaxBackoff); a player who leaves is written at once (Flush)
	  - keys are UserIds, so ties never overwrite each other
	  - the owner (ctx.Owner.id: the user, or the owning group's owner) and LiveOps.BoardHidden are never
	    written, their old entries are removed on their next visit (Visit), and every read
	    skips them (LiveMath.offBoards)
	  - reads: a new server reads every game's top at once, then every ReadEvery seconds
	    (ReadDepth entries, so Top remain after skipping hidden ones); names from one
	    UserService:GetUserInfosByUserIdsAsync call, cached across reads
	  - only Studio falls back to an in-memory board (this server's bests) when the store
	    can't be reached; on a live server an error is a hiccup: it backs off, retries,
	    keeps the last good top 10 and keeps every queued write

	No Roblox globals: MinigameService.Start passes the services in (deps), so the Lune
	checks (tools/lib/MinigameChecks) run it against a store that always fails.

	  MinigameBoards.new(deps) -> board
	    deps = { games = Config/Minigames.Games, cfg = Config/Minigames.Board,
	             open = (storeName) -> OrderedDataStore, studio = boolean,
	             offBoards = (userId) -> boolean, names = ({ userId }) -> { [userId] = name },
	             clock = () -> seconds, warn = (text) -> () }
	  board:Submit(userId, gameId, best, name?)   queue a new best
	  board:Visit(userId)                          an owner / hidden player joined: remove them
	  board:Flush(userId?)                         write the queue now (one player, or all due)
	  board:Refresh()                              read every game's top
	  board:Step()                                 the loop: due writes, then a read when due
	  board:Top(gameId) -> rows, source            { { Rank, UserId, Name, Score } },
	                                               "global" | "studio" | "none" (no read yet)
]]

local MinigameBoards = {}
MinigameBoards.__index = MinigameBoards

function MinigameBoards.new(deps: any)
	local self = setmetatable({}, MinigameBoards)
	self.deps = deps
	self.cfg = deps.cfg
	self.stores = {} -- [gameId] = OrderedDataStore
	self.mode = "unknown" -- "global" once a call worked, "studio" (memory) only in Studio
	self.pending = {} -- [userId] = { [gameId] = best }, plus due time in self.due[userId]
	self.due = {}
	self.written = {} -- [userId] = { [gameId] = value last written }
	self.memory = {} -- [gameId] = { [userId] = { Score, Name } } (Studio's fallback)
	self.names = {} -- [userId] = display name (cached)
	self.cache = {} -- [gameId] = rows (the last good read)
	self.read = false
	self.backoff = 0
	self.readAt = -math.huge -- (a failed read waits for its backoff; writes keep their own times)
	self.lastRead = -math.huge
	self.writes = 0 -- store writes tried (the checks count them)
	for _, g in deps.games do
		local ok, store = pcall(deps.open, g.Store)
		if ok and store then
			self.stores[g.Id] = store
		else
			self:fail(store)
		end
	end
	return self
end

-- A store error: the backoff doubles (15 s up to MaxBackoff); returns when to try again.
function MinigameBoards:fail(err: any): number
	self.backoff = math.clamp(if self.backoff == 0 then 15 else self.backoff * 2, 15, self.cfg.MaxBackoff)
	local retryAt = self.deps.clock() + self.backoff
	if self.mode == "unknown" and self.deps.studio then
		self.mode = "studio"
		self.deps.warn(`MinigameBoards: no OrderedDataStore access in Studio ({err}); using this server's bests`)
	else
		self.deps.warn(`MinigameBoards: OrderedDataStore error ({err}); retrying in {self.backoff} s, keeping the last top 10`)
	end
	return retryAt
end

-- A new best for `userId` in `gameId` (only ever higher: the save's best).
function MinigameBoards:Submit(userId: number, gameId: string, best: number, name: string?)
	if name then
		self.names[userId] = name
	end
	if self.deps.offBoards(userId) then
		if self.deps.studio then
			-- (Studio's memory board shows the owner, for testing)
			self.memory[gameId] = self.memory[gameId] or {}
			self.memory[gameId][userId] = { Score = best, Name = name or self.names[userId] or "You" }
		end
		return
	end
	self.memory[gameId] = self.memory[gameId] or {}
	self.memory[gameId][userId] = { Score = best, Name = name or self.names[userId] or "Player" }
	self.pending[userId] = self.pending[userId] or {}
	local queued = self.pending[userId][gameId]
	self.pending[userId][gameId] = math.max(queued or 0, best)
	if not self.due[userId] then
		self.due[userId] = self.deps.clock() + self.cfg.WriteDelay
	end
end

-- The owner / a hidden player: their old entries off every store (once per visit).
function MinigameBoards:Visit(userId: number)
	if not self.deps.offBoards(userId) or self.mode == "studio" then
		return
	end
	for gameId, store in self.stores do
		local ok, err = pcall(function()
			store:RemoveAsync(tostring(userId))
		end)
		if not ok then
			self:fail(err)
			return
		end
	end
end

-- Write one player's queued bests. Returns false on a store error (the rest stay queued).
function MinigameBoards:writeOne(userId: number): boolean
	local queue = self.pending[userId]
	if not queue then
		self.due[userId] = nil
		return true
	end
	if self.mode == "studio" then
		self.pending[userId], self.due[userId] = nil, nil
		return true
	end
	self.written[userId] = self.written[userId] or {}
	for gameId, value in queue do
		local store = self.stores[gameId]
		if self.written[userId][gameId] ~= value then
			self.writes += 1
			local ok, err = pcall(function()
				if not store then
					error("no store")
				end
				store:SetAsync(tostring(userId), value)
			end)
			if not ok then
				self.due[userId] = self:fail(err) -- (kept queued: tried again after the backoff)
				return false
			end
			self.mode = "global"
			self.written[userId][gameId] = value
		end
		queue[gameId] = nil
	end
	self.pending[userId], self.due[userId] = nil, nil
	return true
end

-- Write the queue now: one player (they're leaving), or every due one.
function MinigameBoards:Flush(userId: number?): boolean
	if userId then
		return self:writeOne(userId)
	end
	local now = self.deps.clock()
	for id, at in self.due do
		if at <= now and not self:writeOne(id) then
			return false
		end
	end
	return true
end

local function memoryRows(self, gameId: string): { any }
	local rows = {}
	for userId, entry in self.memory[gameId] or {} do
		table.insert(rows, { UserId = userId, Name = entry.Name, Score = entry.Score })
	end
	table.sort(rows, function(a, b)
		return a.Score > b.Score or (a.Score == b.Score and a.UserId < b.UserId)
	end)
	for i = #rows, self.cfg.Top + 1, -1 do
		rows[i] = nil
	end
	for i, row in rows do
		row.Rank = i
	end
	return rows
end

-- Read every game's top (the global stores; Studio without access: memory). Returns success.
function MinigameBoards:Refresh(): boolean
	if self.mode == "studio" then
		self.read = true
		self.lastRead = self.deps.clock()
		return true
	end
	local fresh, ids, seen = {}, {}, {}
	for _, g in self.deps.games do
		local store = self.stores[g.Id]
		local ok, pages = pcall(function()
			if not store then
				error("no store")
			end
			return store:GetSortedAsync(false, self.cfg.ReadDepth)
		end)
		if not ok then
			self.readAt = self:fail(pages)
			if self.mode == "studio" then
				return self:Refresh()
			end
			return false
		end
		self.mode = "global"
		local rows = {}
		for _, entry in pages:GetCurrentPage() do
			local userId = tonumber(entry.key)
			if userId and not self.deps.offBoards(userId) and #rows < self.cfg.Top then
				table.insert(rows, { Rank = #rows + 1, UserId = userId, Score = entry.value })
				if not seen[userId] and not self.names[userId] then
					seen[userId] = true
					table.insert(ids, userId)
				end
			end
		end
		fresh[g.Id] = rows
	end
	if #ids > 0 then
		local ok, got = pcall(self.deps.names, ids)
		if ok and type(got) == "table" then
			for id, name in got do
				self.names[id] = name
			end
		end
	end
	for gameId, rows in fresh do
		for _, row in rows do
			row.Name = self.names[row.UserId] or "Player"
		end
		self.cache[gameId] = rows
	end
	self.read = true
	self.backoff = 0
	self.lastRead = self.deps.clock()
	self.readAt = self.lastRead + self.cfg.ReadEvery
	return true
end

-- The loop's body (MinigameService runs it every second): due writes, then a read when due.
function MinigameBoards:Step()
	self:Flush()
	if self.deps.clock() >= self.readAt then
		self:Refresh()
	end
end

function MinigameBoards:Top(gameId: string): ({ any }, string)
	if self.mode == "studio" then
		return memoryRows(self, gameId), "studio"
	end
	if not self.read then
		return {}, "none"
	end
	return self.cache[gameId] or {}, "global"
end

return MinigameBoards
