-- StudKit/Blocks/HudShell
-- A block (docs/BLOCKS.md): the default HUD frame as one ready-made screen. Give it one data table
-- per slot; every slot you leave nil runs on dummy data (Foo / Bar / Baz), so the shell draws
-- the moment it is mounted and a game swaps the dummies for its own tables one by one.
--
--   counters   top left, over the nav (STYLE's currency slot): CurrencyCounter rows
--   nav        the left grid, 2 columns: CORE menus only (shop, inventory, upgrades, pets...);
--              desktop up to 6 (2 x 3), more -> 5 + "More"; touch 2 x 2 (3 + "More" past 4)
--   liveOps    the top-right row first: labelled bare icons with a red "!" (Daily, Spin!, an
--              event, free rewards). Live-ops never go in the nav (docs/MENUS.md 1.22)
--   toggles    then small square icon toggles (music, a camera mode): off = slashed
--   gear       then the gear, last (the rightmost square): opens the game's SettingsMenu
--
-- Sizes are the reference HUD's corner: toggles and gear 66, bare live-ops icons 84,
-- gap 12. On touch every corner button is at least the tap floor (MenuLayout.minTap: 36 screen
-- px; 75 design px on a Galaxy A06).
--
-- Roblox's top bar (the top 58 raw px): Roblox's own buttons sit at its LEFT end only, up to
-- `Provider.useScale().topbarLeft` (TOPBAR_LEFT_FALLBACK raw px when it is unknown). The rest of
-- the band is free, so the top-right row sits IN the band, `layout.edge.top` from the top, as
-- long as its left end stays TOPBAR_GAP right of Roblox's buttons; otherwise it drops below the
-- band (safe.top). Counters stay below the band (safe.top), except on a short phone where the
-- left column (counters + grid) can't clear the thumbstick zone: there the counters move into
-- the band, stacked right of Roblox's buttons (or, when that meets the top-right row, beside the
-- grid's top), and the grid moves up.
--
-- No hotkeys on any of these (docs/MENUS.md 1.20): no keyCode / keybind is ever passed.
-- Draw it with `e(HudShell.Block, props)`. HudShell.layout(sc, theme, data) is pure (design px): the checks test it, a game can read it
-- to place its own widgets (toasts under the row, a pill beside the grid).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Theme = require(script.Parent.Parent.Core.Theme)
local HudLayout = require(script.Parent.Parent.Core.HudLayout)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local HudButton = require(script.Parent.Parent.Components.HudButton)
local IconButton = require(script.Parent.Parent.Components.IconButton)
local CurrencyCounter = require(script.Parent.Parent.Components.CurrencyCounter)

local e = React.createElement

local HudShell = {}

export type Rect = { x: number, y: number, w: number, h: number }

HudShell.TOGGLE = 66 -- design px: a square toggle and the gear
HudShell.LIVE = 84 -- design px: a bare, labelled live-ops icon
HudShell.GAP = 12 -- design px between two corner buttons
HudShell.LABEL_DROP = 10 -- how far a bare icon's label hangs under its box
HudShell.TOPBAR_LEFT_FALLBACK = 260 -- raw px: where Roblox's top-left buttons end when unknown
HudShell.TOPBAR_GAP = 24 -- design px kept between Roblox's buttons and anything in the band
-- room over a live-op's "!" badge (IconButton: 0.32 x the size, centred 2 px in from the corner):
-- the in-band row drops this much so the badge never touches the screen's top edge
HudShell.BADGE_ROOM = math.ceil(0.32 * HudShell.LIVE / 2) - 2
HudShell.COUNTER_TOUCH = { 54, 44 } -- touch counter rows (HudLayout: keep the column short)
HudShell.COUNTER_BAR_W = 200 -- a counter's width when it moves into the band (touch)
HudShell.NAV_MAX = 6 -- desktop: 2 x 3
HudShell.NAV_MAX_TOUCH = 4 -- touch: 2 x 2

local noop = function() end

-- The dummy data: what every nil slot draws.
HudShell.DUMMY = {
	counters = {
		{ id = "foo", icon = "coin", value = 1200, style = "gold" },
		{ id = "bar", icon = "gem", value = 34, style = "cash" },
	},
	nav = {
		{ id = "foo", label = "Foo", icon = "shop", variant = "gold", badge = "!" },
		{ id = "bar", label = "Bar", icon = "inventory", variant = "cyan" },
		{ id = "baz", label = "Baz", icon = "pets", variant = "pink" },
		{ id = "qux", label = "Qux", icon = "rebirth", variant = "green" },
	},
	liveOps = {
		{ id = "foo", label = "Foo", icon = "daily", badge = true },
		{ id = "bar", label = "Bar!", icon = "spin", badge = true },
		{ id = "baz", label = "Baz", icon = "gift" },
	},
	toggles = {
		{ id = "foo", icon = "music", on = true, tooltip = "Foo" },
	},
	gear = { tooltip = "Settings" },
}

-- A slot: nil -> the dummy; false -> empty; a list -> its entries that aren't `hidden`.
local function list(value: any, dummy: { any }): { any }
	if value == false then
		return {}
	end
	local src = if value == nil then dummy else value
	local out = {}
	for _, item in src do
		if not item.hidden then
			table.insert(out, item)
		end
	end
	return out
end

-- The data a shell draws (dummies filled in, hidden slots and entries dropped).
function HudShell.resolve(props: any): any
	local p = props or {}
	local hidden = p.hidden or {}
	local gear = if p.gear == nil then HudShell.DUMMY.gear elseif p.gear == false then nil elseif p.gear == true then {} else p.gear
	if type(gear) == "table" and gear.hidden then
		gear = nil -- (like any entry: hidden = true leaves it out)
	end
	local top = not hidden.topRight
	return {
		counters = if hidden.counters then {} else list(p.counters, HudShell.DUMMY.counters),
		nav = if hidden.nav then {} else list(p.nav, HudShell.DUMMY.nav),
		liveOps = if top and not hidden.liveOps then list(p.liveOps, HudShell.DUMMY.liveOps) else {},
		toggles = if top then list(p.toggles, HudShell.DUMMY.toggles) else {},
		gear = if top then gear else nil,
		dummy = {
			counters = p.counters == nil,
			nav = p.nav == nil,
			liveOps = p.liveOps == nil,
			toggles = p.toggles == nil,
			gear = p.gear == nil,
		},
	}
end

-- Where Roblox's top-left buttons end (design px).
function HudShell.topbarLeft(sc: any): number
	local left = sc and sc.topbarLeft
	if left == nil or left <= 0 then
		return HudShell.TOPBAR_LEFT_FALLBACK / ((sc and sc.scale) or 1)
	end
	return left
end

-- The corner button sizes on this screen: (toggle / gear, live-ops), design px.
function HudShell.sizes(scale: number, touch: boolean): (number, number)
	if not touch then
		return HudShell.TOGGLE, HudShell.LIVE
	end
	local tap = MenuLayout.minTap(scale)
	return math.max(HudShell.TOGGLE, tap), math.max(HudShell.LIVE, tap)
end

--[[
	The top-right row (design px), laid out right to left: the gear at the right edge, then the
	toggles, then the live-ops. Returns { gear: Rect?, toggles: { Rect } (data order, left to
	right), liveOps: { Rect } (data order), row: Rect (with the labels' drop), inBar: boolean }.
	opts: { layout = Theme.layout, topbarLeft = design px }
]]
function HudShell.topRight(design: Vector2, safe: any, scale: number, touch: boolean, nLive: number, nToggles: number, hasGear: boolean, opts: any?): any
	local o = opts or {}
	local L = o.layout or Theme.layout
	local sq, live = HudShell.sizes(scale, touch)
	local gap = HudShell.GAP
	local right = design.X - safe.right
	local function place(y: number)
		local x = right
		local out = { toggles = {}, liveOps = {}, gear = nil :: Rect? }
		if hasGear then
			x -= sq
			out.gear = { x = x, y = y, w = sq, h = sq }
			x -= gap
		end
		for i = nToggles, 1, -1 do
			x -= sq
			out.toggles[i] = { x = x, y = y, w = sq, h = sq }
			x -= gap
		end
		for i = nLive, 1, -1 do
			x -= live
			out.liveOps[i] = { x = x, y = y, w = live, h = live }
			x -= gap
		end
		local left = x + gap
		local h = if nLive > 0 then live + HudShell.LABEL_DROP else sq
		if nLive > 0 or nToggles > 0 or hasGear then
			out.row = { x = left, y = y, w = right - left, h = h }
		else
			out.row = { x = right, y = y, w = 0, h = 0 }
		end
		return out
	end
	local inBar = place(L.edge.top + (if nLive > 0 then HudShell.BADGE_ROOM else 0))
	local barLeft = o.topbarLeft or (HudShell.TOPBAR_LEFT_FALLBACK / scale)
	if inBar.row.w == 0 or inBar.row.x >= barLeft + HudShell.TOPBAR_GAP then
		inBar.inBar = true
		return inBar
	end
	local below = place(safe.top)
	below.inBar = false
	return below
end

local function shift(rects: { Rect }, dy: number)
	for _, r in rects do
		r.y += dy
	end
end

--[[
	Every slot's rects (design px). sc = Provider.useScale() (design, safe, scale, touch,
	topbarLeft); data = HudShell.resolve(props) (or anything with the same counts).
	Returns {
	  counters = { Rect }, countersInBar = boolean, countersAt = "column" | "bar" | "beside",
	  nav = { cells = { Rect }, rect = Rect?, slots = { number | "more" } (what each cell shows,
	          page 1), perPage = number, pages = number },
	  liveOps, toggles, gear, row, rowInBar (HudShell.topRight),
	  tap = the tap floor (design px), thumb = Rect? (touch: where a walking thumb goes,
	  layout.thumbZone), fits = boolean (nothing overlaps, everything on screen)
	}
]]
function HudShell.layout(sc: any, theme: any, data: any): any
	local L = (theme and theme.layout) or Theme.layout
	local design: Vector2 = sc.design
	local safe = sc.safe
	local scale = sc.scale or 1
	local touch = sc.touch == true
	local nNav = #(data.nav or {})
	local nCounters = #(data.counters or {})
	local cap = if touch then HudShell.NAV_MAX_TOUCH else HudShell.NAV_MAX
	local paged = nNav > cap
	local perPage = if paged then cap - 1 else nNav
	local cells = if paged then cap else nNav
	local barLeft = HudShell.topbarLeft(sc)

	local heights = {}
	for i = 1, nCounters do
		table.insert(heights, if touch then (HudShell.COUNTER_TOUCH[i] or HudShell.COUNTER_TOUCH[#HudShell.COUNTER_TOUCH]) else L.counter.height)
	end
	local function compute(hs)
		return HudLayout.compute(design, safe, L, scale, { touch = touch, navCount = math.max(cells, 1), counters = hs })
	end
	local hud = compute(heights)
	local counters = hud.counters
	local navCells = if cells > 0 then hud.nav.cells else {}
	local navRect = if cells > 0 then hud.nav.rect else nil
	local countersInBar = false
	local countersAt = "column" -- "column" (over the grid) | "bar" (in the band) | "beside" (right of the grid)
	local thumb: Rect? = nil
	local tr = HudShell.topRight(design, safe, scale, touch, #(data.liveOps or {}), #(data.toggles or {}), data.gear ~= nil, { layout = L, topbarLeft = barLeft })
	if touch then
		local thumbTop = design.Y * L.thumbZone.fromY
		thumb = { x = 0, y = thumbTop, w = design.X * L.thumbZone.width, h = design.Y - thumbTop }
		local limit = thumbTop - (L.touchGap or 16)
		local function bottom(): number
			if navRect then
				return navRect.y + navRect.h
			end
			local last = counters[#counters]
			return if last then last.y + last.h else 0
		end
		local over = bottom() - limit
		if over > 0 then
			local top = if counters[1] then counters[1].y elseif navRect then navRect.y else safe.top
			local room = top - safe.top
			if over <= room then
				-- the whole column moves up, still under the band
				shift(counters, -over)
				shift(navCells, -over)
				if navRect then
					navRect.y -= over
				end
			elseif nCounters > 0 then
				-- a short phone: the counters move into the band, right of Roblox's buttons
				hud = compute({})
				navCells = if cells > 0 then hud.nav.cells else {}
				navRect = if cells > 0 then hud.nav.rect else nil
				-- stacked, right of Roblox's buttons; beside the grid's top when that meets the row
				countersInBar = true
				countersAt = "bar"
				counters = {}
				local x = math.max(safe.left, barLeft + HudShell.TOPBAR_GAP)
				local y = L.edge.top
				for i = 1, nCounters do
					local h = HudShell.COUNTER_TOUCH[i] or HudShell.COUNTER_TOUCH[#HudShell.COUNTER_TOUCH]
					table.insert(counters, { x = x, y = y, w = HudShell.COUNTER_BAR_W, h = h })
					y += h + L.counter.gap
				end
				local clash = false
				for _, r in counters do
					if tr.row.w > 0 and HudLayout.overlaps(r, { x = tr.row.x - HudShell.GAP, y = tr.row.y, w = tr.row.w + HudShell.GAP, h = tr.row.h }) then
						clash = true
					end
				end
				if clash then
					countersInBar = false
					countersAt = "beside"
				end
				if navRect then
					local o2 = navRect.y + navRect.h - limit
					if o2 > 0 then
						local up = math.min(o2, navRect.y - safe.top)
						shift(navCells, -up)
						navRect.y -= up
					end
				end
				if countersAt == "beside" then
					local bx = if navRect then navRect.x + navRect.w + HudShell.GAP + 2 else safe.left
					local by = if navRect then navRect.y else safe.top
					for _, r in counters do
						r.x, r.y = bx, by
						by += r.h + L.counter.gap
					end
				end
			end
		end
	end

	local slots = {}
	for i = 1, cells do
		slots[i] = if paged and i == cells then "more" else i
	end

	local result = {
		counters = counters,
		countersInBar = countersInBar,
		countersAt = countersAt,
		nav = { cells = navCells, rect = navRect, slots = slots, perPage = perPage, pages = if paged then math.ceil(nNav / perPage) else 1 },
		liveOps = tr.liveOps,
		toggles = tr.toggles,
		gear = tr.gear,
		row = tr.row,
		rowInBar = tr.inBar,
		tap = MenuLayout.minTap(scale),
		thumb = thumb,
	}
	result.fits = HudShell.fits(result, sc)
	return result
end

-- Every rect a shell draws (for checks): counters, nav cells, the corner buttons.
function HudShell.rects(l: any): { Rect }
	local out = {}
	for _, group in { l.counters, l.nav.cells, l.liveOps, l.toggles } do
		for _, r in group do
			table.insert(out, r)
		end
	end
	if l.gear then
		table.insert(out, l.gear)
	end
	return out
end

-- Nothing overlaps, everything is on screen (8 px off the edges), off the thumb zone (touch),
-- and the band's left end stays Roblox's.
function HudShell.fits(l: any, sc: any): boolean
	local rects = HudShell.rects(l)
	local design = sc.design
	local barLeft = HudShell.topbarLeft(sc)
	local band = (Theme.layout.topbarReserve or 58) / (sc.scale or 1)
	for i, a in rects do
		if a.x < 8 or a.y < 8 or a.x + a.w > design.X - 8 or a.y + a.h > design.Y - 8 then
			return false
		end
		if a.y < band and a.x < barLeft + HudShell.TOPBAR_GAP - 0.01 then
			return false -- (on Roblox's own buttons)
		end
		if l.thumb and HudLayout.overlaps(a, l.thumb) then
			return false
		end
		for j = i + 1, #rects do
			if HudLayout.overlaps(a, rects[j]) then
				return false
			end
		end
	end
	return true
end

local function badgeOf(b: any): any?
	if b == nil or b == false then
		return nil
	end
	if b == true then
		return { kind = "dot", text = "!" }
	end
	if type(b) == "table" then
		return b
	end
	return { kind = "dot", text = tostring(b) }
end
HudShell.badgeOf = badgeOf

local function at(r: Rect): UDim2
	return UDim2.fromOffset(r.x, r.y)
end

--[[
	props: counters, nav, liveOps, toggles, gear (false = none), hidden = { nav, topRight,
	counters, liveOps }, ZIndex. Entries:
	  counters { id, icon, value, style?, format?, onPlus? }
	  nav      { id, label, icon, variant, badge? ("!" / true / a number / Badge props), onActivated }
	           (Badge props with `attention = false`, e.g. a progress "47%": shown on the button, but
	           not counted for the More button's "!" when the entry is on another page)
	  liveOps  { id, label, icon, badge?, tooltip?, onActivated }
	  toggles  { id, icon, on, label?, tooltip?, tooltipText?, onActivated }
	  gear     { icon? ("settings"), tooltip? ("Settings"), onActivated }
	Any entry with `hidden = true` is left out (a trailer shot, a locked feature).
]]
function HudShell.Block(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local data = HudShell.resolve(props)
	local page, setPage = React.useState(1)
	local flips, setFlips = React.useState({} :: { [string]: boolean }) -- (the dummy toggles flip locally)
	local l = HudShell.layout(sc, theme, data)
	local children: any = {}

	for i, r in l.counters do
		local c = data.counters[i]
		children["Counter" .. (c.id or i)] = e(CurrencyCounter, {
			value = c.value,
			icon = c.icon,
			style = c.style,
			format = c.format,
			prefix = c.prefix,
			height = r.h,
			onPlus = c.onPlus,
			wholeTap = if c.onPlus and sc.touch then true else nil,
			Position = at(r),
			ZIndex = props.ZIndex,
		})
	end

	local p = math.clamp(page, 1, l.nav.pages)
	for i, r in l.nav.cells do
		local slot = l.nav.slots[i]
		if slot == "more" then
			local hiddenBadge = false
			for k, item in data.nav do
				local shownHere = k > (p - 1) * l.nav.perPage and k <= p * l.nav.perPage
				-- (a badge marked `attention = false`, like a progress "47%", is information, not a
				-- call to come back: it doesn't light More's "!")
				local b = item.badge
				if not shownHere and b and not (type(b) == "table" and b.attention == false) then
					hiddenBadge = true
				end
			end
			children["#NavMore"] = e(HudButton, {
				label = "More",
				icon = "plus",
				variant = "dark",
				size = r.w,
				badge = if hiddenBadge then badgeOf(true) else nil,
				Position = at(r),
				ZIndex = props.ZIndex,
				onActivated = function()
					setPage(p % l.nav.pages + 1)
				end,
			})
		else
			local item = data.nav[(p - 1) * l.nav.perPage + slot]
			if item then
				children["Nav" .. (item.id or i)] = e(HudButton, {
					label = item.label,
					icon = item.icon,
					variant = item.variant,
					size = r.w,
					badge = badgeOf(item.badge),
					Position = at(r),
					ZIndex = props.ZIndex,
					onActivated = item.onActivated or noop,
				})
			end
		end
	end

	for i, r in l.liveOps do
		local item = data.liveOps[i]
		children["Live" .. (item.id or i)] = e(IconButton, {
			icon = item.icon,
			bare = true,
			label = item.label,
			size = r.w,
			badge = badgeOf(item.badge),
			tooltip = item.tooltip,
			Position = at(r),
			ZIndex = props.ZIndex,
			onActivated = item.onActivated or noop,
		})
	end
	for i, r in l.toggles do
		local item = data.toggles[i]
		local key = item.id or tostring(i)
		local on = item.on
		if data.dummy.toggles and flips[key] ~= nil then
			on = flips[key]
		end
		children["Toggle" .. key] = e(IconButton, {
			icon = item.icon,
			on = on,
			label = item.label,
			size = r.w,
			tooltip = item.tooltip,
			tooltipText = item.tooltipText,
			tooltipWidth = item.tooltipWidth,
			Position = at(r),
			ZIndex = props.ZIndex,
			onActivated = if data.dummy.toggles
				then function()
					local nextFlips = table.clone(flips)
					nextFlips[key] = not (on ~= false)
					setFlips(nextFlips)
				end
				else (item.onActivated or noop),
		})
	end
	if l.gear then
		local g = data.gear
		children.Gear = e(IconButton, {
			icon = g.icon or "settings",
			size = l.gear.w,
			tooltip = g.tooltip or "Settings",
			Position = at(l.gear),
			ZIndex = props.ZIndex,
			onActivated = g.onActivated or noop,
		})
	end

	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
	}, children)
end

-- The component: `e(HudShell.Block, props)` (a block module is a table: React-lua takes only
-- a function as a function component, and the helpers above live on the table).

return HudShell
