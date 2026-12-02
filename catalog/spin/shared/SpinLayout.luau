--[[
	The wheel window's layout (pure, checked in Lune; ported from HarvestHex UI/SpinWindow.layout).
	In the window's main region (w, h; floorText = MenuLayout.minText(scale)): the wheel
	S = h / 1.135 (its rim and pointer overhang) on the left, the column on the right: the legend,
	the status line, Spin and the packs row (room is kept for it even when the policy hides it).
	The legend is 2 columns when they fit, else 1 column with shorter rows; only if those would
	squash the text does the wheel shrink until 2 columns fit.
	  SpinLayout.layout(w, h, floorText, prices) -> { size, labels, compact, cols, textSize, rowH,
	      lineH, buttonH, iconSize, pctW, colX, colW, legendH, columnH, ladder }
	  SpinLayout.wheelLabels(size, floorText) -> (labels?, compact)
	  SpinLayout.ladder(floorText, slotH, prices) -> { ts, captionTs, h, minW, minCol, gap }
	prices = the packs' Robux prices (for the ladder's widths).
]]

local Shared = script.Parent.Parent.Parent
local World = require(Shared.UI.StudKit.Core.World)
local MenuLayout = require(Shared.UI.StudKit.Core.MenuLayout)
local SpinConfig = require(script.Parent.SpinConfig)
local SpinMath = require(script.Parent.SpinMath)

local SpinLayout = {}

SpinLayout.GAP = 12
SpinLayout.ROW = 36
SpinLayout.COL_GAP = 16
SpinLayout.LADDER_GAP = 8

function SpinLayout.wheelLabels(size: number, floorText: number): (any?, boolean)
	local compact = math.floor(size * 0.042) < floorText or math.floor(size * 0.054) < floorText
	if not compact then
		return nil, false
	end
	return {
		chance = { r = 0.22, size = floorText / size, min = floorText },
		art = { r = 0.36, size = 0.17 },
	}, true
end

function SpinLayout.ladder(floorText: number, slotH: number, prices: { number }): any
	local ts = math.max(floorText, 26)
	local captionTs = math.max(floorText, 20)
	local widest = 0
	for _, price in prices do
		widest = math.max(widest, World.textWidth(tostring(price), ts))
	end
	local n = math.max(1, #prices)
	local minW = math.ceil(widest + ts + ts * 0.18 + 26)
	local h = slotH - (math.ceil(captionTs / 2) + 2)
	return { ts = ts, captionTs = captionTs, h = h, minW = minW, minCol = n * minW + (n - 1) * SpinLayout.LADDER_GAP, gap = SpinLayout.LADDER_GAP }
end

local function legendHeight(n: number, rowH: number, cols: number): number
	local rows = math.ceil(n / cols)
	return 16 + rows * rowH + (rows - 1) * 4
end

function SpinLayout.layout(w: number, h: number, floorText: number, prices: { number }): any
	local GAP = SpinLayout.GAP
	local textSize = math.max(floorText, 22)
	local lineH = textSize + 8
	local buttonH = MenuLayout.BUTTON_HEIGHT.md
	local pctW = 0
	for _, o in SpinMath.odds() do
		pctW = math.max(pctW, World.textWidth(o.pct, textSize))
	end
	pctW = math.ceil(pctW) + 4
	local nameW = 0
	for _, seg in SpinConfig.segments do
		nameW = math.max(nameW, World.textWidth(seg.name, textSize))
	end
	nameW = math.ceil(nameW) + 2
	local function cellW(rowH: number): number
		return (rowH - 6) + 6 + nameW + 4 + pctW
	end
	local fixed = GAP + lineH + GAP + buttonH + GAP + buttonH
	local function colXOf(size: number): number
		return math.floor(size * 1.09) + SpinLayout.COL_GAP
	end
	local ladder = SpinLayout.ladder(floorText, buttonH, prices)
	local size = math.floor(h / 1.135)
	size = math.min(size, math.floor((w - ladder.minCol - SpinLayout.COL_GAP) / 1.09))
	local colW = w - colXOf(size)
	local rowH, cols = SpinLayout.ROW, 2
	if colW < 16 + 8 + 2 * cellW(rowH) then
		cols = 1
		local n = #SpinConfig.segments
		rowH = math.min(SpinLayout.ROW, math.floor((h - fixed - 16 - (n - 1) * 4) / n))
		if rowH < textSize + 8 then
			cols, rowH = 2, SpinLayout.ROW
			size = math.min(size, math.floor((w - (16 + 8 + 2 * cellW(rowH)) - SpinLayout.COL_GAP) / 1.09))
		end
	end
	local colX = colXOf(size)
	local labels, compact = SpinLayout.wheelLabels(size, floorText)
	local legendH = legendHeight(#SpinConfig.segments, rowH, cols)
	return {
		size = size,
		labels = labels,
		compact = compact,
		cols = cols,
		textSize = textSize,
		rowH = rowH,
		lineH = lineH,
		buttonH = buttonH,
		iconSize = rowH - 6,
		pctW = pctW,
		colX = colX,
		colW = w - colX,
		legendH = legendH,
		columnH = legendH + fixed,
		ladder = ladder,
	}
end

return SpinLayout
