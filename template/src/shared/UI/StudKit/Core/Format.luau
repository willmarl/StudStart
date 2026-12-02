--!strict
-- StudKit/Core/Format
-- Pure number formatting for counters, prices and progress labels.

local Format = {}

local SUFFIXES = { "", "k", "m", "b", "t", "qd", "qn" }

-- 1234 -> "1.23k", 7420000 -> "7.42m", 999 -> "999". Two decimals, trailing zeros trimmed.
function Format.short(n: number, decimals: number?): string
	local d = decimals or 2
	local sign = if n < 0 then "-" else ""
	n = math.abs(n)
	if n < 1000 then
		if n == math.floor(n) then
			return sign .. tostring(math.floor(n))
		end
		return sign .. Format.trim(string.format("%." .. d .. "f", n))
	end
	local i = 1
	while n >= 1000 and i < #SUFFIXES do
		n /= 1000
		i += 1
	end
	-- floor (not round) so 999.999k never shows as "1000k"
	local p = 10 ^ d
	n = math.floor(n * p) / p
	return sign .. Format.trim(string.format("%." .. d .. "f", n)) .. SUFFIXES[i]
end

function Format.trim(s: string): string
	if string.find(s, "%.") then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s
end

-- 1591 -> "1,591"
function Format.commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	out = string.gsub(out, "^,", "")
	return (if n < 0 then "-" else "") .. out
end

-- 0..1 progress -> "65/100"-style label helper
function Format.ratio(current: number, max: number, short: boolean?): string
	if short then
		return Format.short(current) .. "/" .. Format.short(max)
	end
	return Format.commas(current) .. "/" .. Format.commas(max)
end

-- chance in percent -> "70%", "5%", "0.9%", "0.05%", "<0.001%" (odds rows)
function Format.percent(chance: number): string
	if chance <= 0 then
		return "0%"
	elseif chance < 0.001 then
		return "<0.001%"
	end
	local digits = if chance >= 10 then 0 elseif chance >= 1 then 1 elseif chance >= 0.1 then 2 else 3
	return Format.trim(string.format("%." .. digits .. "f", chance)) .. "%"
end

-- seconds -> "17:25:22" / "02:30" / "1d 23:59:20"
function Format.clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = seconds // 86400
	local h = (seconds % 86400) // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if d > 0 then
		return string.format("%dd %02d:%02d:%02d", d, h, m, s)
	elseif h > 0 then
		return string.format("%02d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

return Format
