--[[
	Hello's rules, PURE (the server, the window and the checks share them).
	  HelloMath.day(now) -> the UTC day number
	  HelloMath.ready(h, now) -> true when today's paid wave is still open
	  HelloMath.wave(d, now) -> (paid: boolean, reward list) and marks the wave in the save
	  HelloMath.boost(d, kind) -> the multiplier source: +1% currency per wave, at most +10%
]]

local Game = require(script.Parent.Parent.Parent.Config.Game)

local HelloMath = {}

HelloMath.DAY = 86400
HelloMath.REWARD = tonumber("{{reward}}") or 25
HelloMath.MAX_BONUS = 0.10

function HelloMath.day(now: number): number
	return now // HelloMath.DAY
end

function HelloMath.ready(h: any, now: number): boolean
	return h.Day < HelloMath.day(now)
end

function HelloMath.wave(d: any, now: number): (boolean, { any })
	local paid = HelloMath.ready(d.Hello, now)
	d.Hello.Waves += 1
	if paid then
		d.Hello.Day = HelloMath.day(now)
		return true, { { kind = "currency", amount = HelloMath.REWARD } }
	end
	return false, {}
end

function HelloMath.boost(d: any, kind: string): number
	if kind ~= Game.currency.key or type(d.Hello) ~= "table" then
		return 1
	end
	return 1 + math.min(HelloMath.MAX_BONUS, d.Hello.Waves * 0.01)
end

return HelloMath
