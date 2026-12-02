--!strict
-- StudKit/Core/MenuLayout
-- Pure geometry for menus (docs/MENUS.md): window size classes, the window body's regions,
-- the action bar, the before -> after column grid, grid columns, the reward calendar, the buy
-- ladder's bow and the spin wheel's angles. No React, no services: the components draw what
-- these functions compute, and `lune run check` tests the numbers.

local World = require(script.Parent.World) -- (pure here: its text width estimate)

local MenuLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Column = { x: number, w: number }

--------------------------------------------------------------------------------
-- Window size classes (MENUS 1.14)
--------------------------------------------------------------------------------

-- Fallback when a game's layout override has no classes.
MenuLayout.CLASSES = {
	S = Vector2.new(720, 620),
	M = Vector2.new(850, 630),
	L = Vector2.new(1015, 770),
	Wide = Vector2.new(920, 510),
	Dialog = Vector2.new(620, 420),
	Panel = Vector2.new(860, 440),
}

--[[
	windowSize(layoutWindow, size, device?, design?) -> Vector2 (whole design px)
	  size     a class name ("S" | "M" | "L" | "Wide" | "Dialog" | "Panel"), a Vector2, or nil
	           (the old default 760 x 600)
	  device   "phone": every class but Dialog becomes phoneWidth x phoneHeight of the design
	           canvas (90% x 84%); a Dialog only shrinks to fit it
	  design   the design canvas; any window is clamped to it minus a 16 px margin each side
]]
function MenuLayout.windowSize(layoutWindow: any, size: any, device: string?, design: Vector2?): Vector2
	local lw = layoutWindow or {}
	local classes = lw.classes or MenuLayout.CLASSES
	local v: Vector2
	local isClass = type(size) == "string"
	if isClass then
		v = classes[size] or MenuLayout.CLASSES[size] or classes.M or MenuLayout.CLASSES.M
	elseif typeof(size) == "Vector2" then
		v = size
	else
		v = Vector2.new(760, 600)
	end
	if design then
		local phoneW = math.floor(design.X * (lw.phoneWidth or 0.9))
		local phoneH = math.floor(design.Y * (lw.phoneHeight or 0.84))
		if device == "phone" and isClass and size ~= "Dialog" then
			v = Vector2.new(phoneW, phoneH)
		elseif device == "phone" then
			v = Vector2.new(math.min(v.X, phoneW), math.min(v.Y, phoneH))
		end
		v = Vector2.new(math.min(v.X, design.X - 32), math.min(v.Y, design.Y - 32))
	end
	return Vector2.new(math.floor(v.X), math.floor(v.Y))
end

--------------------------------------------------------------------------------
-- Touch: keep windows and panels clear of the thumbstick and the jump button
--------------------------------------------------------------------------------

local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
MenuLayout.overlaps = overlaps

--[[
	clearOfZones(rect, zones, bounds, gap?) -> rect (+ .mode = "fits" | "above" | "between")
	Moves / shrinks a rect (design px) so it overlaps none of `zones` (Scale.touchZones: thumb
	bottom-left, jump bottom-right) and stays inside `bounds` = { left, top, right, bottom }.
	Two ways out, and the bigger one wins:
	  above    the full width, its bottom `gap` over the highest zone it met
	  between  the full height, between the zones its height reaches (its centre kept if it fits)
	Whole px. The rect never grows.
]]
function MenuLayout.clearOfZones(rect: Rect, zones: { Rect }, bounds: any, gap: number?): any
	local g = gap or 16
	local w = math.min(rect.w, bounds.right - bounds.left)
	local h = math.min(rect.h, bounds.bottom - bounds.top)
	local x = math.clamp(rect.x, bounds.left, bounds.right - w)
	local y = math.clamp(rect.y, bounds.top, bounds.bottom - h)
	local r = { x = x, y = y, w = w, h = h }
	local hit = {}
	for _, z in zones do
		if z and overlaps(r, z) then
			table.insert(hit, z)
		end
	end
	if #hit == 0 then
		return { x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h), mode = "fits" }
	end
	-- above: keep the width, end over the highest zone hit
	local floorY = bounds.bottom
	for _, z in hit do
		floorY = math.min(floorY, z.y - g)
	end
	local ah = math.max(0, math.min(h, floorY - bounds.top))
	local above = { x = x, y = math.clamp(y, bounds.top, math.max(bounds.top, floorY - ah)), w = w, h = ah, mode = "above" }
	-- between: keep the height, narrow between every zone this height reaches
	local left, right = bounds.left, bounds.right
	for _, z in zones do
		if z and z.y < y + h then
			if z.x + z.w / 2 < (bounds.left + bounds.right) / 2 then
				left = math.max(left, z.x + z.w + g)
			else
				right = math.min(right, z.x - g)
			end
		end
	end
	local bw = math.max(0, math.min(w, right - left))
	local between = { x = math.clamp(x + (w - bw) / 2, left, math.max(left, right - bw)), y = y, w = bw, h = h, mode = "between" }
	local best = if between.w * between.h >= above.w * above.h then between else above
	best.x, best.y = math.floor(best.x), math.floor(best.y)
	best.w, best.h = math.floor(best.w), math.floor(best.h)
	return best
end

--[[
	rowFit(n, cell, gap, width) -> Vector2
	The cell size (aspect kept, never bigger than `cell`) that puts n cells `gap` apart inside
	`width` (a card row centred between the touch zones: width = design.X - 2 * (thumb.w + gap)).
]]
function MenuLayout.rowFit(n: number, cell: Vector2, gap: number, width: number): Vector2
	local count = math.max(1, n)
	local w = math.min(cell.X, math.floor((width - (count - 1) * gap) / count))
	w = math.max(1, w)
	return Vector2.new(w, math.floor(cell.Y * w / cell.X))
end

--[[
	windowRect(layout, size, sc, opts?) -> { size: Vector2, centre: Vector2, mode }
	Where a window of `size` (a class or a Vector2, as windowSize) goes: `layout` = theme.layout,
	`sc` = Provider.useScale() (design, device, touch, safe, zones). Off touch it is windowSize at
	(50%, layout.window.centerY). On touch the window stays under the topbar (sc.safe.top) and off
	the touch controls (sc.zones, MenuLayout.clearOfZones). opts.extent = { left, right } design px
	the window draws outside its rect (the panel frame's close button), kept on screen too.
	Windows that size their content from the window (cell grids) call this too.
]]
function MenuLayout.windowRect(layout: any, size: any, sc: any, opts: any?): any
	local o = opts or {}
	local lw = layout.window or layout
	local design: Vector2 = sc.design
	local want = MenuLayout.windowSize(lw, size, sc.device, design)
	local centre = Vector2.new(design.X / 2, design.Y * (lw.centerY or 0.48))
	if not sc.touch or not sc.zones then
		return { size = want, centre = centre, mode = "desktop" }
	end
	local ext = o.extent or {}
	local safe = sc.safe or { left = 18, top = 70, right = 18, bottom = 18 }
	local bounds = {
		left = safe.left + (ext.left or 0),
		top = safe.top + (o.topGap or 8),
		right = design.X - safe.right - (ext.right or 0),
		bottom = design.Y - safe.bottom,
	}
	local zones = { sc.zones.thumb, sc.zones.jump }
	local r = MenuLayout.clearOfZones(
		{ x = centre.X - want.X / 2, y = centre.Y - want.Y / 2, w = want.X, h = want.Y },
		zones,
		bounds,
		layout.touchGap
	)
	return { size = Vector2.new(r.w, r.h), centre = Vector2.new(r.x + r.w / 2, r.y + r.h / 2), mode = r.mode }
end

--[[
	windowRegions(size, win, opts) -> { content, line?, main, footer? } rects in the window's own
	coordinates. `win` = preset.window tokens. opts:
	  frame         "window" (default) | "panel" (no header; the title straddles the body's top)
	  line          true when the one-line warning is shown
	  footerHeight  height of the pinned footer (0 / nil = none)
	  padding       body padding override
	  lineHeight    default 48; gap default 14
]]
function MenuLayout.windowRegions(size: Vector2, win: any, opts: any?): any
	local o = opts or {}
	local hdr = win.header
	local padding = o.padding or win.padding
	local panel = o.frame == "panel"
	local overhang = if panel then 0 else hdr.overhang
	local top
	if panel then
		top = MenuLayout.panelBodyTop(win) + MenuLayout.panelTitleRoom(win)
	else
		top = hdr.height
	end
	local content = {
		x = overhang + padding,
		y = top + padding,
		w = size.X - 2 * (overhang + padding),
		h = size.Y - top - 2 * padding,
	}
	local gap = o.gap or 14
	local lineH = o.lineHeight or 48
	local out: any = { content = content }
	local y0 = content.y
	local y1 = content.y + content.h
	if o.line then
		out.line = { x = content.x, y = y0, w = content.w, h = lineH }
		y0 += lineH + gap
	end
	if o.footerHeight and o.footerHeight > 0 then
		out.footer = { x = content.x, y = y1 - o.footerHeight, w = content.w, h = o.footerHeight }
		y1 -= o.footerHeight + gap
	end
	out.main = { x = content.x, y = y0, w = content.w, h = math.max(0, y1 - y0) }
	return out
end

-- The panel frame (MENUS 1.19): the body starts half a title below the frame's top, so the title
-- straddles the body's top edge; the content starts under the title's lower half.
function MenuLayout.panelTitleSize(win: any): number
	return math.floor(win.header.titleSize * 1.4)
end
function MenuLayout.panelBodyTop(win: any): number
	return math.floor(MenuLayout.panelTitleSize(win) * 0.55)
end
function MenuLayout.panelTitleRoom(win: any): number
	return math.floor(MenuLayout.panelTitleSize(win) * 0.5)
end

--------------------------------------------------------------------------------
-- Action bar (MENUS 1.6, 1.7, 1.12)
--------------------------------------------------------------------------------

MenuLayout.BUTTON_HEIGHT = { sm = 56, md = 76, lg = 91, xl = 109 }
-- DetailPanel's inner padding, and the Toy inset's lip under it (MasterDetail lines the bulk
-- bar's bottom up with the panel's last action)
MenuLayout.DETAIL_PAD = 14
MenuLayout.INSET_EDGE = 6 -- (Toy inset: outline 3 + lip 3; a Glass inset has neither)
MenuLayout.BAR_HEIGHT = 60
MenuLayout.BAR_GAP = 14
MenuLayout.CAPTION_ROOM = 16

-- Height of an ActionBar from its props (size, requirement, captions).
function MenuLayout.actionBarHeight(p: any?): number
	local props = p or {}
	local h = MenuLayout.BUTTON_HEIGHT[props.size or "lg"] or MenuLayout.BUTTON_HEIGHT.lg
	local caption = props.premium ~= nil
	for _, a in props.actions or {} do
		if a.caption or (a.disabled and a.reason) then
			caption = true
		end
	end
	h += if caption then MenuLayout.CAPTION_ROOM else 6
	if props.requirement then
		h += MenuLayout.BAR_HEIGHT + MenuLayout.BAR_GAP
	end
	return h
end

--[[
	rowActions(height, count) -> { { y, h } }
	A ListRow's right-hand buttons stacked top to bottom (a state over the action it allows:
	"Claimed" over "Equip"): ROW_ACTION.pad from the row's top and bottom, ROW_ACTION.gap
	apart, each at most ROW_ACTION.height tall; on a short row they shorten together (never
	under ROW_ACTION.min, so a row too short for the stack shows it overflowing, which a check
	catches). One action keeps the row's usual top-right button.
]]
MenuLayout.ROW_ACTION = { height = 72, pad = 14, gap = 10, min = 44 }
function MenuLayout.rowActions(height: number, count: number): { { y: number, h: number } }
	local R = MenuLayout.ROW_ACTION
	local out = {}
	local n = math.max(math.floor(count), 0)
	if n == 0 then
		return out
	end
	local h = if n == 1 then R.height else math.min(R.height, math.floor((height - 2 * R.pad - R.gap * (n - 1)) / n))
	h = math.max(h, R.min)
	for i = 1, n do
		out[i] = { y = R.pad + (i - 1) * (h + R.gap), h = h }
	end
	return out
end

--------------------------------------------------------------------------------
-- Fitting text and stacks into short boxes (a phone's short canvas)
--------------------------------------------------------------------------------

MenuLayout.LINE_HEIGHT = 1.15 -- a text line's height, as a share of its TextSize

--[[
	fitText(text, size, maxW, maxH?, minShare?) -> { size, text, lines, width }
	The biggest TextSize (at most `size`) that draws `text` inside maxW x maxH design px, on one
	line or, when that would shrink it under `minShare` (default 0.75) of `size` and two lines
	are bigger, on two lines broken at the space that makes the longer line shortest ("Steel
	Crate:" / "Gopher"). `text` comes back with the "\n"; width is the estimated drawn width
	(World.textWidth: the kit's heavy font). Draw it in a box this big with `fit` on, so a
	wider real font still shrinks instead of spilling.
]]
function MenuLayout.fitText(text: string, size: number, maxW: number, maxH: number?, minShare: number?): any
	local h = maxH or math.huge
	local w1 = math.max(World.textWidth(text, 1), 0.01)
	local one = math.floor(math.min(size, maxW / w1, h / MenuLayout.LINE_HEIGHT))
	local best = { size = one, text = text, lines = 1, width = w1 * one }
	if one >= size * (minShare or 0.75) then
		return best
	end
	local words = string.split(text, " ")
	local bestWide = math.huge
	for i = 1, #words - 1 do
		local a = table.concat(words, " ", 1, i)
		local b = table.concat(words, " ", i + 1)
		local wide = math.max(World.textWidth(a, 1), World.textWidth(b, 1), 0.01)
		local two = math.floor(math.min(size, maxW / wide, h / (2 * MenuLayout.LINE_HEIGHT)))
		-- (bigger wins; at the same size, the more even break)
		if two > best.size or (two == best.size and best.lines == 2 and wide < bestWide) then
			best = { size = two, text = a .. "\n" .. b, lines = 2, width = wide * two }
			bestWide = wide
		end
	end
	return best
end

--[[
	detailFit(height, opts) -> { card, scale, stats, buttonHeight, destructiveGap }
	DetailPanel's card on a short panel: `height` = the panel's height (design px); opts =
	{ cardHeight, stats (count), actions (count), destructive (bool), buttonHeight, gap,
	minCard (72), minButton (52) }. The card gives up height first (scale = how much to shrink
	what it holds, never over 1), down to minCard; then the stat pills go (stats = false), then
	the 24 px gap over the destructive action narrows to `gap`, then the buttons shorten (never
	under minButton), so the actions never sit on anything.
]]
MenuLayout.DETAIL_TITLE = 56
-- A DetailPanel button's height: the asked height (default 72), and on touch never under the tap
-- floor (MIN_TAP_PX screen px: 72 design px drew 34.7 px on a phone at the 0.4815 scale floor).
-- Desktop keeps the asked height.
function MenuLayout.detailButton(asked: number?, scale: number, touch: boolean?): number
	local h = asked or 72
	if touch then
		h = math.max(h, MenuLayout.minTap(scale))
	end
	return h
end
MenuLayout.DESTRUCTIVE_GAP = 24
function MenuLayout.detailFit(height: number, opts: any): any
	local o = opts or {}
	local cardH = o.cardHeight or 180
	local buttonH = o.buttonHeight or 72
	local gap = o.gap or 10
	local actions = o.actions or 0
	local buttons = actions + (if o.destructive then 1 else 0)
	local destructiveGap = MenuLayout.DESTRUCTIVE_GAP
	local function stackH(): number
		local h = actions * buttonH + math.max(0, actions - 1) * gap
		if o.destructive then
			h += buttonH + (if actions > 0 then destructiveGap else 0)
		end
		return h
	end
	local inner = height - 2 * MenuLayout.DETAIL_PAD - MenuLayout.INSET_EDGE -- (and the lip under the inset)
	-- the pills give way one at a time: they shorten (statHeight -> statMin), then
	-- the LAST pill goes, then the next, so the first pill (the most important: a goal, a requirement) stays longest
	local statN = o.stats or 0
	local statGap = MenuLayout.STAT_GAP
	local statH = o.statHeight or MenuLayout.STAT_HEIGHT
	local statMin = math.min(statH, o.statMin or MenuLayout.STAT_MIN)
	-- (a pill whose text needs two lines is STAT_LINE taller: MenuLayout.pillText)
	local extras = o.statExtra or {}
	local function room(n: number, sh: number): number
		local statsH = if n > 0 then n * sh + (n - 1) * statGap + gap else 0
		for i = 1, n do
			statsH += extras[i] or 0
		end
		return inner - (MenuLayout.DETAIL_TITLE + 4) - 10 - statsH - stackH()
	end
	local minCard = o.minCard or 72
	local kept = statN
	local card = room(kept, statH)
	if kept > 0 and card < minCard then
		-- shorter pills first: just short enough, never under statMin
		local need = minCard - card
		statH = math.max(statMin, statH - math.ceil(need / kept))
		card = room(kept, statH)
	end
	while kept > 0 and card < minCard do
		kept -= 1
		card = room(kept, statH)
	end
	if kept > 0 then
		-- pills that survived take back height the card doesn't need
		while statH < (o.statHeight or MenuLayout.STAT_HEIGHT) and room(kept, statH + 1) >= minCard do
			statH += 1
		end
		card = room(kept, statH)
	end
	if card < minCard and o.destructive and actions > 0 then
		destructiveGap = gap
		card = room(kept, statH)
	end
	if card < minCard and buttons > 0 then
		local short = math.ceil((minCard - card) / buttons)
		buttonH = math.max(o.minButton or 52, buttonH - short)
		card = room(kept, statH)
	end
	card = math.max(0, math.floor(math.min(cardH, card)))
	return {
		card = card,
		scale = math.clamp(card / cardH, 0, 1),
		stats = kept > 0, -- (any pill left; kept for older callers)
		statCount = kept,
		statHeight = statH,
		statExtra = extras,
		buttonHeight = buttonH,
		destructiveGap = destructiveGap,
	}
end

MenuLayout.STAT_HEIGHT = 52
MenuLayout.STAT_MIN = 40
MenuLayout.STAT_GAP = 8
MenuLayout.STAT_LINE = 24 -- (a two-line pill's extra height)
MenuLayout.STAT_TEXT = 31 -- (a detail pill's label size: Pill "sm")

--[[
	pillText(text, labelWidth, size?, minShare?) -> { size, text, lines, extra }
	The pill fit rule: a stat pill's label on one line at >= 70% of its size (`minShare`, default
	0.7: a panel that would rather break a line than shrink it passes more), else broken onto two
	lines (fitText), and then the pill is STAT_LINE taller (`extra`) so they fit at full height.
]]
function MenuLayout.pillText(text: string, labelWidth: number, size: number?, minShare: number?): any
	local s = size or MenuLayout.STAT_TEXT
	local f = MenuLayout.fitText(text, s, math.max(1, labelWidth), MenuLayout.STAT_HEIGHT + MenuLayout.STAT_LINE - 8, minShare or 0.7)
	f.extra = if f.lines == 2 then MenuLayout.STAT_LINE else 0
	return f
end

--[[
	detailStack(height, fit, opts) -> { title, card, stats = { y, h, n }, actions = { y, h } }
	Where DetailPanel draws each part (design px from the panel's top) after detailFit: for tests
	that prove the pills end above the first action at every height.
]]
function MenuLayout.detailStack(height: number, fit: any, opts: any): any
	local o = opts or {}
	local gap = o.gap or 10
	local inner = height - 2 * MenuLayout.DETAIL_PAD - MenuLayout.INSET_EDGE
	local actions = o.actions or 0
	local stackH = actions * fit.buttonHeight + math.max(0, actions - 1) * gap
	if o.destructive then
		stackH += fit.buttonHeight + (if actions > 0 then fit.destructiveGap else 0)
	end
	local statsTop = MenuLayout.DETAIL_TITLE + 4 + fit.card + 10
	local n = fit.statCount or 0
	local statsH = if n > 0 then n * fit.statHeight + (n - 1) * MenuLayout.STAT_GAP else 0
	for i = 1, n do
		statsH += (fit.statExtra or {})[i] or 0
	end
	return {
		card = { y = MenuLayout.DETAIL_TITLE + 4, h = fit.card },
		stats = { y = statsTop, h = statsH, n = n },
		actions = { y = inner - stackH, h = stackH },
	}
end

-- n equal columns across `width` with `gap` between them.
function MenuLayout.equalColumns(width: number, n: number, gap: number, x0: number?): { Column }
	local cols = {}
	if n <= 0 then
		return cols
	end
	local w = math.floor((width - gap * (n - 1)) / n)
	local start = (x0 or 0) + math.floor((width - (w * n + gap * (n - 1))) / 2)
	for i = 1, n do
		cols[i] = { x = start + (i - 1) * (w + gap), w = w }
	end
	return cols
end

-- The span from the first column's left edge to the last one's right edge.
function MenuLayout.span(cols: { Column }): Column
	if #cols == 0 then
		return { x = 0, w = 0 }
	end
	local first, last = cols[1], cols[#cols]
	return { x = first.x, w = last.x + last.w - first.x }
end

--------------------------------------------------------------------------------
-- Before -> after columns (MENUS M1: pill 31% of the window, chevron gutter 15%)
--------------------------------------------------------------------------------

--[[
	compare(width, rowCount, opts?) -> {
	  left, right: Column (the two pill columns), gutter: Column (the chevrons),
	  columns = { left, right } (hand it to ActionBar.columns),
	  titleH, pillH, gap, height, rowY(i) -> y of row i's top
	}
]]
function MenuLayout.compare(width: number, rowCount: number, opts: any?): any
	local o = opts or {}
	local pillW = math.floor(width * (o.pillShare or 0.4))
	local gutterW = width - 2 * pillW
	local titleH = o.titleHeight or 52
	local pillH = o.pillHeight or 76
	local gap = o.gap or 18
	local left = { x = 0, w = pillW }
	local right = { x = width - pillW, w = pillW }
	local out: any = {
		left = left,
		right = right,
		gutter = { x = pillW, w = gutterW },
		columns = { left, right },
		titleH = titleH,
		pillH = pillH,
		gap = gap,
		height = titleH + rowCount * pillH + math.max(0, rowCount - 1) * gap,
	}
	function out.rowY(i: number): number
		return titleH + (i - 1) * (pillH + gap)
	end
	return out
end

--------------------------------------------------------------------------------
-- Grid columns (ScrollGrid): where each column of cells lands, for an ActionBar under it
--------------------------------------------------------------------------------

-- innerWidth = the ScrollGrid's width; pad = its padding; scrollbar = preset.scroll.thickness.
-- align "center" (default) | "left".
function MenuLayout.gridColumns(innerWidth: number, cellW: number, gap: number, pad: number, scrollbar: number?, align: string?): { Column }
	local avail = innerWidth - 2 * pad - (scrollbar or 0)
	local count = math.max(1, math.floor((avail + gap) / (cellW + gap)))
	local total = count * cellW + (count - 1) * gap
	local x0 = pad + (if align == "left" then 0 else math.floor((avail - total) / 2))
	local cols = {}
	for i = 1, count do
		cols[i] = { x = x0 + (i - 1) * (cellW + gap), w = cellW }
	end
	return cols
end

-- How wide a cell may be so that `count` columns fill innerWidth exactly (cells that fill
-- their area instead of leaving a ragged right edge).
function MenuLayout.fitCell(innerWidth: number, count: number, gap: number, pad: number, scrollbar: number?): number
	local avail = innerWidth - 2 * pad - (scrollbar or 0)
	return math.floor((avail - (count - 1) * gap) / count)
end

--[[
	Readability floors on a phone (cell names had shrunk to 6-8 screen px). Text draws at
	least MIN_TEXT_PX screen px, a tap target is at least MIN_TAP_PX screen px.
	minText(scale) / minTap(scale) -> the same floors in design px at that UI scale.
	readableColumns(innerWidth, maxCount, gap, pad, scrollbar, scale) -> (count, cellW): the most
	columns (at most maxCount) whose ItemCell (height 1.04 x width, its name 0.16 x height) draws
	its name at the text floor; fewer, bigger cells on a phone, the same count elsewhere.
]]
MenuLayout.MIN_TEXT_PX = 11 -- the phone floors (STYLE.md "Mobile rules")
MenuLayout.MIN_TAP_PX = 36
MenuLayout.CELL_NAME = 0.16 -- (ItemCell: the name's TextSize as a share of the cell height)
function MenuLayout.minText(scale: number): number
	return math.ceil(MenuLayout.MIN_TEXT_PX / scale)
end
function MenuLayout.minTap(scale: number): number
	return math.ceil(MenuLayout.MIN_TAP_PX / scale)
end
-- The room a window title needs beside its header chips (design px): 70% of its estimated width
-- (the fit floor) times TITLE_MARGIN, since World.textWidth runs short on some words and a short
-- title beside a wide chip wrapped mid-word. Window drops its last chips until the title has it.
MenuLayout.TITLE_MARGIN = 1.25
function MenuLayout.titleMin(title: string, titleSize: number): number
	return math.ceil(World.textWidth(title, titleSize) * 0.7 * MenuLayout.TITLE_MARGIN)
end
-- An ItemCell name: one line at >= 85% of `size`, else two lines (fitText) when that is bigger.
function MenuLayout.nameFit(text: string, size: number, maxW: number): any
	return MenuLayout.fitText(text, size, math.max(1, maxW), 2 * size * MenuLayout.LINE_HEIGHT, 0.85)
end
-- The narrowest room an ItemCell of width w leaves its name (both top corners taken).
function MenuLayout.cellNameRoom(w: number): number
	local h = math.floor(w * 1.04)
	local c = math.floor(math.min(w, h) * 0.28)
	return w - 12 - (math.floor(c * 0.7) + 2) - (math.floor(c * 0.75) + 5)
end
-- names (optional): the cells' names; each must fit (MenuLayout.nameFit) at the floor too.
function MenuLayout.readableColumns(innerWidth: number, maxCount: number, gap: number, pad: number, scrollbar: number?, scale: number, names: { string }?): (number, number)
	local need = MenuLayout.minText(scale)
	for n = maxCount, 2, -1 do
		local w = MenuLayout.fitCell(innerWidth, n, gap, pad, scrollbar)
		local size = math.max(16, math.floor(math.floor(w * 1.04) * MenuLayout.CELL_NAME))
		local ok = size >= need
		for _, name in names or {} do
			if ok and MenuLayout.nameFit(name, size, MenuLayout.cellNameRoom(w)).size < need then
				ok = false
			end
		end
		if ok then
			return n, w
		end
	end
	return 2, MenuLayout.fitCell(innerWidth, 2, gap, pad, scrollbar)
end

--[[
	wrapText(text, size, maxW, maxLines) -> { size, text, lines }: words wrapped
	greedily onto at most maxLines lines at `size`; when they still don't fit, the size steps down
	until they do (a level-up card's line on a phone: three lines beat 8 px).
]]
function MenuLayout.wrapText(text: string, size: number, maxW: number, maxLines: number): any
	local words = string.split(text, " ")
	local s = size
	while s > 6 do
		local lines, cur = {}, ""
		local ok = true
		for _, w in words do
			local try = if cur == "" then w else cur .. " " .. w
			if World.textWidth(try, s) <= maxW then
				cur = try
			else
				if cur ~= "" then
					table.insert(lines, cur)
				end
				cur = w
				if World.textWidth(w, s) > maxW then
					ok = false
				end
			end
		end
		if cur ~= "" then
			table.insert(lines, cur)
		end
		if ok and #lines <= maxLines then
			return { size = s, text = table.concat(lines, "\n"), lines = #lines }
		end
		s -= 1
	end
	return { size = s, text = text, lines = 1 }
end

--[[
	Header tabs (Tabs placement "header") that fit between a window's title and its
	close button: a narrow phone window had its first tab under the title.
	headerTabs(windowW, win, title, closeW, count, gap?, minH?) -> (Vector2 tab size, room); minH =
	the tap floor on touch (MenuLayout.minTap), up to the header's height less 12
	win = preset.window tokens, closeW = the close button's width as Window reserves it.
]]
function MenuLayout.headerTabs(windowW: number, win: any, title: string, closeW: number, count: number, gap: number?, minH: number?): (Vector2, number)
	local hdr = win.header
	local g = gap or 8
	local iconSize = math.floor(hdr.height * hdr.iconScale)
	local titleX = if hdr.iconInside then 6 + iconSize + 10 else math.floor(iconSize * 0.72)
	local room = windowW - titleX - math.ceil(World.textWidth(title, hdr.titleSize)) - 16 - (closeW + 16)
	local w = math.min(170, math.floor((room - (count - 1) * g) / count))
	return Vector2.new(w, math.clamp(minH or 60, 60, math.max(60, hdr.height - 12))), room -- (minH: the tap floor on touch)
end

--------------------------------------------------------------------------------
-- Reward calendar (MENUS M4: 3 + 1 columns, the grand day spans both rows)
--------------------------------------------------------------------------------

-- calendar(width, height, n, grand?, gap?) -> { Rect } one per day (index = day).
-- The grand day (default the last) is the right column, 1.3x a card's width, both rows tall.
-- The other days fill two rows left to right.
function MenuLayout.calendar(width: number, height: number, n: number, grand: number?, gap: number?): { Rect }
	local g = gap or 20
	local grandIndex = grand or n
	local others = n - (if grandIndex >= 1 and grandIndex <= n then 1 else 0)
	local cols = math.max(1, math.ceil(others / 2))
	local rows = if others > cols then 2 else 1
	local hasGrand = others < n
	local units = cols + (if hasGrand then 1.3 else 0)
	local cardW = math.floor((width - g * (cols - (if hasGrand then 0 else 1))) / units)
	local cardH = math.floor((height - g * (rows - 1)) / rows)
	local rects = {}
	local k = 0
	for i = 1, n do
		if hasGrand and i == grandIndex then
			local gw = width - cols * (cardW + g)
			rects[i] = { x = width - gw, y = 0, w = gw, h = height }
		else
			local row = k // cols
			local col = k % cols
			rects[i] = { x = col * (cardW + g), y = row * (cardH + g), w = cardW, h = cardH }
			k += 1
		end
	end
	return rects
end

--------------------------------------------------------------------------------
-- Buy ladder (MENUS M6): buttons bow around the wheel
--------------------------------------------------------------------------------

-- x offsets (>= 0) for n stacked rows `step` apart that hug a circle of `radius` whose centre
-- sits level with the ladder's middle, to their left: the middle rows sit furthest right.
function MenuLayout.ladderOffsets(n: number, step: number, radius: number?): { number }
	local out = {}
	local mid = (n + 1) / 2
	local r = radius or 0
	local ys = {}
	local maxY = 0
	for i = 1, n do
		ys[i] = (i - mid) * step
		maxY = math.max(maxY, math.abs(ys[i]))
	end
	for i = 1, n do
		if r <= 0 or r <= maxY then
			out[i] = 0
		else
			out[i] = math.floor(math.sqrt(r * r - ys[i] * ys[i]) - math.sqrt(r * r - maxY * maxY) + 0.5)
		end
	end
	return out
end

--------------------------------------------------------------------------------
-- Spin wheel (MENUS M6): equal slices, angles clockwise from the top, the pointer at 0
--------------------------------------------------------------------------------

function MenuLayout.sliceAngle(n: number): number
	return 360 / math.max(1, n)
end

-- Which slice sits under the pointer when the wheel is turned by `offset` degrees.
function MenuLayout.segmentAt(n: number, offset: number): number
	local len = MenuLayout.sliceAngle(n)
	local a = (-offset) % 360
	return math.clamp(math.floor(a / len) + 1, 1, n)
end

-- The offset that centres slice `index` under the pointer (0 <= result < 360).
function MenuLayout.centreOffset(n: number, index: number): number
	local len = MenuLayout.sliceAngle(n)
	return (-((index - 1) * len + len / 2)) % 360
end

-- A slice label turned to `angle` (its frame's rotation: 0 at the top, clockwise) reads upside
-- down on the wheel's lower half. The extra turn that keeps it upright: 180 there, else 0.
-- (Labels at exactly 90 / 270 read down / up the side and stay as they are.)
function MenuLayout.uprightTurn(angle: number): number
	local a = angle % 360
	return if a > 90 + 1e-3 and a < 270 - 1e-3 then 180 else 0
end

-- The resting offset: the rarest slice (smallest percent) under the pointer (MENUS M6).
function MenuLayout.restOffset(segments: { any }): number
	local best, bestP = 1, math.huge
	for i, s in segments do
		local p = s.percent or math.huge
		if p < bestP then
			best, bestP = i, p
		end
	end
	return MenuLayout.centreOffset(#segments, best)
end

-- The final offset of a spin: at least `turns` full turns past `current`, landing on slice
-- `target` with `jitter` (-1..1, a share of 35% of the slice) so it never stops dead centre.
function MenuLayout.spinTarget(n: number, target: number, current: number, turns: number?, jitter: number?): number
	local len = MenuLayout.sliceAngle(n)
	local want = MenuLayout.centreOffset(n, target) + (jitter or 0) * len * 0.35
	local base = current + (turns or 5) * 360
	local delta = (want - base) % 360
	return base + delta
end

--[[
	paint(n, offset) -> { right = { [i] = { visible, z, rotation } }, left = {...} }
	How the wheel's slices are drawn without images: each half of the wheel is a non-rotated
	clipping frame (ClipsDescendants ignores rotated frames, so the halves never rotate); every
	slice that reaches into a half paints a half-disc (a circle with a hard UIGradient edge,
	rotated to the slice's start) covering [start, start + 180). Painted in order of start within
	the half, each covers the slices before it from its own start on, so the last one painted at
	any angle is the slice that owns it. `lune run check` samples every angle to prove it.
]]
function MenuLayout.paint(n: number, offset: number): any
	local len = MenuLayout.sliceAngle(n)
	local out: any = { right = {}, left = {} }
	for _, half in { { "right", 0 }, { "left", 180 } } do
		local name, h = half[1], half[2]
		local keys = {}
		for i = 1, n do
			local s = ((i - 1) * len + offset) % 360
			local key = (s - h + len) % 360
			-- a slice reaches into [h, h + 180) iff 0 < key < 180 + len
			local visible = key > 1e-6 and key < 180 + len - 1e-6
			keys[i] = { i = i, key = key, visible = visible, rotation = s }
		end
		local order = table.clone(keys)
		table.sort(order, function(a, b)
			return a.key < b.key
		end)
		local entries = {}
		for rank, k in order do
			entries[k.i] = { visible = k.visible, z = rank + 1, rotation = k.rotation }
		end
		out[name] = entries
	end
	return out
end

-- The slice the painter shows at screen angle `angle` (for tests): the highest-z visible slice
-- in that half whose half-disc [rotation, rotation + 180) covers the angle.
function MenuLayout.paintedAt(paint: any, angle: number): number?
	local a = angle % 360
	local half = if a < 180 then paint.right else paint.left
	local best, bestZ = nil, -1
	for i, entry in half do
		if entry.visible then
			local d = (a - entry.rotation) % 360
			if d < 180 and entry.z > bestZ then
				best, bestZ = i, entry.z
			end
		end
	end
	return best
end

return MenuLayout
