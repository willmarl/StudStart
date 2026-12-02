--!strict
-- StudKit/Core/Color
-- Pure colour math. Every shade in StudKit is derived from ONE base colour per role
-- (see docs/STYLE.md, "Bevel recipes"). No Roblox services, no React: unit-tested in Lune.

local Color = {}

export type ToySlab = {
	top: Color3,
	mid: Color3,
	bottom: Color3,
	outline: Color3,
	rim: Color3,
	lip: Color3,
}

export type GlassSlab = {
	top: Color3,
	bottom: Color3,
	hlTop: Color3,
	hlBottom: Color3,
	lip: Color3,
	outline: Color3,
	outlineTint: Color3,
}

-- Tunables of the recipes. Exposed so tests and STYLE.md quote the same numbers.
Color.K = {
	-- shared hue rule
	hueNear = 45, -- degrees: within this distance of a secondary hue, shift strongly
	hueNearFactor = 0.8, -- fraction of the distance travelled when near
	hueFarFactor = 0.1, -- fraction travelled when far
	bottomHueFactor = 0.8, -- bottom moves the other way by this fraction of the top shift
	greyBelow = 0.15, -- saturation below this counts as grey
	-- Toy (game 4)
	toyTopSat = 0.9,
	toyTopValueBoost = 0.16, -- scaled by (1 - s): greys get a big spread, colours almost none
	toyBottomSatPull = 0.7, -- bottom saturation moves 70% of the way to 1
	toyBottomValueDrop = 0.19, -- scaled by (1 - s)
	toyOutlineValue = 0.25,
	toyOutlineGrey = 0.15,
	toyRimSat = 0.55,
	toyRimGreyValue = 0.8,
	-- Glass (game 3)
	glassValue = 0.86,
	glassBottomSat = 1.12,
	glassHighlightMix = 0.5, -- highlight ring = stop mixed 50% with white
	glassLip = 0.565, -- lip = bottom stop RGB x 0.565 (measured: #D6050D -> #790307)
	glassOutline = Color3.fromRGB(0x16, 0x18, 0x1C), -- the ONE neutral outline
	glassTintValue = 0.3, -- tinted outline value (tabs, chips, HUD toggles)
	-- states
	disabledValue = 0.58,
	disabledSat = 0.95,
}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function wrapHue(h: number): number
	h = h % 360
	if h < 0 then
		h += 360
	end
	return h
end
Color.wrapHue = wrapHue

function Color.fromHex(hex: string): Color3
	return Color3.fromHex(hex)
end

function Color.toHex(c: Color3): string
	return string.upper(c:ToHex())
end

-- Returns hue in DEGREES (0-360), saturation and value (0-1).
function Color.toHSV(c: Color3): (number, number, number)
	local h, s, v = c:ToHSV()
	return h * 360, s, v
end

function Color.fromHSV(h: number, s: number, v: number): Color3
	return Color3.fromHSV(wrapHue(h) / 360, clamp01(s), clamp01(v))
end

function Color.mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

-- Multiply RGB channels (used by the Glass lip rule).
function Color.mul(c: Color3, k: number): Color3
	return Color3.new(clamp01(c.R * k), clamp01(c.G * k), clamp01(c.B * k))
end

function Color.luminance(c: Color3): number
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

-- Signed shortest distance from hue `from` to hue `to`, in degrees (-180, 180].
function Color.hueDelta(from: number, to: number): number
	local d = (to - from) % 360
	if d > 180 then
		d -= 360
	end
	return d
end

-- The nearest of the bright secondary hues (yellow 60, cyan 180, magenta 300) and the
-- signed distance to it. Gradient tops lean toward it; bottoms lean away.
function Color.nearestSecondary(h: number): (number, number)
	local best, bestD = 60, math.huge
	for _, target in { 60, 180, 300 } do
		local d = Color.hueDelta(h, target)
		if math.abs(d) < math.abs(bestD) then
			best, bestD = target, d
		end
	end
	return best, bestD
end

-- How far (signed degrees) the TOP stop's hue moves from the base hue.
function Color.topHueShift(h: number): number
	local _, d = Color.nearestSecondary(h)
	local ad = math.abs(d)
	local k = if ad <= Color.K.hueNear then Color.K.hueNearFactor else Color.K.hueFarFactor
	return d * k
end

function Color.isGrey(c: Color3): boolean
	local _, s = Color.toHSV(c)
	return s < Color.K.greyBelow
end

--[[
	Toy recipe (game 4). Base = the MIDDLE stop of a 3-stop vertical gradient.
	  top     = hue + shift (toward the nearest secondary), sat x0.9, value lifted for greys
	  bottom  = hue - 0.8*shift, sat pulled 70% toward 1, value dropped for greys
	  outline = bottom hue at full saturation, value 0.25 (greys: value 0.15)
	  rim     = base hue, sat min(s, 0.55), value 1 (greys: value 0.8)
	  lip     = outline (game 4's lip is a thicker bottom outline)
]]
function Color.deriveToy(base: Color3): ToySlab
	local K = Color.K
	local h, s, v = Color.toHSV(base)
	local grey = s < K.greyBelow
	local chroma = math.clamp(s / 0.3, 0, 1)
	local shift = if grey then 0 else Color.topHueShift(h)

	local top = Color.fromHSV(h + shift, s * K.toyTopSat, math.min(1, v * (1 + K.toyTopValueBoost * (1 - s))))
	local bottomHue = h - shift * K.bottomHueFactor
	local bottom =
		Color.fromHSV(bottomHue, s + (1 - s) * K.toyBottomSatPull * chroma, v * (1 - K.toyBottomValueDrop * (1 - s)))
	local outline = if grey
		then Color.fromHSV(0, 0, K.toyOutlineGrey)
		else Color.fromHSV(bottomHue, 1, K.toyOutlineValue)
	local rim = if grey then Color.fromHSV(0, 0, K.toyRimGreyValue) else Color.fromHSV(h, math.min(s, K.toyRimSat), 1)
	return {
		top = top,
		mid = base,
		bottom = bottom,
		outline = outline,
		rim = rim,
		lip = outline,
	}
end

--[[
	Glass recipe (game 3). Base = the same semantic base colour; 2-stop gradient.
	  top      = hue + shift, value x0.86
	  bottom   = hue - 0.8*shift, sat x1.12, value x0.86
	  hlTop    = top mixed 50% with white      (inner highlight ring, top/sides)
	  hlBottom = bottom mixed 50% with white   (lower highlight row)
	  lip      = bottom RGB x 0.565            (dark saturated band under the face)
	  outline  = one neutral near-black #16181C
	  outlineTint = bottom hue, full sat, value 0.3 (tabs, chips, HUD toggles)
]]
function Color.deriveGlass(base: Color3): GlassSlab
	local K = Color.K
	local h, s, v = Color.toHSV(base)
	local grey = s < K.greyBelow
	local shift = if grey then 0 else Color.topHueShift(h)
	local top = Color.fromHSV(h + shift, s, math.min(1, v * (1 + 0.12 * (1 - s))) * K.glassValue)
	local bottomHue = h - shift * K.bottomHueFactor
	local bottom = Color.fromHSV(bottomHue, math.min(1, s * K.glassBottomSat), v * K.glassValue * (1 - 0.35 * (1 - s)))
	local white = Color3.new(1, 1, 1)
	return {
		top = top,
		bottom = bottom,
		hlTop = Color.mix(top, white, K.glassHighlightMix),
		hlBottom = Color.mix(bottom, white, K.glassHighlightMix),
		lip = Color.mul(bottom, K.glassLip),
		outline = K.glassOutline,
		outlineTint = if grey then Color.fromHSV(0, 0, 0.22) else Color.fromHSV(bottomHue, 1, K.glassTintValue),
	}
end

-- Disabled = the same colour darkened to ~58% value and slightly desaturated (label stays white).
function Color.disabled(c: Color3): Color3
	local h, s, v = Color.toHSV(c)
	return Color.fromHSV(h, s * Color.K.disabledSat, v * Color.K.disabledValue)
end

-- Rarity stripe pair (index cards): light = 60% white, dark = 40% white.
function Color.stripes(base: Color3): (Color3, Color3)
	local white = Color3.new(1, 1, 1)
	return Color.mix(base, white, 0.6), Color.mix(base, white, 0.4)
end

-- Dark stroke for coloured text: the text hue at value 0.2.
function Color.textStroke(c: Color3): Color3
	local h, s = Color.toHSV(c)
	if s < Color.K.greyBelow then
		return Color3.fromRGB(0x12, 0x12, 0x12)
	end
	return Color.fromHSV(h, 1, 0.2)
end

-- Rainbow stop lists (Color3 arrays). Toy = saturated (game 4 Buy 10), pastel = Prismatic (game 3).
Color.RAINBOW = {
	"#E81200",
	"#FF4C00",
	"#FFAF00",
	"#FFF200",
	"#00FD69",
	"#00FFD8",
	"#0976F6",
	"#A400FF",
	"#D800FE",
	"#FA00DA",
	"#FD0076",
	"#E70029",
}
Color.PRISMATIC = { "#FF5C80", "#FF8D5F", "#F3CC68", "#B9EB6F", "#79EC87", "#76AFE7", "#A68DEE", "#C06BFF" }

-- Build a ColorSequence from a list of hex strings (evenly spaced). `loop` repeats the first
-- stop at the end so a scrolling offset wraps seamlessly.
function Color.sequence(hexes: { string }, loop: boolean?): ColorSequence
	local list = table.clone(hexes)
	if loop then
		table.insert(list, hexes[1])
	end
	local kps = {}
	local n = #list
	for i, hex in list do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (n - 1), Color3.fromHex(hex)))
	end
	return ColorSequence.new(kps)
end

-- A looping gradient shifted by phase t (0..1): the stops slide right and wrap around, so a
-- rainbow can scroll forever without the clamped edge colours a UIGradient Offset leaves.
-- colors are evenly spaced around a loop (the first colour is NOT repeated at the end).
function Color.cycleSequence(colors: { Color3 }, t: number): ColorSequence
	local n = #colors
	local shift = (t % 1) * n
	local kps = {}
	-- the colour at position x (0..1) along the bar
	local function at(x: number): Color3
		local f = (x * n - shift) % n
		local i = math.floor(f)
		local a, b = colors[i + 1], colors[(i + 1) % n + 1]
		return a:Lerp(b, f - i)
	end
	table.insert(kps, ColorSequenceKeypoint.new(0, at(0)))
	local positions = {}
	for i = 0, n - 1 do
		local x = ((i + shift) % n) / n
		if x > 1e-4 and x < 1 - 1e-4 then
			table.insert(positions, x)
		end
	end
	table.sort(positions)
	for _, x in positions do
		table.insert(kps, ColorSequenceKeypoint.new(x, at(x)))
	end
	table.insert(kps, ColorSequenceKeypoint.new(1, at(1)))
	return ColorSequence.new(kps)
end

function Color.hexList(hexes: { string }): { Color3 }
	local out = {}
	for i, h in hexes do
		out[i] = Color3.fromHex(h)
	end
	return out
end

-- Evenly spaced ColorSequence from Color3 values.
function Color.sequenceOf(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local kps = {}
	for i, c in colors do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(kps)
end

return Color
