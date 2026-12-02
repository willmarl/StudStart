-- StudKit/Blocks/SettingsMenu
-- A ready-made screen (a "block", docs/BLOCKS.md): the Settings window. One full-width row per
-- setting, each in its own colour (the palette cycles: purple, blue, red-orange, gold...), with a
-- big icon on the left, a bold title over a one-line subtitle, and the control on the right:
--   kind "toggle" (default)  the kit Toggle: an ON / OFF slide switch (green "ON", grey "OFF")
--   kind "choice"            a segmented row of Buttons (the chosen one green with a check)
--   kind "action"            one Button ("Reset", "Redeem")
-- With no `rows` it draws SettingsMenu.DUMMY (Foo / Bar / Baz) and keeps their state itself, so
-- the block runs as it is; a game passes its rows and owns the state (controlled).
-- The control never takes more than 55% of the row, and the title keeps TEXT_MIN px: a choice
-- with too many options first drops the chosen check, then shrinks its labels (never under 70%
-- or the phone floor), and when that still doesn't fit it moves to a second line under the text
-- (that row is taller). Segments are as wide as the widest label, so the chosen label is never
-- smaller than its neighbours. A control whose colours clash with the row's hue (a green ON
-- track on a green row, an info button on a blue one) sits on a dark well, so it always reads.
-- Phones: every control is at least the 36 px tap floor (MenuLayout.minTap), no text under the
-- 11 px floor (MenuLayout.minText); the window is placed by Window (MenuLayout.windowRect, clear
-- of the thumbstick and jump zones) and the rows scroll when they don't fit (about 4 on a small
-- phone). Desktop shows 5 rows without scrolling. No hotkeys (docs/MENUS.md 1.20).
--
--   e(SettingsMenu.Block, { onClose = close, rows = {
--   	{ id = "music", icon = "music", title = "Music", sub = "The background tracks", on = music, onChange = setMusic },
--   	{ id = "q", kind = "choice", title = "Quality", sub = "Graphics", icon = "star",
--   	  options = { { id = "low", label = "Low" }, { id = "high", label = "High" } }, value = q, onChange = setQ },
--   	{ id = "r", kind = "action", title = "Reset", sub = "Start over", icon = "lock",
--   	  action = { text = "Reset", variant = "danger", onActivated = reset } },
--   } })

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Theme = require(script.Parent.Parent.Core.Theme)
local World = require(script.Parent.Parent.Core.World)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Window = require(script.Parent.Parent.Components.Window)
local Toggle = require(script.Parent.Parent.Components.Toggle)
local Button = require(script.Parent.Parent.Components.Button)
local ScrollGrid = require(script.Parent.Parent.Components.ScrollGrid)

local e = React.createElement

local SettingsMenu = {}

-- One hue per row, in this order (neighbours never share one).
SettingsMenu.PALETTE = { "purple", "blue", "orange", "gold", "green", "pink", "cyan", "magenta" }

-- What the block shows with no data.
SettingsMenu.DUMMY = {
	{ id = "foo", icon = "star", title = "Foo", sub = "Fizzes the foo", on = true },
	{ id = "bar", icon = "music", title = "Bar", sub = "Bars the bar", on = false },
	{
		id = "baz",
		kind = "choice",
		icon = "settings",
		title = "Baz",
		sub = "Bazzes the baz",
		options = { { id = "low", label = "Low" }, { id = "high", label = "High" } },
		value = "low",
	},
}

-- Geometry tokens (design px at 1080).
SettingsMenu.ROW_MIN = 112 -- a row's height floor (big icon, two lines)
SettingsMenu.GAP = 10 -- between rows
SettingsMenu.LIST_PAD = 8 -- the scroll's inner padding (room for the hover pop)
SettingsMenu.TITLE = 45 -- Theme.textSize.lg
SettingsMenu.SUB = 28 -- Theme.textSize.sm
SettingsMenu.CONTROL_H = 64 -- the switch / segments / button height (desktop)
SettingsMenu.EDGE = 16 -- the row's inner margin (icon left, control right)
SettingsMenu.CTRL_SHARE = 0.55 -- the most of a row's width its control may take
SettingsMenu.TEXT_MIN = 260 -- the title / subtitle column never gets narrower than this
SettingsMenu.SEG_GAP = 8 -- between two segments of a choice
SettingsMenu.STACK_GAP = 12 -- a second-line control: its gap to the row's bottom edge
SettingsMenu.WELL_PAD = 8 -- the dark well round a clashing control

-- A unique key per row (an id, else its place: "#3"), for React and the dummy state.
function SettingsMenu.keyOf(i: number, row: any?): string
	return if row and row.id ~= nil then tostring(row.id) else "#" .. i
end

--[[
	hueFor(i, row, prev?, nextHue?) -> the row's hue: its own `hue`, else the palette's i-th,
	skipping `prev` (the row above's hue) and `nextHue` (the row below's own hue), so neighbours
	never share a hue. SettingsMenu.hues(rows) does it for a whole list.
]]
function SettingsMenu.hueFor(i: number, row: any?, prev: any?, nextHue: any?): any
	if row and row.hue then
		return row.hue
	end
	local p = SettingsMenu.PALETTE
	for k = 0, #p - 1 do
		local h = p[(i - 1 + k) % #p + 1]
		if h ~= prev and h ~= nextHue then
			return h
		end
	end
	return p[(i - 1) % #p + 1]
end

function SettingsMenu.hues(rows: { any }): { any }
	local out = {}
	for i, row in rows do
		local nextRow = rows[i + 1]
		out[i] = SettingsMenu.hueFor(i, row, out[i - 1], nextRow and nextRow.hue)
	end
	return out
end

-- A Color3's hue (degrees), saturation and value.
local function hsv(c: Color3): (number, number, number)
	local r, g, b = c.R, c.G, c.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then
			h = 60 * (((g - b) / d) % 6)
		elseif mx == g then
			h = 60 * ((b - r) / d + 2)
		else
			h = 60 * ((r - g) / d + 4)
		end
	end
	return h, if mx > 0 then d / mx else 0, mx
end

--[[
	clashes(theme, hue, variant) -> true when a control in `variant` would melt into a row of
	`hue`: two saturated colours less than 40 degrees apart (success on green / lime, info on blue
	/ cyan, danger on red / orange / pink), or two greys of about the same value.
]]
function SettingsMenu.clashes(theme: any, hue: any, variant: any): boolean
	local a, b = Theme.baseOf(theme, hue), Theme.baseOf(theme, variant)
	if not a or not b then
		return false
	end
	local ha, sa, va = hsv(a)
	local hb, sb, vb = hsv(b)
	if sa < 0.3 or sb < 0.3 then
		return sa < 0.3 and sb < 0.3 and math.abs(va - vb) < 0.3
	end
	local dh = math.abs(ha - hb) % 360
	return math.min(dh, 360 - dh) < 40
end

-- Every colour a row's control can show (both states of a switch, every segment).
function SettingsMenu.variantsOf(row: any): { any }
	local kind = row.kind or "toggle"
	if kind == "action" then
		return { (row.action and row.action.variant) or "info" }
	end
	return { "success", "neutral" }
end

-- Does this row's control need the dark well (any of its colours clashes with the row)?
function SettingsMenu.needsWell(theme: any, hue: any, row: any): boolean
	for _, v in SettingsMenu.variantsOf(row) do
		if SettingsMenu.clashes(theme, hue, v) then
			return true
		end
	end
	return false
end

--[[
	metrics(sc) -> { tap, title, sub, rowH, toggle (Vector2), segment, action, minText } (design px)
	On touch the controls grow to the tap floor and the text to the text floor (a fitted label may
	shrink to 70%, so its size is at least minText / 0.7). `minText` is the raw floor (0 on desktop).
]]
function SettingsMenu.metrics(sc: any): any
	local touch = sc and sc.touch
	local scale = (sc and sc.scale) or 1
	local tap = SettingsMenu.CONTROL_H
	local minText, floor = 0, 0
	if touch then
		tap = math.max(tap, MenuLayout.minTap(scale))
		floor = MenuLayout.minText(scale)
		minText = math.ceil(floor / 0.7)
	end
	local title = math.max(SettingsMenu.TITLE, minText)
	local sub = math.max(SettingsMenu.SUB, minText)
	local textH = math.ceil((title + sub) * MenuLayout.LINE_HEIGHT) + 6
	local rowH = math.max(SettingsMenu.ROW_MIN, tap + 2 * SettingsMenu.WELL_PAD + 12, textH + 20)
	return {
		tap = tap,
		title = title,
		sub = sub,
		rowH = rowH,
		toggle = Vector2.new(math.floor(tap * 2.34 + 0.5), tap),
		segment = math.max(96, tap),
		action = math.max(200, math.floor(tap * 3)),
		minText = floor,
	}
end

-- Where the title starts (after the big icon), for a row whose top line is `rowH` tall.
function SettingsMenu.textX(rowH: number): number
	return SettingsMenu.EDGE + math.floor(rowH * 0.78) + 16
end

-- The widest an inline control may be in a row `rowW` wide (55%, and the title keeps TEXT_MIN).
function SettingsMenu.ctrlMax(rowW: number, m: any): number
	local share = math.floor(rowW * SettingsMenu.CTRL_SHARE)
	local room = rowW - SettingsMenu.textX(m.rowH) - 2 * SettingsMenu.EDGE - SettingsMenu.TEXT_MIN
	return math.max(m.tap, math.min(share, room))
end

-- A label's estimated drawn width (World.textWidth, +10%: the estimate runs short on some words).
local function labelW(text: string, size: number): number
	return World.textWidth(text, size) * 1.1
end
SettingsMenu.labelW = labelW

local ICON_ROOM = 68 -- Button: its icon (0.58 of the md height) + the label's side room
local TEXT_ROOM = 20 -- Button: the label's side room without an icon

-- The button label size for a control this tall (the kit's md label, capped to 60% of it).
local function buttonText(theme: any, m: any): number
	local ls = (theme.preset and theme.preset.labelScale) or 1
	return math.min(math.floor(38 * ls), math.floor(m.tap * 0.6))
end

local function labelsOf(row: any): { string }
	local out = {}
	for _, opt in row.options or {} do
		local o = if type(opt) == "table" then opt else { id = opt, label = tostring(opt) }
		table.insert(out, tostring(o.label or o.id))
	end
	return out
end

--[[
	choicePlan(labels, m, theme, maxW, allowLines?) -> { segW, textSize, check, width, height, lines, fits }
	Every segment the same width and label size: at full size with the chosen check, else without
	the check, else the labels shrink until the row fits (never under 70% of full or the phone
	floor). Still too wide: the floor size, wrapped onto several lines when `allowLines` (a
	stacked control), else `fits` = false.
]]
function SettingsMenu.choicePlan(labels: { string }, m: any, theme: any, maxW: number, allowLines: boolean?): any
	local ts0 = buttonText(theme, m)
	local tsMin = math.max(math.ceil(ts0 * 0.7), m.minText or 0)
	local n = math.max(1, #labels)
	local gaps = (n - 1) * SettingsMenu.SEG_GAP
	local function widest(ts: number): number
		local w = 0
		for _, l in labels do
			w = math.max(w, labelW(l, ts))
		end
		return w
	end
	for _, check in { true, false } do
		local segW = math.max(m.segment, math.ceil(widest(ts0) + (if check then ICON_ROOM else TEXT_ROOM) + 8))
		local w = n * segW + gaps
		if w <= maxW then
			return { segW = segW, textSize = ts0, check = check, width = w, height = m.tap, lines = 1, fits = true }
		end
	end
	local segW = math.floor((maxW - gaps) / n)
	local ts = math.min(ts0, math.floor((segW - TEXT_ROOM - 8) / math.max(widest(1), 0.01)))
	if ts >= tsMin and segW >= m.segment then
		return {
			segW = segW,
			textSize = ts,
			check = false,
			width = n * segW + gaps,
			height = m.tap,
			lines = 1,
			fits = true,
		}
	end
	-- still too wide: at the floor size, as many segments per line as fit (lines only when allowed)
	segW = math.max(m.segment, math.ceil(widest(tsMin) + TEXT_ROOM + 8))
	segW = math.min(segW, maxW)
	local perLine = math.max(1, math.min(n, math.floor((maxW + SettingsMenu.SEG_GAP) / (segW + SettingsMenu.SEG_GAP))))
	local lines = math.ceil(n / perLine)
	return {
		segW = segW,
		textSize = tsMin,
		check = false,
		width = perLine * segW + (perLine - 1) * SettingsMenu.SEG_GAP,
		height = lines * m.tap + (lines - 1) * SettingsMenu.SEG_GAP,
		lines = lines,
		perLine = perLine,
		fits = allowLines == true or lines == 1,
	}
end

-- actionPlan(action, m, theme, maxW) -> { w, textSize, fits }
function SettingsMenu.actionPlan(a: any, m: any, theme: any, maxW: number): any
	local ts = buttonText(theme, m)
	local natural = math.ceil(labelW(tostring(a.text or "Go"), ts) + (if a.icon then ICON_ROOM else TEXT_ROOM) + 8)
	local w = math.max(m.action, natural)
	return { w = math.min(w, maxW), textSize = ts, fits = w <= maxW }
end

--[[
	rowPlan(row, hue, m, theme, rowW) -> { height, stacked, well, ctrlW, ctrlH, choice?, action? }
	Inline when the control fits ctrlMax; else on a second line under the text (stacked: the
	row grows by the control's height), as wide as the row (a long choice wraps onto more lines).
]]
function SettingsMenu.rowPlan(row: any, hue: any, m: any, theme: any, rowW: number): any
	local kind = row.kind or "toggle"
	local well = SettingsMenu.needsWell(theme, hue, row)
	local wellPad = if well then 2 * SettingsMenu.WELL_PAD else 0
	local inlineMax = SettingsMenu.ctrlMax(rowW, m) - wellPad
	local fullMax = rowW - 2 * SettingsMenu.EDGE - wellPad
	local plan: any = { stacked = false, well = well, ctrlH = m.tap }
	if kind == "choice" then
		local labels = labelsOf(row)
		local c = SettingsMenu.choicePlan(labels, m, theme, inlineMax)
		if not c.fits then
			c = SettingsMenu.choicePlan(labels, m, theme, fullMax, true)
			plan.stacked = true
		end
		plan.choice = c
		plan.ctrlW = c.width
		plan.ctrlH = c.height
	elseif kind == "action" then
		local a = SettingsMenu.actionPlan(row.action or {}, m, theme, inlineMax)
		if not a.fits then
			a = SettingsMenu.actionPlan(row.action or {}, m, theme, fullMax)
			plan.stacked = true
		end
		plan.action = a
		plan.ctrlW = a.w
	else
		plan.ctrlW = m.toggle.X
	end
	plan.height = if plan.stacked then m.rowH + plan.ctrlH + wellPad + SettingsMenu.STACK_GAP else m.rowH
	return plan
end

--[[
	layout(sc, theme, rows, size?) -> { size, rowH, rowW, gap, pad, scroll, visibleRows, main,
	metrics, hues, plans, heights }
	`rows` is the rows table (or a count: that many toggle rows). The window: the class's width
	(default "M"), as tall as the rows need, at most the class height (desktop: up to the L class:
	5 rows fit), placed like Window places it (touch: MenuLayout.windowRect, clear of the
	controls). A Vector2 `size` is used as given (then placed the same way).
]]
function SettingsMenu.layout(sc: any, theme: any, rowsOrN: any, size: any?): any
	local rows: { any }
	if type(rowsOrN) == "number" then
		rows = {}
		for i = 1, rowsOrN do
			rows[i] = { id = "#" .. i }
		end
	else
		rows = rowsOrN or SettingsMenu.DUMMY
	end
	local n = #rows
	local L = theme.layout
	local win = theme.preset.window
	local m = SettingsMenu.metrics(sc)
	local gap, pad = SettingsMenu.GAP, SettingsMenu.LIST_PAD
	local hues = SettingsMenu.hues(rows)
	local thickness = theme.preset.scroll.thickness

	local function plansFor(rowW: number): ({ any }, number)
		local plans, total = {}, 0
		for i, row in rows do
			plans[i] = SettingsMenu.rowPlan(row, hues[i], m, theme, rowW)
			total += plans[i].height
		end
		return plans, 2 * pad + total + math.max(0, n - 1) * gap
	end
	local function rowWOf(windowSize: Vector2): number
		local main = MenuLayout.windowRegions(windowSize, win, {}).main
		return math.floor(main.w - 2 * pad - thickness)
	end

	local base: Vector2
	local maxH: number
	if typeof(size) == "Vector2" then
		base, maxH = size, size.Y
	else
		local cls = size or "M"
		base = MenuLayout.windowRect(L, cls, sc).size
		maxH = base.Y
		if not sc.touch then
			maxH = math.max(maxH, MenuLayout.windowSize(L.window, "L", sc.device, sc.design).Y)
		end
	end
	local chrome = win.header.height + 2 * win.padding
	local plans, listH = plansFor(rowWOf(base))
	local placed = base
	for _ = 1, 2 do
		local wantH = if typeof(size) == "Vector2" then size.Y else math.min(maxH, chrome + listH)
		placed = MenuLayout.windowRect(L, Vector2.new(base.X, wantH), sc).size
		local before = listH
		plans, listH = plansFor(rowWOf(placed))
		if listH == before then
			break
		end
	end
	local main = MenuLayout.windowRegions(placed, win, {}).main
	local fits = listH <= main.h + 0.5
	local heights, visible, used = {}, 0, 2 * pad
	for i, p in plans do
		heights[i] = p.height
		used += p.height + (if i > 1 then gap else 0)
		if used <= main.h + 0.5 then
			visible = i
		end
	end
	return {
		size = placed,
		rowH = m.rowH,
		rowW = rowWOf(placed),
		gap = gap,
		pad = pad,
		scroll = not fits,
		visibleRows = if fits then n else math.max(1, math.min(n, visible)),
		main = main,
		metrics = m,
		hues = hues,
		plans = plans,
		heights = heights,
	}
end

-- The control on a row's right.
local function control(row: any, plan: any, m: any, set: (any) -> ()): any
	local kind = row.kind or "toggle"
	local busy = row.disabled == true or row.busy == true
	if kind == "choice" then
		local c = plan.choice
		local kids: any = {
			Layout = if c.lines > 1
				then e("UIGridLayout", {
					CellSize = UDim2.fromOffset(c.segW, m.tap),
					CellPadding = UDim2.fromOffset(SettingsMenu.SEG_GAP, SettingsMenu.SEG_GAP),
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Right,
					SortOrder = Enum.SortOrder.LayoutOrder,
				})
				else e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Right,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, SettingsMenu.SEG_GAP),
				}),
		}
		for i, opt in row.options or {} do
			local o = if type(opt) == "table" then opt else { id = opt, label = tostring(opt) }
			local chosen = o.id == row.value
			kids["O" .. i] = e(Button, {
				LayoutOrder = i,
				text = tostring(o.label or o.id),
				icon = if chosen and c.check then "check" else nil,
				variant = if chosen then "success" else "neutral",
				selected = chosen,
				disabled = busy,
				textSize = c.textSize, -- (one size for every segment: the chosen one never smaller)
				fitText = true,
				Size = UDim2.fromOffset(c.segW, m.tap),
				onActivated = function()
					if not chosen then
						set(o.id)
					end
				end,
			})
		end
		return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(c.width, c.height) }, kids)
	elseif kind == "action" then
		local a = row.action or {}
		return e(Button, {
			text = a.text or "Go",
			variant = a.variant or "info",
			icon = a.icon,
			disabled = busy or a.disabled,
			textSize = plan.action.textSize,
			fitText = true,
			Size = UDim2.fromOffset(plan.action.w, m.tap),
			onActivated = a.onActivated,
		})
	end
	return e(Toggle, {
		on = row.on == true,
		size = m.toggle,
		disabled = busy,
		onChange = set,
	})
end

-- One coloured setting row. props: row, hue, plan, width, metrics, set(value), LayoutOrder
local function Row(props: any)
	local theme = Provider.useTheme()
	local glass = theme.preset.recipe == "glass"
	local card = theme.preset.card
	local m = props.metrics
	local plan = props.plan
	local w, h = props.width, plan.height
	local top = m.rowH -- (the icon / text line; a stacked control sits under it)
	local edge = SettingsMenu.EDGE
	local iconSize = math.floor(top * 0.78)
	local textX = SettingsMenu.textX(top)
	local wellPad = if plan.well then SettingsMenu.WELL_PAD else 0
	local boxW, boxH = plan.ctrlW + 2 * wellPad, plan.ctrlH + 2 * wellPad
	local textW = if plan.stacked then w - textX - edge else w - textX - boxW - 2 * edge
	local titleH = math.ceil(m.title * MenuLayout.LINE_HEIGHT)
	local subH = math.ceil(m.sub * MenuLayout.LINE_HEIGHT)
	local hasSub = props.row.sub ~= nil and props.row.sub ~= ""
	local blockH = titleH + (if hasSub then subH + 6 else 0)
	local y0 = math.floor((top - blockH) / 2)
	local face: any = {
		Title = e(StrokedText, {
			Text = props.row.title or "",
			TextSize = m.title,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(textX, y0),
			Size = UDim2.fromOffset(textW, titleH),
			fit = true,
			ZIndex = 4,
		}),
		Sub = if hasSub
			then e(StrokedText, {
				Text = props.row.sub,
				TextSize = m.sub,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(textX, y0 + titleH + 6),
				Size = UDim2.fromOffset(textW, subH),
				fit = true,
				ZIndex = 4,
			})
			else nil,
		Icon = if props.row.icon
			then e(Icon, {
				image = props.row.icon,
				size = iconSize,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(edge, math.floor(top / 2)),
				ZIndex = 3,
			})
			else nil,
	}
	local ctrl = control(props.row, plan, m, props.set)
	local box: any = {
		Control = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(wellPad, wellPad),
			Size = UDim2.fromOffset(plan.ctrlW, plan.ctrlH),
			ZIndex = 9,
		}, { Control = ctrl }),
	}
	if plan.well then
		-- a dark well under a control that would melt into the row's colour
		box.Well = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 8,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, if glass then 6 else math.floor(boxH * 0.3)) }),
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(w, h),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
	}, {
		Slab = e(Surface, {
			variant = props.hue,
			flat = true,
			size = "lg",
			outline = card.outline + 1,
			rim = card.rim,
			radius = card.radius + 2,
			outlineColor = if glass then card.outlineNeutral else nil,
			studs = theme.preset.studs.coarseTile,
			sheen = glass,
			Size = UDim2.fromScale(1, 1),
		}, face),
		ControlBox = e("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = if plan.stacked then Vector2.new(1, 1) else Vector2.new(1, 0.5),
			Position = if plan.stacked
				then UDim2.new(1, -edge, 1, -SettingsMenu.STACK_GAP)
				else UDim2.new(1, -edge, 0.5, 0),
			Size = UDim2.fromOffset(boxW, boxH),
			ZIndex = 8,
		}, box),
	})
end

--[[
	props:
	  rows          { { id, icon, title, sub, hue?, kind? ("toggle" | "choice" | "action"),
	                    on, onChange(on)            -- toggle
	                    options, value, onChange(id) -- choice: options { { id, label } } or { "A", "B" }
	                    action = { text, variant? ("info"), icon?, onActivated }  -- action
	                    disabled?, busy? } }        nil -> SettingsMenu.DUMMY (the block keeps its state)
	  title         default "Settings"; icon default "settings"; headerVariant default "cyan"
	  size          a window class (default "M": its width, as tall as the rows need) or a Vector2
	  visible, onClose, Position, AnchorPoint, ZIndex   (Window's)
]]
local function Block(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local localState, setLocal = React.useState({} :: { [string]: any })
	local dummy = props.rows == nil
	local rows: { any } = props.rows or SettingsMenu.DUMMY
	local shown = {}
	for i, row in rows do
		local key = SettingsMenu.keyOf(i, row)
		local r = row
		if dummy and localState[key] ~= nil then
			r = table.clone(row)
			if (row.kind or "toggle") == "toggle" then
				r.on = localState[key]
			else
				r.value = localState[key]
			end
		end
		shown[i] = r
	end
	local lay = SettingsMenu.layout(sc, theme, shown, props.size)
	local items = {}
	for i, row in shown do
		local key = SettingsMenu.keyOf(i, row)
		table.insert(
			items,
			e(Row, {
				key = key,
				row = row,
				hue = lay.hues[i],
				plan = lay.plans[i],
				width = lay.rowW,
				metrics = lay.metrics,
				LayoutOrder = i,
				set = function(value: any)
					if dummy then
						setLocal(function(prev)
							local nextState = table.clone(prev)
							nextState[key] = value
							return nextState
						end)
					end
					if row.onChange then
						row.onChange(value)
					end
				end,
			})
		)
	end
	return e(Window, {
		title = props.title or "Settings",
		icon = props.icon or "settings",
		headerVariant = props.headerVariant or "cyan",
		size = lay.size,
		visible = props.visible,
		onClose = props.onClose,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ZIndex = props.ZIndex,
	}, {
		List = e(ScrollGrid, {
			list = true,
			gap = lay.gap,
			padding = lay.pad,
			popIn = false,
			items = items,
			Size = UDim2.fromScale(1, 1),
		}),
	})
end

-- The block itself: e(SettingsMenu.Block, props). (React-lua needs a function as the element type,
-- so the module is a table: the block, its tokens, DUMMY and the pure geometry the checks test.)
SettingsMenu.Block = Block
return SettingsMenu
