--[[
	The Daily Rewards window's layout (pure, checked in Lune). Ported from HarvestHex
	Shared/UI/DailyLayout (itself DigPower's PhoneFit.dailyLayout): a big window (SIZE; a phone's
	90% x 84%, MenuLayout.windowSize) whose body (`main`, the window's MenuLayout region { w, h })
	holds, top to bottom:
	  lines     the white subtitle and the yellow line (two rows; one row when the body is short,
	            ONE_LINE_UNDER; none at all when even that would squeeze the cards under
	            MIN_CARD_H: the Galaxy A06)
	  calendar  days 1-6 a 3 x 2 grid, day 7 the tall grand card on the right (GRAND_UNITS card
	            widths); the "Day N" labels straddle the cards' top edges (LABEL, ROW_GAP)
	  bar       Skip Day left, the countdown in the middle, Unlock All right (BAR high, md
	            buttons everywhere: the tap floor)
	Every rect is in the body's own coordinates.
	  DailyLayout.body(main) -> { lines, oneLine, sub?, warn?, textSize, calendar, gap, skip,
	                              timer, unlock, buttonSize, barH, timerSize }
	  DailyLayout.calendar(w, h, gap) -> { [1..7] = { x, y, w, h } }
]]

local World = require(script.Parent.Parent.Parent.UI.StudKit.Core.World) -- (text widths: the countdown fits its box)

local DailyLayout = {}

DailyLayout.TIMER_TEXT = "Next reward in 23:59:59"
DailyLayout.SIZE = Vector2.new(1200, 740) -- (a phone shrinks it to its 90% x 84%)
DailyLayout.LABEL = 22
DailyLayout.ROW_GAP = 28
DailyLayout.COL_GAP = 16
DailyLayout.GRAND_UNITS = 1.2
DailyLayout.BAR = 76 -- md buttons: the 36 sp tap floor at the A06's scale is 75
DailyLayout.BAR_GAP = 16
DailyLayout.ONE_LINE_UNDER = 560
DailyLayout.MIN_CARD_H = 140
DailyLayout.POPUP_ROWS = 3 -- the Collect popup's rows (the rest fold into the last)

function DailyLayout.calendar(w: number, h: number, gap: number?): { { x: number, y: number, w: number, h: number } }
	local rowGap = gap or DailyLayout.ROW_GAP
	local colGap = DailyLayout.COL_GAP
	local cols, rows = 3, 2
	local cardW = math.floor((w - colGap * cols) / (cols + DailyLayout.GRAND_UNITS))
	local cardH = math.floor((h - rowGap * (rows - 1)) / rows)
	local out = {}
	for i = 1, 6 do
		local c, r = (i - 1) % cols, (i - 1) // cols
		out[i] = { x = c * (cardW + colGap), y = r * (cardH + rowGap), w = cardW, h = cardH }
	end
	local gx = cols * (cardW + colGap)
	out[7] = { x = gx, y = 0, w = w - gx, h = h }
	return out
end

local function cardH(calH: number): number
	return math.floor((calH - DailyLayout.ROW_GAP) / 2)
end

function DailyLayout.body(main: any): any
	local w, h = main.w, main.h
	local short = h < DailyLayout.ONE_LINE_UNDER
	local barH = DailyLayout.BAR
	local barY = h - barH
	local out: any = { oneLine = short, lines = true, barH = barH, buttonSize = "md" }
	local function calendarFrom(top: number)
		local calY = top + DailyLayout.LABEL
		return { x = 0, y = calY, w = w, h = math.max(0, barY - DailyLayout.BAR_GAP - calY) }
	end
	local top
	if short then
		local lineH = 40
		local subW = math.floor(w * 0.55)
		out.sub = { x = 0, y = 0, w = subW, h = lineH }
		out.warn = { x = subW + 12, y = 0, w = w - subW - 12, h = lineH }
		out.textSize = { sub = 32, warn = 30 }
		top = lineH + 4
	else
		out.sub = { x = 0, y = 0, w = w, h = 46 }
		out.warn = { x = 0, y = 48, w = w, h = 40 }
		out.textSize = { sub = 40, warn = 34 }
		top = 48 + 40 + 6
	end
	out.calendar = calendarFrom(top)
	if cardH(out.calendar.h) < DailyLayout.MIN_CARD_H then
		out.lines, out.sub, out.warn = false, nil, nil
		out.calendar = calendarFrom(0)
	end
	out.gap = DailyLayout.ROW_GAP
	local bw = math.floor(math.clamp(w * 0.29, 200, 335))
	out.skip = { x = 0, y = barY, w = bw, h = barH }
	out.unlock = { x = w - bw, y = barY, w = bw, h = barH }
	out.timer = { x = bw + 16, y = barY, w = math.max(0, w - 2 * (bw + 16)), h = barH }
	local timerSize = if short then 30 else 36
	while timerSize > 16 and World.textWidth(DailyLayout.TIMER_TEXT, timerSize) > out.timer.w do
		timerSize -= 1
	end
	out.timerSize = timerSize
	return out
end

return DailyLayout
