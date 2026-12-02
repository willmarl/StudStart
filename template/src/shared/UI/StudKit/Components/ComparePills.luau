-- StudKit/Components/ComparePills
-- Before -> after as two aligned columns of pills joined by big chevrons (docs/MENUS.md 1.5,
-- M1, 4.3): the column titles once at the top ("Rebirth 3" / "Rebirth 4"), one row per stat,
-- each value its own pill coloured by its stat with the stat's icon behind it. Show only what
-- improves; say what is lost in the window's one `line`. Replaces CompareRow for compare screens
-- (keep CompareRow for dense lists).
-- The column grid is Core/MenuLayout.compare(width, #rows): hand its `columns` to an ActionBar of
-- the same width so the action row lines up with the pills (MENUS M1 "Grid").
-- `ready` pulses the chevrons; a new `tierKey` pops the "after" pills in (0.6 -> 1, Back Out).
-- `maxed` shows one centred column (the current values under maxTitle) and no chevrons.
-- `wave` makes the "after" column (what you are upgrading towards) gently alive: a slow wave runs
-- down it (each pill swells 3% in turn on its own UIScale, so nothing moves) and a shine sweeps
-- each pill as the wave passes. Static under reduced motion.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Chevron = require(script.Parent.Parent.Primitives.Chevron)
local Pill = require(script.Parent.Pill)

local e = React.createElement

local function PopIn(props: any)
	local ref = Motion.usePopIn(0.6, props.delay)
	return e("Frame", {
		Position = props.Position,
		Size = props.Size,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex,
	}, {
		Scale = e("UIScale", { ref = ref }),
		Item = props.item,
	})
end

-- The "after" column's wave (all rows share one clock, so the swell travels down the column).
local WAVE_PERIOD = 2.6 -- s per pass
local WAVE_STAGGER = 0.18 -- s between rows
local WAVE_SWELL = 0.03 -- peak extra scale
local WAVE_SHARE = 0.4 -- the share of a pass a pill spends swelling

local function Wave(props: any)
	local scale, setScale = React.useBinding(1)
	local sweep, setSweep = React.useState(0)
	local last = React.useRef(nil :: number?)
	local on = props.enabled ~= false and not Motion.reduced()
	Motion.useFrame(function(_, now)
		local t = (now - props.delay) / WAVE_PERIOD
		local cycle = math.floor(t)
		local p = t - cycle
		setScale(if p < WAVE_SHARE then 1 + WAVE_SWELL * math.sin(p / WAVE_SHARE * math.pi) else 1)
		if last.current ~= nil and cycle ~= last.current then
			setSweep(cycle)
		end
		last.current = cycle
	end, on)
	-- (centre-anchored so it swells about its middle; the scale is published like a Pressable's,
	-- so the pill's fitted label swells with it)
	return e("Frame", {
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = scale }),
		Item = e(Provider.PressScaleContext.Provider, { value = scale }, props.render(sweep)),
	})
end

--[[
	props:
	  before, after   { title } column titles ("Rebirth 3", "Rebirth 4")
	  rows            { { icon, before, after, variant, afterIcon? } } one per stat that improves
	  width           the grid's width in design px (default 660; pills 40% each, the gutter 20%)
	  pillHeight      default 76; gap between rows default 18
	  TextSize        one label size for every pill (default: the largest, up to 40, that fits all)
	  titleStyle      column title text style (default "white")
	  ready           pulse the chevrons (the action is available)
	  tierKey         change it after a successful upgrade: the "after" pills pop in
	  maxed           one centred column: the current values under `maxTitle` (default "MAX")
	  wave            the "after" column breathes: a slow swell + shine runs down it (subtle;
	                  static under reduced motion). For the tier you are upgrading towards
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function ComparePills(props: any)
	local theme = Provider.useTheme()
	local width = props.width or 660
	local rows = props.rows or {}
	local grid = MenuLayout.compare(width, #rows, { pillHeight = props.pillHeight, gap = props.gap })
	-- one label size for every pill (siblings never differ): the largest that fits the longest
	-- label beside its icon (mixed-case Montserrat Heavy averages about 0.5 x TextSize per
	-- character; `fit` still guards the rest)
	local textSize = props.TextSize or 40
	if not props.TextSize then
		local iconRoom = math.floor(grid.pillH * 1.05 * 0.75)
		for _, row in rows do
			for _, label in { row.before or "", row.after or "" } do
				local room = grid.left.w - (if row.icon or row.afterIcon then iconRoom else 8) - 8
				textSize = math.min(textSize, math.floor(room / math.max(1, #label * 0.5)))
			end
		end
		textSize = math.max(28, textSize)
	end
	local titleSize = math.min(44, grid.titleH - 6)
	local titleStyle = props.titleStyle or "white"
	local children: any = {}

	local function title(name: string, text: string?, col: any, style: string?)
		children[name] = e(StrokedText, {
			Text = text or "",
			TextSize = titleSize,
			style = style or titleStyle,
			Position = UDim2.fromOffset(col.x, 0),
			Size = UDim2.fromOffset(col.w, grid.titleH - 4),
			fit = true,
			ZIndex = 3,
		})
	end

	if props.maxed then
		local col = { x = math.floor((width - grid.left.w) / 2), w = grid.left.w }
		title("MaxTitle", props.maxTitle or "MAX", col, "gold")
		for i, row in rows do
			children["Max" .. i] = e(Pill, {
				text = row.before,
				icon = row.icon,
				variant = row.variant,
				TextSize = textSize,
				Size = UDim2.fromOffset(col.w, grid.pillH),
				Position = UDim2.fromOffset(col.x, grid.rowY(i)),
				ZIndex = 2,
			})
		end
	else
		title("BeforeTitle", props.before and props.before.title, grid.left)
		title("AfterTitle", props.after and props.after.title, grid.right)
		local chevronH = math.floor(grid.pillH * 0.95)
		for i, row in rows do
			local y = grid.rowY(i)
			children["Before" .. i] = e(Pill, {
				text = row.before,
				icon = row.icon,
				variant = row.variant,
				TextSize = textSize,
				Size = UDim2.fromOffset(grid.left.w, grid.pillH),
				Position = UDim2.fromOffset(grid.left.x, y),
				ZIndex = 2,
			})
			children["Chevron" .. i] = e(Chevron, {
				size = chevronH,
				pulse = props.ready == true,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(grid.gutter.x + grid.gutter.w / 2, y + grid.pillH / 2),
				ZIndex = 4,
			})
			children["After" .. i .. "_" .. tostring(props.tierKey or 0)] = e(PopIn, {
				delay = (i - 1) * theme.motion.stagger,
				Position = UDim2.fromOffset(grid.right.x, y),
				Size = UDim2.fromOffset(grid.right.w, grid.pillH),
				ZIndex = 2,
				item = if props.wave
					then e(Wave, {
						delay = (i - 1) * WAVE_STAGGER,
						render = function(sweep: number)
							return e(Pill, {
								text = row.after,
								icon = row.afterIcon or row.icon,
								variant = row.variant,
								TextSize = textSize,
								Size = UDim2.fromScale(1, 1),
								shine = "hover",
								shineTrigger = sweep,
							})
						end,
					})
					else e(Pill, {
						text = row.after,
						icon = row.afterIcon or row.icon,
						variant = row.variant,
						TextSize = textSize,
						Size = UDim2.fromScale(1, 1),
					}),
			})
		end
	end

	return e("Frame", {
		Size = UDim2.fromOffset(width, grid.height),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return ComparePills
