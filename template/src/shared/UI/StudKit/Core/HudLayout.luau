--!strict
-- StudKit/Core/HudLayout
-- The default HUD map (docs/STYLE.md "Layout map" + "Mobile rules") as numbers: give it the
-- design canvas (Provider.useScale().design), the safe insets and what the game shows, and
-- it returns every zone's rect in design px. Pure, so games and `lune run check` can test
-- that nothing hits the thumbstick / jump zones or touches a screen edge.
--
--   left      counters stacked above the 2-column nav grid (centre y 53%, touch 45%)
--   bottom    stat line + progress bar + quick-buy row, centred (touch: moved right of the
--             thumbstick zone); `side` squares sit right of the bar on desktop
--   squares   the right-hand squares (bottom at 70%, touch 62%): extra tools on touch
--   right     the right column (game 4): Robux offers stacked at the right edge, then a row of
--             squares under them; on touch at most `offers.maxTouch` offers and a "More" button
--             instead of the squares, all above the right-hand squares and the jump button
--   top       the CTA / pill slot (top centre) and the top-right row
--   window    the menu window size (55% x 66%, phone 90% x 84%)
-- On a phone the space between the topbar and the grid is small: keep the counter rows short
-- (about 120 design px in all, e.g. { 54, 44 }) or the column is pushed down into the
-- thumbstick zone. `lune run check` tests the phone layout with Scale.hitsTouchZones.

local HudLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Insets = { left: number, top: number, right: number, bottom: number }

export type Options = {
	touch: boolean?,
	navCount: number?, -- buttons in the grid (default 4)
	navCols: number?, -- default layout.nav.cols (2)
	navSize: number?, -- default layout.nav.size (108)
	counters: { number }?, -- heights of the counter rows above the grid, top first
	counterGap: number?,
	barHeight: number?, -- default layout.bar.size.Y
	rowHeight: number?, -- default layout.buyRow.height
	statHeight: number?, -- the stat line over the bar (default 64)
	sideCount: number?, -- squares beside the bottom stack (desktop) / in the right column (touch)
	sideSize: number?, -- default 102
	playerListReserve: number?, -- share of the width kept free at the top right (desktop)
	offerCount: number?, -- right column: offers wanted (capped at offers.max / maxTouch)
	rightSquares: number?, -- right column: squares under the offers (desktop; touch gets "More")
	rightTopReserve: number?, -- design px kept free under the top-right row (a game's own widget there)
}

export type Result = {
	nav: { cells: { Rect }, size: number, gap: number, rect: Rect },
	counters: { Rect },
	bottom: { x: number, width: number, stat: Rect, bar: Rect, row: Rect, rect: Rect },
	side: { Rect },
	right: { offers: { Rect }, squares: { Rect }, more: Rect?, rect: Rect? },
	top: { centreX: number, y: number, rightX: number },
	window: Vector2,
	thumb: Rect?,
	jump: Rect?,
}

-- layout = Theme.layout (or theme.layout); scale = the Provider's UIScale (for raw-px zones)
function HudLayout.compute(design: Vector2, safe: Insets, layout: any, scale: number, opts: Options?): Result
	local o: Options = opts or {}
	local touch = o.touch == true
	local L = layout
	local navSize = o.navSize or L.nav.size
	local gap = L.nav.gap
	local cols = o.navCols or L.nav.cols
	local count = o.navCount or 4
	local rows = math.ceil(count / cols)

	-- nav grid
	local gridH = rows * navSize + (rows - 1) * gap
	local gridW = cols * navSize + (cols - 1) * gap
	local centreY = design.Y * (if touch then L.nav.centerYTouch else L.nav.centerY)
	local gridTop = centreY - gridH / 2
	local cells = {}
	for i = 1, count do
		local col, row = (i - 1) % cols, (i - 1) // cols
		table.insert(
			cells,
			{ x = safe.left + col * (navSize + gap), y = gridTop + row * (navSize + gap), w = navSize, h = navSize }
		)
	end

	-- counters above the grid (bottom-up), never into the top inset
	local counters: { Rect } = {}
	local heights = o.counters or { L.counter.height }
	local cgap = o.counterGap or L.counter.gap
	local y = gridTop - gap
	for i = #heights, 1, -1 do
		y -= heights[i]
		counters[i] = { x = safe.left, y = y, w = gridW, h = heights[i] }
		y -= cgap
	end
	local overflow = safe.top - (counters[1] and counters[1].y or safe.top)
	if overflow > 0 then
		-- push the whole column down rather than under the topbar
		for _, r in counters do
			r.y += overflow
		end
		for _, r in cells do
			r.y += overflow
		end
		gridTop += overflow
	end

	-- bottom stack
	local barH = o.barHeight or L.bar.size.Y
	local rowH = o.rowHeight or L.buyRow.height
	local statH = o.statHeight or 64
	local barW = math.min(L.bar.size.X, design.X * (if touch then L.bar.maxWidthTouch else L.bar.maxWidth))
	local stackX = design.X / 2
	if touch then
		stackX = math.max(design.X / 2, design.X * L.thumbZone.width + barW / 2 + 16)
		-- and keep the right end clear of the jump button
		local jump = if math.min(design.X, design.Y) * scale <= (L.smallTouchMax or 500) and L.jumpZoneSmall then L.jumpZoneSmall else L.jumpZone -- (Roblox's own small-controls rule)
		local maxRight = design.X - jump.X / scale - 16
		if stackX + barW / 2 > maxRight then
			barW = math.max(320, 2 * (maxRight - stackX))
		end
	end
	local bottomY = design.Y - safe.bottom
	local row = { x = stackX - barW / 2, y = bottomY - rowH, w = barW, h = rowH }
	local bar = { x = row.x, y = row.y - L.bottomGap - barH, w = barW, h = barH }
	local stat = { x = row.x, y = bar.y - L.bottomGap - statH, w = barW, h = statH }

	-- side squares: beside the stack (desktop), the right column (touch)
	local side: { Rect } = {}
	local sideSize = o.sideSize or 102
	local sideCount = o.sideCount or 0
	-- (touch with a right column: its "More" square takes the rightmost slot of this row)
	local moreSlot = if touch and (o.rightSquares or 0) > 0 then 1 else 0
	if touch then
		local squaresBottom = design.Y * 0.62
		for i = 1, sideCount do
			local slot = i + moreSlot
			table.insert(side, {
				x = design.X - safe.right - slot * sideSize - (slot - 1) * gap,
				y = squaresBottom - sideSize,
				w = sideSize,
				h = sideSize,
			})
		end
	else
		local h = barH + L.bottomGap + rowH
		for i = 1, sideCount do
			table.insert(side, { x = row.x + barW + gap + (i - 1) * (h + gap), y = bar.y, w = h, h = h })
		end
	end

	-- right column: offers (right-aligned), then squares under them (desktop); on touch the
	-- squares collapse into one "More" square at the right end of the right-hand squares' row
	-- (the column itself only has room for the offers between the top-right row and that row)
	local right = { offers = {}, squares = {}, more = nil :: Rect?, rect = nil :: Rect? }
	local offerWanted = o.offerCount or 0
	if offerWanted > 0 or (o.rightSquares or 0) > 0 then
		local R = L.offers
		local n = math.min(offerWanted, if touch then R.maxTouch else R.max)
		local osize = if touch and R.sizeTouch then R.sizeTouch else R.size
		local ow, oh = osize.X, osize.Y
		local ogap = if touch and R.gapTouch then R.gapTouch else (R.gap or (R.step - oh))
		local sq = R.square or navSize
		local sqGap = R.squareGap or 20
		local squaresWanted = if touch then 0 else (o.rightSquares or 0)
		local colRight = design.X - safe.right
		local minTop = safe.top
			+ (if touch and R.topClearTouch then R.topClearTouch else R.topClear or 110)
			+ (o.rightTopReserve or 0)
		local maxBottom = design.Y - safe.bottom
		if touch then
			maxBottom = design.Y * 0.62 - sideSize - gap -- (above the right-hand squares)
			-- (only the offers that fit: the game shows the rest under "More")
			while n > 0 and n * oh + (n - 1) * ogap > maxBottom - minTop do
				n -= 1
			end
		end
		local blockH = n * oh + math.max(0, n - 1) * ogap
		if squaresWanted > 0 then
			blockH += (if n > 0 then R.squareTop or 40 else 0) + sq
		end
		local top = design.Y * (if touch then R.centerYTouch else R.centerY) - blockH / 2
		top = math.max(minTop, math.min(top, maxBottom - blockH))
		local y = top
		for i = 1, n do
			table.insert(right.offers, { x = colRight - ow, y = y, w = ow, h = oh })
			y += oh + (if i < n then ogap else 0)
		end
		if squaresWanted > 0 then
			y += if n > 0 then R.squareTop or 40 else 0
			for i = 1, squaresWanted do
				table.insert(right.squares, {
					x = colRight - i * sq - (i - 1) * sqGap,
					y = y,
					w = sq,
					h = sq,
				})
			end
			y += sq
		end
		if touch and (o.rightSquares or 0) > 0 then
			right.more = {
				x = colRight - sideSize,
				y = design.Y * 0.62 - sideSize,
				w = sideSize,
				h = sideSize,
			}
		end
		local width = math.max(if n > 0 then ow else 0, squaresWanted * sq + math.max(0, squaresWanted - 1) * sqGap)
		right.rect = { x = colRight - width, y = top, w = width, h = y - top }
	end

	local window = if touch and design.Y * scale < 500
		then Vector2.new(design.X * L.window.phoneWidth, design.Y * L.window.phoneHeight)
		else Vector2.new(
			math.clamp(design.X * L.window.width, 760, 1180),
			math.clamp(design.Y * L.window.height, 560, 780)
		)
	if touch and design.Y * scale < 500 then
		window = Vector2.new(math.min(window.X, 1400), window.Y)
	end

	local result: Result = {
		nav = { cells = cells, size = navSize, gap = gap, rect = { x = safe.left, y = gridTop, w = gridW, h = gridH } },
		counters = counters,
		bottom = {
			x = stackX,
			width = barW,
			stat = stat,
			bar = bar,
			row = row,
			rect = { x = row.x, y = stat.y, w = barW, h = bottomY - stat.y },
		},
		side = side,
		right = right,
		top = {
			centreX = design.X / 2,
			y = safe.top - L.edge.top + L.cta.y,
			rightX = design.X - safe.right - (if touch then 0 else design.X * (o.playerListReserve or 0)),
		},
		window = window,
	}
	if touch then
		local jump = if math.min(design.X, design.Y) * scale <= (L.smallTouchMax or 500) and L.jumpZoneSmall then L.jumpZoneSmall else L.jumpZone -- (Roblox's own small-controls rule)
		result.thumb = {
			x = 0,
			y = design.Y * L.thumbZone.fromY,
			w = design.X * L.thumbZone.width,
			h = design.Y * (1 - L.thumbZone.fromY),
		}
		result.jump =
			{ x = design.X - jump.X / scale, y = design.Y - jump.Y / scale, w = jump.X / scale, h = jump.Y / scale }
	end
	return result
end

-- Do two rects overlap (touching edges don't count)?
function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- Every rect the HUD map uses (for checks): nav cells, counters, the bottom stack, squares.
function HudLayout.rects(result: Result): { Rect }
	local out = {}
	for _, r in result.nav.cells do
		table.insert(out, r)
	end
	for _, r in result.counters do
		table.insert(out, r)
	end
	table.insert(out, result.bottom.rect)
	for _, r in result.side do
		table.insert(out, r)
	end
	if result.right then
		for _, r in result.right.offers do
			table.insert(out, r)
		end
		for _, r in result.right.squares do
			table.insert(out, r)
		end
		if result.right.more then
			table.insert(out, result.right.more)
		end
	end
	return out
end

-- UDim2 helpers so components can place things straight from a rect.
function HudLayout.position(r: Rect): UDim2
	return UDim2.fromOffset(r.x, r.y)
end
function HudLayout.size(r: Rect): UDim2
	return UDim2.fromOffset(r.w, r.h)
end

return HudLayout
