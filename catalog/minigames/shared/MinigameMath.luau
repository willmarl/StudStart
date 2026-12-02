--[[
	The Mini Games' rules (shared/MinigameConfig; ported from DigPower's Shared/MinigameMath), pure
	so the server, the client and the Lune checks (checks/minigames) run the same code.

	  game(id)                       a game's config, or nil (the remotes' id check)
	  atPit(pos, margin?)            true when a world point stands in the AFK Pit (the afkpit
	                                 feature's floor, AfkPitMath.inZone), else nil: the arcade
	                                 and the window work there, the server starts a run only
	                                 there (with Server.PitMargin)
	  speedAt(curve, t) / distance(curve, t)   a Start + Accel x t (to Max) curve and its integral
	  gapAt(game, t), spawnEvery(game, t), bombShare(game, t)   the harder-over-time numbers
	  maxScore(id, seconds)          the most a run can score in `seconds` of play (the clamp)
	  bestScore(id, seconds)         the most a perfect player reaches (Gem Catch: every gem
	                                 caught at the average value; the others = maxScore)
	  fastest(id, score)             seconds of play the best player needs for `score`
	  finish(run, now, score, cfg?)  validates a FinishMinigame call:
	                                 -> true, score (clamped), clamped? | false, reason
	  tier(id, score) / reward(id, score)   the reward tier and its reward list (the currency)
	  rewardPerMinute(id)            the most the best tier pays a minute of play (+ Overhead)
	  sanitize(v)                    the save field Minigames = { Best, Runs, Day, DayRuns }
	  left(m, now) / countRun(m, now, rewarded)   the daily cap of rewarded runs (UTC days)
	  bucket(score)                  the analytics score bucket ("0", "1-9", ...)
	  Attribute(id)                  the Player attribute with your best ("MinigameBestSpikeDash")
]]

local Minigames = require(script.Parent.MinigameConfig)
-- (Shared.Features.afkpit: the manifest's `needs`, installed first)
local AfkPitMath = require(script.Parent.Parent.afkpit.AfkPitMath)

local MinigameMath = {}

MinigameMath.Config = Minigames
MinigameMath.LeftAttribute = "MinigameLeft" -- rewarded runs left today
MinigameMath.CapAttribute = "MinigameCap"
MinigameMath.ResetAttribute = "MinigameResetAt" -- the next UTC midnight (server time)

local DAY = 86400

local byId = {}
for i, g in Minigames.Games do
	byId[g.Id] = g
	g.Index = i
end

function MinigameMath.game(id: any): any
	return if type(id) == "string" then byId[id] else nil
end

function MinigameMath.Attribute(id: string): string
	return "MinigameBest" .. id
end

--[[ The AFK Pit's area ]]

-- true when `pos` stands in the AFK Pit (its floor, near the ground), else nil. `margin`
-- widens the floor by that many studs each way (the server's).
function MinigameMath.atPit(pos: Vector3, margin: number?): boolean?
	return if AfkPitMath.inZone(pos, margin) then true else nil
end

--[[ The curves ]]

-- A speed curve: Start + Accel x t up to Max, then (with c.Late) on at Late.Accel up to
-- Late.Max: the early ramp teaches the game, the late one keeps a long run getting harder.
function MinigameMath.speedAt(c: any, t: number): number
	t = math.max(0, t)
	local v = math.min(c.Start + c.Accel * t, c.Max)
	if c.Late and c.Accel > 0 then
		local tMax = (c.Max - c.Start) / c.Accel
		if t > tMax then
			v = math.min(c.Max + c.Late.Accel * (t - tMax), c.Late.Max)
		end
	end
	return v
end

-- A linear ramp from `from` by `per` a second, stopping at `to` (either direction).
local function ramp(from: number, per: number, to: number, t: number): number
	local v = from + per * math.max(0, t)
	return if per >= 0 then math.min(v, to) else math.max(v, to)
end

-- Units covered in t seconds on curve c (the integral of speedAt).
function MinigameMath.distance(c: any, t: number): number
	t = math.max(0, t)
	if c.Accel <= 0 then
		return c.Start * t
	end
	local tMax = (c.Max - c.Start) / c.Accel
	if t <= tMax then
		return c.Start * t + 0.5 * c.Accel * t * t
	end
	local d = c.Start * tMax + 0.5 * c.Accel * tMax * tMax
	local rest = t - tMax
	if c.Late and c.Late.Accel > 0 then
		local tLate = (c.Late.Max - c.Max) / c.Late.Accel
		if rest <= tLate then
			return d + c.Max * rest + 0.5 * c.Late.Accel * rest * rest
		end
		return d + c.Max * tLate + 0.5 * c.Late.Accel * tLate * tLate + c.Late.Max * (rest - tLate)
	end
	return d + c.Max * rest
end

-- Spike Dash's mix at run time t: the random extra spacing (shrinking), the bomb and the
-- flying drill's shares (growing). Spacing never drops below the jump / roll + Reaction.
function MinigameMath.spikeMix(g: any, t: number): (number, number, number)
	local spread = ramp(g.Spread, -(g.SpreadShrink or 0), g.SpreadMin or g.Spread, t)
	local bomb = ramp(g.BombShare, g.BombGrow or 0, g.BombMax or g.BombShare, t)
	local flyer = if t < g.FlyerFrom then 0 else ramp(g.FlyerShare, g.FlyerGrow or 0, g.FlyerMax or g.FlyerShare, t - g.FlyerFrom)
	return spread, bomb, flyer
end

-- Drone Flight: how far a gap's middle may move from the last one (growing).
function MinigameMath.gapStepAt(g: any, t: number): number
	return ramp(g.GapStep, g.GapStepGrow or 0, g.GapStepMax or g.GapStep, t)
end

-- A two-part ramp: from `from` by `per` a second to `to` (the first minute's curve), then
-- with late = { Per, To } on by late.Per a second to late.To (the long run's).
local function ramp2(from: number, per: number, to: number, late: any?, t: number): number
	t = math.max(0, t)
	local v = ramp(from, per, to, t)
	if late and per ~= 0 then
		local tEnd = (to - from) / per
		if t > tEnd then
			v = ramp(to, late.Per, late.To, t - tEnd)
		end
	end
	return v
end

function MinigameMath.gapAt(g: any, t: number): number
	return ramp2(g.Gap.Start, -g.Gap.Shrink, g.Gap.Min, g.Gap.Late, t)
end

function MinigameMath.spawnEvery(g: any, t: number): number
	return ramp2(g.Spawn.Start, -g.Spawn.Faster, g.Spawn.Min, g.Spawn.Late, t)
end

function MinigameMath.bombShare(g: any, t: number): number
	return ramp2(g.BombShare.Start, g.BombShare.Grow, g.BombShare.Max, g.BombShare.Late, t)
end

-- Gem Catch: the drops by time t (drop k at s_k, s_1 = FirstAt, s_k+1 = s_k + spawnEvery(s_k)).
-- -> drops, gems expected (drops x (1 - bomb share at each))
local function drops(g: any, t: number): (number, number)
	local n, gems, s = 0, 0, g.FirstAt
	while s <= t and n < 100000 do
		n += 1
		gems += 1 - MinigameMath.bombShare(g, s)
		s += MinigameMath.spawnEvery(g, s)
	end
	return n, gems
end

local function gemValues(g: any): (number, number)
	local max, sum, weight = 0, 0, 0
	for _, gem in g.Gems do
		max = math.max(max, gem.Value)
		sum += gem.Value * gem.Weight
		weight += gem.Weight
	end
	return max, if weight > 0 then sum / weight else 0
end

-- The most a run of game `id` can score in `seconds` of play: what the client's game can
-- physically reach (every point it hands out is on these curves).
function MinigameMath.maxScore(id: string, seconds: number): number
	local g = byId[id]
	if not g or seconds ~= seconds then
		return 0
	end
	seconds = math.max(0, seconds)
	if id == "SpikeDash" then
		return MinigameMath.distance(g.Speed, seconds) * g.Points
	elseif id == "DroneFlight" then
		local d = MinigameMath.distance(g.Speed, seconds)
		return if d < g.FirstAt then 0 else math.floor((d - g.FirstAt) / g.Spacing) + 1
	elseif id == "GemCatch" then
		local n = drops(g, seconds)
		return n * (gemValues(g))
	end
	return 0
end

-- The best a perfect player reaches (the reward rate's measure): Gem Catch catches every gem
-- at the average value (the clamp allows the luckiest drops: all Prism); the others = maxScore.
function MinigameMath.bestScore(id: string, seconds: number): number
	local g = byId[id]
	if id == "GemCatch" and g then
		local _, gems = drops(g, math.max(0, seconds))
		local _, avg = gemValues(g)
		return gems * avg
	end
	return MinigameMath.maxScore(id, seconds)
end

-- Seconds of play the best player needs to score `score` (bisection on bestScore).
function MinigameMath.fastest(id: string, score: number): number
	if score <= 0 then
		return 0
	end
	local lo, hi = 0, 1
	while MinigameMath.bestScore(id, hi) < score and hi < 1e5 do
		hi *= 2
	end
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if MinigameMath.bestScore(id, mid) >= score then
			hi = mid
		else
			lo = mid
		end
	end
	return hi
end

--[[
	A FinishMinigame call. `run` = { Game, StartedAt } (the server's clock at Start), `now` the
	server's clock now, `score` the client's number. The run starts on the player's first
	input, which is also when the client calls Start ("Tap to start!", no countdown), so the
	play time is the real time since Start plus Grace (the two calls' trips, the client's
	frames); the score is clamped to maxScore of it (x Slack), and one far past it
	(AbsurdFactor / AbsurdPlus) is rejected.
	-> true, score, clamped | false, reason ("bad" | "early" | "expired" | "impossible")
]]
function MinigameMath.finish(run: any, now: number, score: any, cfg: any?): (boolean, any, boolean?)
	local s = cfg or Minigames.Server
	local g = run and byId[run.Game]
	if not g or type(run.StartedAt) ~= "number" or type(now) ~= "number" then
		return false, "bad"
	end
	if type(score) ~= "number" or score ~= score or score < 0 or score == math.huge then
		return false, "bad"
	end
	local elapsed = now - run.StartedAt
	if elapsed < 0 then
		return false, "early" -- (a clock that ran backwards)
	end
	if elapsed > s.MaxRunSeconds then
		return false, "expired"
	end
	local play = elapsed + s.Grace
	local max = math.floor(MinigameMath.maxScore(g.Id, play) * s.Slack)
	score = math.floor(score)
	if score > max * s.AbsurdFactor + s.AbsurdPlus then
		return false, "impossible"
	end
	if score > max then
		return true, max, true
	end
	return true, score, false
end

--[[ Rewards ]]

-- The highest tier `score` reaches (its index and the tier), or nil.
function MinigameMath.tier(id: string, score: number): (number?, any)
	local g = byId[id]
	local best, at = nil, nil
	for i, tier in (g and g.Tiers) or {} do
		if score >= tier.Score then
			best, at = i, tier
		end
	end
	return best, at
end

-- The reward a run pays (a Core/Rewards list): its tier's Amount of the currency. {} below the
-- first tier. (DigPower paid wins scaled by the deepest zone; a game that grows should scale
-- Amount the same way: Config's TODO.)
function MinigameMath.reward(id: string, score: number): { any }
	local _, tier = MinigameMath.tier(id, score)
	if not tier or (tier.Amount or 0) <= 0 then
		return {}
	end
	return { { kind = "currency", amount = tier.Amount } }
end

-- The most any of a game's tiers pays a minute of play + Overhead (the fastest a perfect player
-- gets there). The checks keep every game under Config.RewardPerMinuteMax.
function MinigameMath.rewardPerMinute(id: string): number
	local g = byId[id]
	local best = 0
	for _, tier in (g and g.Tiers) or {} do
		local minutes = (MinigameMath.fastest(id, tier.Score) + Minigames.Overhead) / 60
		best = math.max(best, (tier.Amount or 0) / minutes)
	end
	return best
end

--[[ The save ]]

local function whole(v: any, max: number?): number
	local n = tonumber(v)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return math.clamp(math.floor(n), 0, max or 1e12)
end

-- Minigames = { Best = { [gameId] = score }, Runs = finished runs, Day = UTC day, DayRuns =
-- rewarded runs that day } (the save fragment, shared/MinigameSave). Additive: an old save gets
-- the defaults; unknown games and junk are dropped. Returns the repaired table.
function MinigameMath.sanitize(v: any): any
	local old = if type(v) == "table" then v else {}
	local best = {}
	local oldBest = if type(old.Best) == "table" then old.Best else {}
	for _, g in Minigames.Games do
		local n = whole(oldBest[g.Id], Minigames.Server.MaxScore)
		if n > 0 then
			best[g.Id] = n
		end
	end
	return { Best = best, Runs = whole(old.Runs), Day = whole(old.Day), DayRuns = whole(old.DayRuns) }
end

local function today(now: number): number
	return math.floor(now / DAY)
end

-- Rewarded runs left today (the daily cap, by UTC day).
function MinigameMath.left(m: any, now: number): number
	local used = if m.Day == today(now) then m.DayRuns or 0 else 0
	return math.max(0, Minigames.DailyRewards - used)
end

-- The next UTC midnight (when the cap resets).
function MinigameMath.resetAt(now: number): number
	return (today(now) + 1) * DAY
end

-- A finished run: Runs + 1; a rewarded one also uses one of today's.
function MinigameMath.countRun(m: any, now: number, rewarded: boolean)
	local d = today(now)
	if m.Day ~= d then
		m.Day, m.DayRuns = d, 0
	end
	m.Runs = (m.Runs or 0) + 1
	if rewarded then
		m.DayRuns += 1
	end
end

-- The score bucket for analytics (low cardinality).
function MinigameMath.bucket(score: number): string
	if score <= 0 then
		return "0"
	elseif score < 10 then
		return "1-9"
	elseif score < 50 then
		return "10-49"
	elseif score < 200 then
		return "50-199"
	elseif score < 1000 then
		return "200-999"
	end
	return "1000+"
end

return MinigameMath
