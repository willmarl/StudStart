--[[
	The ONE multiplier stack. Every source of "more" (a pass, a timed boost, pets, rebirths, a
	friend boost) registers here, and every payout asks `Boosts.multiplier(d, kind)`. So a new
	source never edits the payout code, and the HUD can show the total. PURE (runs in checks).

	kind = what is multiplied: the currency key ("Coins") or a feature's own ("Xp", "Luck").
	A source = fn(d, kind, now) -> multiplier (1 = no effect). Sources multiply together.

	Core sources:
	  pass:<key>   a game pass with `boost = { kind = "Coins", x = 2 }` in Config/Store
	  timed        d.Timed["<kind>x2"] = os.time() it ends: x2 until then (Rewards kind "boost")

	Web analogy: middleware that each wraps the price; the order doesn't matter (they multiply).
]]

local Store = require(script.Parent.Parent.Config.Store)

local Boosts = {}

local sources: { [string]: (any, string, number) -> number } = {}
local order: { string } = {}

-- Adds (or replaces) a named source. Features call this from their server AND client Start
-- (both sides compute the same number), or from a shared module listed in `multipliers`.
function Boosts.addSource(id: string, fn: (d: any, kind: string, now: number) -> number)
	if not sources[id] then
		table.insert(order, id)
	end
	sources[id] = fn
end

function Boosts.removeSource(id: string)
	sources[id] = nil
	local i = table.find(order, id)
	if i then
		table.remove(order, i)
	end
end

-- The timed boost key for a kind (d.Timed[key] = when it ends).
function Boosts.timedKey(kind: string): string
	return kind .. "x2"
end

-- Seconds left on a kind's timed x2 (0 = none).
function Boosts.timedLeft(d: any, kind: string, now: number): number
	local ends = d.Timed and d.Timed[Boosts.timedKey(kind)]
	return if type(ends) == "number" then math.max(0, ends - now) else 0
end

-- Each source's factor for this kind: { { id, x } } (x ~= 1 only), for a HUD breakdown.
function Boosts.breakdown(d: any, kind: string, now: number?): { { id: string, x: number } }
	local t = now or os.time()
	local out = {}
	-- passes
	for key, pass in Store.passes do
		local b = pass.boost
		if b and b.kind == kind and d.Passes and d.Passes[key] then
			table.insert(out, { id = "pass:" .. key, x = b.x })
		end
	end
	if Boosts.timedLeft(d, kind, t) > 0 then
		table.insert(out, { id = "timed", x = 2 })
	end
	for _, id in order do
		local ok, x = pcall(sources[id], d, kind, t)
		if ok and type(x) == "number" and x > 0 and x ~= 1 then
			table.insert(out, { id = id, x = x })
		end
	end
	return out
end

function Boosts.multiplier(d: any, kind: string, now: number?): number
	local m = 1
	for _, part in Boosts.breakdown(d, kind, now) do
		m *= part.x
	end
	return m
end

-- Adds `seconds` of x2 to a kind (extends a running one; never stacks past x2).
function Boosts.addTimed(d: any, kind: string, seconds: number, now: number)
	local key = Boosts.timedKey(kind)
	local ends = d.Timed[key]
	local from = if type(ends) == "number" and ends > now then ends else now
	d.Timed[key] = from + seconds
end

return Boosts
