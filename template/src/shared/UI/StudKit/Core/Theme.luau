--!strict
-- StudKit/Core/Theme
-- Tokens + the two presets ("Toy" = game 4 style, default; "Glass" = game 3 style) + resolution.
-- Pure: no services, no React. A game overrides it through StudKit/GameTheme.luau.
-- Source of truth for every number here: docs/STYLE.md.

local Color = require(script.Parent.Color)

local Theme = {}

local hex = Color3.fromHex

--------------------------------------------------------------------------------
-- Shared tokens (identical in both presets)
--------------------------------------------------------------------------------

-- One base colour per semantic role. Every other shade is derived (Color.deriveToy / deriveGlass).
Theme.baseColors = {
	success = hex("#7FFD4A"), -- buy with currency, claim, equip, confirm, yes
	cta = hex("#C3FC01"), -- the ONE big call to action on a screen
	danger = hex("#FF2437"), -- delete, unequip, kill, no
	close = hex("#FF3C6D"), -- close X only
	info = hex("#2BBEFF"), -- secondary, navigation, info
	currency = hex("#FDC42F"), -- in-game currency prices, gold
	premium = hex("#D423FA"), -- Robux, premium
	gift = hex("#08F2CF"), -- gift to a friend
	neutral = hex("#D6D6D6"), -- locked, neutral, back
	dark = hex("#5A5D6B"), -- tool buttons, quiet secondary
}

-- Category hues for nav buttons, headers and rows. Neighbours must never share a hue.
Theme.hues = {
	red = hex("#FF2437"),
	pink = hex("#FD285D"),
	orange = hex("#FF6715"),
	gold = hex("#FFBD2D"),
	lime = hex("#8AFF00"),
	green = hex("#3BF24A"),
	aqua = hex("#08F2CF"),
	cyan = hex("#2FCCFF"),
	blue = hex("#1E90FF"),
	purple = hex("#9D2BFF"),
	magenta = hex("#D427FD"),
	grey = hex("#9B9A9B"),
}

-- One rarity ladder, used everywhere (cards, odds rows, rarity words, setting chips).
Theme.rarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Prismatic" }
Theme.rarity = {
	Common = { base = hex("#A9B1BC") },
	Uncommon = { base = hex("#5BEA2A") },
	Rare = { base = hex("#22B8FF") },
	Epic = { base = hex("#B347FF") },
	Legendary = { base = hex("#FFC21A") },
	Mythic = { base = hex("#FF3D6E") },
	Secret = { base = hex("#2B2C35"), special = "chrome" },
	Prismatic = { base = hex("#C06BFF"), special = "rainbow" },
}

-- Gradient text styles: vertical stops + dark tinted stroke.
Theme.textStyles = {
	white = { stops = { hex("#FFFFFF") }, stroke = nil },
	gold = { stops = { hex("#FEC600"), hex("#FFA600"), hex("#FF8400") }, stroke = hex("#2D0100") },
	lime = { stops = { hex("#C6FF00"), hex("#5FFF00") }, stroke = hex("#0A2A00") },
	cash = { stops = { hex("#9BF440"), hex("#69E72D") }, stroke = hex("#053701") },
	hype = { stops = { hex("#FF6A6C"), hex("#E12B34") }, stroke = hex("#170607") },
	orange = { stops = { hex("#FFC400"), hex("#FF8E00") }, stroke = hex("#190D00") },
	pink = { stops = { hex("#FF4D94"), hex("#FF035C") }, stroke = hex("#2B0010") },
	purple = { stops = { hex("#E36BFF"), hex("#C600FF") }, stroke = hex("#1C0028") },
	silver = { stops = { hex("#EBECF0"), hex("#B5B6BA") }, stroke = hex("#121212") },
	error = { stops = { hex("#FF5C5C") }, stroke = hex("#46080C") },
	warning = { stops = { hex("#FFA200") }, stroke = hex("#000000") },
	success = { stops = { hex("#39E50C") }, stroke = hex("#002500") },
	info = { stops = { hex("#FFFFFF") }, stroke = hex("#005A87") },
	grey = { stops = { hex("#9A9A9A") }, stroke = hex("#000000") },
}

Theme.space = { xxs = 4, xs = 8, sm = 12, md = 16, lg = 20, xl = 24, xxl = 32, xxxl = 48 }

-- TextSize at the 1080-tall design canvas (cap height ~ 0.70 x TextSize).
Theme.textSize = {
	xs = 21, -- card names, badges
	sm = 28, -- captions, timers, small labels
	md = 38, -- buttons, prices, row subtitles
	lg = 45, -- window title, row title
	xl = 51, -- section label
	hero = 64, -- HUD stats, popups, counters
	key = 75, -- keybind letters
}

-- Back -> front.
Theme.z = {
	world = 0,
	hud = 10,
	popup = 20,
	backdrop = 30,
	window = 40,
	toast = 50,
	tooltip = 55,
	fx = 60,
	-- the Provider's top layer (tooltips; Provider.useLayer): over everything in its ScreenGui
	layer = 1000,
}

-- Default HUD zones (1920x1080 design canvas; see STYLE.md "Layout map").
Theme.layout = {
	canvasHeight = 1080,
	edge = { side = 18, top = 12, bottom = 18 },
	topbarReserve = 58, -- raw px, never scaled: Roblox's own buttons
	nav = { size = 108, gap = 14, cols = 2, maxRows = 3, centerY = 0.53, centerYTouch = 0.45 },
	counter = { height = 66, topY = 0.30, gap = 6 },
	-- the right column (game 4, raw x 1.08): offers 240 x 72 with a 30 gap, the squares 40 under
	-- them, the whole block centred at 52% (touch: 2 smaller offers at 36%; the squares become "More")
	offers = {
		size = Vector2.new(240, 72),
		step = 102,
		gap = 30,
		centerY = 0.52,
		centerYTouch = 0.36,
		max = 3,
		maxTouch = 2,
		sizeTouch = Vector2.new(204, 54),
		gapTouch = 18, -- (room for the next offer's price over its corner)
		topClearTouch = 100,
		squareTop = 40,
		squareGap = 20,
		moreHeight = 56,
		topClear = 110, -- below the top-right row of bare corner buttons
	},
	cta = { size = Vector2.new(400, 88), secondary = Vector2.new(210, 64), y = 12, sizeTouch = Vector2.new(300, 72) },
	statusY = 110,
	announceY = 0.13,
	bar = { size = Vector2.new(740, 64), maxWidth = 0.36, maxWidthTouch = 0.46 },
	buyRow = { height = 66, gap = 14 },
	bottomGap = 14, -- (game 4: 13 raw between the Level bar and the quick-buy row)
	window = {
		width = 0.55,
		height = 0.66,
		centerY = 0.48,
		phoneWidth = 0.9,
		phoneHeight = 0.84,
		-- size classes (docs/MENUS.md 1.14): pick one, then scale the content up to fill it.
		-- On a phone every class but Dialog becomes phoneWidth x phoneHeight (Core/MenuLayout).
		classes = {
			S = Vector2.new(720, 620), -- free rewards, quick buy, gift
			M = Vector2.new(850, 630), -- rebirth, pets, shop
			L = Vector2.new(1015, 770), -- long lists (titles)
			Wide = Vector2.new(920, 510), -- daily rewards
			Dialog = Vector2.new(620, 420), -- confirm, stacked over its parent
			Panel = Vector2.new(860, 440), -- frameless world panels (crate odds)
		},
	},
	touch = { navMin = 52, closeMin = 48, scaleFloor = 52 / 108 },
	thumbZone = { width = 0.40, fromY = 0.60 }, -- bottom-left: where a thumb walks (HUD while moving)
	-- the touch controls AT REST, measured in Studio's Device Simulator (raw px from the
	-- viewport's corners, a 12 px margin included): what a window, its action row or a panel must
	-- never sit under (Scale.touchZones). "Small" = the viewport's short side <= smallTouchMax
	-- (Roblox's own rule: a 70 px jump button and a 74 px stick there, 120 / 148 px above it).
	thumbRest = Vector2.new(120, 110), -- the stick's resting ring: x 29-103, 19-93 up from the bottom
	thumbRestLarge = Vector2.new(220, 200), -- tablets: x 58-206, 38-186 up
	jumpZone = Vector2.new(180, 220), -- bottom-right on touch, large screens (raw px; 120 px button at W-170, H-210)
	jumpZoneSmall = Vector2.new(110, 110), -- bottom-right on phones (raw px; 70 px button at W-95, H-90)
	smallTouchMax = 500,
	touchGap = 16, -- design px between a zone and what avoids it
}

-- Motion tokens (seconds). Motion.luau turns these into tweens.
Theme.motion = {
	hoverIn = 0.12,
	hoverOut = 0.10,
	press = 0.06,
	release = 0.14,
	openIn = 0.22,
	openFrom = 0.85,
	closeOut = 0.14,
	closeTo = 0.9,
	stagger = 0.03,
	shine = { duration = 0.55, periodMin = 4, periodMax = 6, angle = 20, peak = 0.55 },
	headerShine = { duration = 0.9, period = 7 },
	galaxy = { panSeconds = 8, rotateSeconds = 90, breatheSeconds = 6, breathe = 0.04 },
	rollUp = 0.5,
	rollPulse = 1.12,
	badgePulse = { period = 1.2, scale = 1.08, wobble = 3 },
	rainbowCycle = 6,
	progress = 0.35,
	toast = { info = 1.5, error = 1.8, levelUp = 1.6, fadeOut = 0.3 },
	popup = { rise = 50, life = 1.1 },
}

--------------------------------------------------------------------------------
-- Presets
--------------------------------------------------------------------------------

export type Metrics = { outline: number, lip: number, rim: number, radius: number }

Theme.presets = {}

Theme.presets.Toy = {
	name = "Toy",
	recipe = "toy",
	font = "rbxasset://fonts/families/Montserrat.json",
	fontWeight = "Heavy",
	-- per size: outline, extra bottom lip, inner rim, corner radius (design px at 1080).
	-- Measured on the game 4 HUD (docs/parity.md): nav tiles and quick-buy buttons have a 3 px
	-- outline (2 dark + 1 anti-aliased), a 2-3 px pale rim and 5 px under the face.
	metrics = {
		xs = { outline = 2, lip = 2, rim = 2, radius = 10 },
		sm = { outline = 3, lip = 2, rim = 2, radius = 14 },
		md = { outline = 3, lip = 2, rim = 3, radius = 16 },
		lg = { outline = 3, lip = 3, rim = 3, radius = 20 },
		xl = { outline = 4, lip = 4, rim = 3, radius = 23 },
	},
	card = { outline = 2, rim = 2, radius = 15, outlineNeutral = hex("#000000") },
	neutralOutline = hex("#000000"),
	text = {
		stroke = hex("#000000"),
		titleStroke = hex("#000000"),
		width = 3, -- labels from TextSize `bigFrom` up get at least this (game 4: 3 px on HUD labels)
		bigFrom = 22,
		smallWidth = 2,
		-- grows with big text (~0.08 x TextSize: 3 px at TextSize 22-40, 5 at 64 on a 1080p
		-- screen); strokes keep their screen px when the HUD scales down (strokeKeep)
		ratio = 0.08,
		drop = 2,
		dropRatio = 0.06,
	},
	minStroke = 2, -- screen px: no outline or text stroke renders thinner, at any UI scale
	-- strokes (outlines, rims, text strokes) don't shrink below their 1080 width when the UI scales
	-- down: game 4's are fixed pixels (the same 3 px in a 1000 px and a 890 px tall window)
	strokeKeep = 1,
	strokeKeepTouch = 0.75, -- (touch: a phone's ~0.5 scale would make 3 px strokes heavy on small labels)
	studs = { image = "studToy", tile = 24, bodyTile = 28, onColor = 0.86, onWhite = 0.9, coarseTile = 34 },
	sheen = false, -- no static diagonal bands
	shineAll = true, -- shine sweep on every pressable (staggered, rare)
	hoverScale = 1.06,
	cardHoverScale = 1.06,
	labelScale = 1, -- button label TextSize multiplier (Toy cap ~37% of the button height)
	selectedOutline = hex("#FFFFFF"),
	window = {
		style = "studded",
		body = hex("#FFFFFF"),
		bodyTransparency = 0,
		bodyOutline = hex("#000000"),
		bodyOutlineWidth = 3,
		bodyLip = 2,
		bodyRim = hex("#CACACA"),
		bodyRimWidth = 3,
		bodyRadius = 15,
		inset = hex("#A6A6A6"),
		header = {
			height = 93,
			radius = 19,
			outline = hex("#000000"),
			outlineWidth = 3,
			rimWidth = 3,
			lip = 0,
			overhang = 15, -- header sticks out past the body on both sides
			iconScale = 0.8,
			iconInside = true,
			iconRotation = -12,
			titleSize = 43,
			titleStroke = hex("#000000"),
		},
		close = Vector2.new(60, 65),
		padding = 18,
		ink = "light", -- content on the body is drawn for a light surface
	},
	track = {
		top = hex("#F7F7F7"),
		mid = hex("#D8D8D8"),
		bottom = hex("#BDBDBD"),
		rim = hex("#D3D3D3"),
		outline = hex("#000000"),
	},
	tooltip = {
		fill = hex("#000000"),
		fillTransparency = 0.1,
		ring = hex("#FFFFFF"),
		ringWidth = 3,
		outline = hex("#191919"),
		radius = 10,
	},
	scroll = { thickness = 8, color = hex("#7F7F7F"), transparency = 0.2 },
}

Theme.presets.Glass = {
	name = "Glass",
	recipe = "glass",
	font = "rbxasset://fonts/families/Montserrat.json",
	fontWeight = "Heavy",
	metrics = {
		xs = { outline = 3, lip = 3, rim = 2, radius = 4 },
		sm = { outline = 3, lip = 4, rim = 3, radius = 5 },
		md = { outline = 4, lip = 5, rim = 4, radius = 6 },
		lg = { outline = 5, lip = 6, rim = 4, radius = 7 },
		xl = { outline = 5, lip = 7, rim = 4, radius = 8 },
	},
	card = { outline = 5, rim = 3, radius = 6, outlineNeutral = hex("#0C0C10") },
	neutralOutline = hex("#16181C"),
	minStroke = 2, -- screen px floor for outlines and text strokes
	strokeKeep = 1,
	strokeKeepTouch = 0.75,
	text = {
		stroke = hex("#121212"),
		titleStroke = hex("#0F1133"),
		width = nil,
		smallWidth = 2,
		ratio = 0.077, -- 0.11 x cap height, cap ~ 0.7 x TextSize
		drop = nil,
		dropRatio = 0.063, -- 0.09 x cap height
	},
	studs = { image = "studGlass", tile = 20, bodyTile = 20, onColor = 0.84, onWhite = 0.9, coarseTile = 43 },
	sheen = true, -- static diagonal sheen bands on slabs
	shineAll = false, -- sweep only on CTA / premium
	hoverScale = 1.10,
	cardHoverScale = 1.12,
	labelScale = 1.2, -- game 3 labels are bigger: cap ~45% of the button height
	selectedOutline = hex("#FFFFFF"),
	window = {
		style = "glass",
		body = hex("#000000"),
		bodyTransparency = 0.56,
		bodyOutline = hex("#16181C"),
		bodyOutlineWidth = 5,
		bodyLip = 0,
		bodyRim = hex("#FFFFFF"),
		bodyRimTransparency = 0.5,
		bodyRimWidth = 4,
		bodyRadius = 4,
		inset = hex("#000000"),
		insetTransparency = 0.5,
		header = {
			height = 104,
			radius = 4,
			outline = hex("#16181C"),
			outlineWidth = 5,
			rimWidth = 4,
			lip = 7,
			overhang = 0,
			iconScale = 1.3,
			iconInside = false, -- overhangs the top-left corner
			iconRotation = -10,
			titleSize = 56,
			titleStroke = hex("#0F1133"),
		},
		close = Vector2.new(72, 72),
		padding = 22,
		ink = "dark",
	},
	track = {
		top = hex("#3A3A44"),
		mid = hex("#2A2A33"),
		bottom = hex("#1C1C22"),
		rim = hex("#6B6B75"),
		outline = hex("#16181C"),
	},
	tooltip = {
		fill = hex("#000000"),
		fillTransparency = 0.1,
		ring = hex("#FFFFFF"),
		ringWidth = 2,
		outline = hex("#191919"),
		radius = 6,
	},
	scroll = { thickness = 6, color = hex("#FFFFFF"), transparency = 0.5 },
}

Theme.defaultPreset = "Toy"

--------------------------------------------------------------------------------
-- Resolution
--------------------------------------------------------------------------------

export type Slab = {
	key: string,
	base: Color3,
	outline: Color3,
	lip: Color3,
	rimTop: Color3,
	rimBottom: Color3,
	rimTransparency: number,
	fill: ColorSequence,
	fillRotation: number,
	textStroke: Color3,
	rainbow: boolean,
	disabled: boolean,
}

local function deepMerge(base: any, over: any): any
	if type(over) ~= "table" or typeof(over) ~= "table" then
		return over
	end
	local out = table.clone(base)
	for k, v in over do
		if type(v) == "table" and type(out[k]) == "table" then
			out[k] = deepMerge(out[k], v)
		else
			out[k] = v
		end
	end
	return out
end
Theme.deepMerge = deepMerge

-- Resolve a variant (role name, hue name, rarity name or Color3) to a base colour.
function Theme.baseOf(theme: any, variant: any): Color3?
	if typeof(variant) == "Color3" then
		return variant
	end
	if type(variant) ~= "string" then
		return nil
	end
	local c = theme.baseColors[variant] or theme.hues[variant]
	if c then
		return c
	end
	local r = theme.rarity[variant]
	return r and r.base or nil
end

local function makeSlab(theme: any, variant: any, disabled: boolean): Slab
	local preset = theme.preset
	local key = (if typeof(variant) == "Color3" then variant:ToHex() else tostring(variant))
		.. (if disabled then ":disabled" else "")

	if variant == "rainbow" then
		local outline = hex("#1E0000")
		return {
			key = key,
			base = hex("#FFAF00"),
			outline = outline,
			lip = if preset.recipe == "glass" then hex("#3A0020") else outline,
			rimTop = hex("#FFFFFF"),
			rimBottom = hex("#FFFFFF"),
			rimTransparency = 0.55,
			fill = if disabled
				then (function()
					local list = {}
					for i, h in Color.RAINBOW do
						list[i] = Color.disabled(Color3.fromHex(h))
					end
					return Color.sequenceOf(list)
				end)()
				else Color.sequence(Color.RAINBOW, true),
			fillRotation = 0,
			textStroke = hex("#000000"),
			rainbow = true,
			disabled = disabled,
		}
	end

	local base = Theme.baseOf(theme, variant) or theme.baseColors.neutral
	-- disabled: derive the normal slab, then darken EVERY shade (rim and outline included)
	local D = if disabled
		then Color.disabled
		else function(c: Color3): Color3
			return c
		end

	if preset.recipe == "glass" then
		local g = Color.deriveGlass(base)
		return {
			key = key,
			base = D(base),
			outline = g.outline,
			lip = D(g.lip),
			rimTop = D(g.hlTop),
			rimBottom = D(g.hlBottom),
			rimTransparency = 0,
			fill = Color.sequenceOf({ D(g.top), D(g.bottom) }),
			fillRotation = 90,
			textStroke = preset.text.stroke,
			rainbow = false,
			disabled = disabled,
			tint = D(g.outlineTint),
		} :: any
	end

	local t = Color.deriveToy(base)
	return {
		key = key,
		base = D(base),
		outline = D(t.outline),
		lip = D(t.lip),
		rimTop = D(t.rim),
		rimBottom = D(t.rim),
		rimTransparency = 0,
		fill = Color.sequenceOf({ D(t.top), D(t.mid), D(t.bottom) }),
		fillRotation = 90,
		textStroke = preset.text.stroke,
		rainbow = false,
		disabled = disabled,
		tint = D(t.outline),
	} :: any
end

--[[
	Theme.build(presetName?, overrides?) -> resolved theme table.
	overrides may contain: preset fields (deep-merged into the preset), baseColors, hues,
	rarity, textStyles, space, textSize, layout, motion.
]]
function Theme.build(presetName: string?, overrides: any?): any
	overrides = overrides or {}
	local name = presetName or Theme.defaultPreset
	local preset = Theme.presets[name]
	assert(preset, "StudKit: unknown theme preset " .. tostring(name))
	preset = deepMerge(preset, overrides.preset or {})

	local theme: any = {
		name = name,
		preset = preset,
		baseColors = deepMerge(Theme.baseColors, overrides.baseColors or {}),
		hues = deepMerge(Theme.hues, overrides.hues or {}),
		rarity = deepMerge(Theme.rarity, overrides.rarity or {}),
		rarityOrder = Theme.rarityOrder,
		textStyles = deepMerge(Theme.textStyles, overrides.textStyles or {}),
		space = deepMerge(Theme.space, overrides.space or {}),
		textSize = deepMerge(Theme.textSize, overrides.textSize or {}),
		z = deepMerge(Theme.z, overrides.z or {}),
		layout = deepMerge(Theme.layout, overrides.layout or {}),
		motion = deepMerge(Theme.motion, overrides.motion or {}),
		_slabs = {},
	}

	-- theme:slab(variant, disabled?) -> Slab (cached)
	function theme.slab(self: any, variant: any, disabled: boolean?): Slab
		local key = (if typeof(variant) == "Color3" then variant:ToHex() else tostring(variant))
			.. (if disabled then ":disabled" else "")
		local cached = self._slabs[key]
		if cached then
			return cached
		end
		local s = makeSlab(self, variant, disabled == true)
		self._slabs[key] = s
		return s
	end

	function theme.metrics(self: any, size: string?): Metrics
		return self.preset.metrics[size or "md"] or self.preset.metrics.md
	end

	-- Text stroke width and drop for a TextSize, following the preset's rule.
	function theme.textStroke(self: any, textSize: number): (number, number)
		local t = self.preset.text
		local width, drop
		if t.ratio then
			local floor = if t.bigFrom and textSize >= t.bigFrom then t.width else t.smallWidth
			width = math.max(floor, math.floor(textSize * t.ratio + 0.5))
		else
			width = if textSize < 28 then t.smallWidth else t.width
		end
		if t.dropRatio then
			drop = math.max(2, math.floor(textSize * t.dropRatio + 0.5))
		else
			drop = t.drop
		end
		return width, drop
	end

	-- Rarity info: base, slab, stripe pair, text style.
	function theme.rarityInfo(self: any, name: string): any
		local r = self.rarity[name] or self.rarity.Common
		local light, dark = Color.stripes(r.base)
		return {
			name = name,
			base = r.base,
			special = r.special,
			slab = self:slab(r.base),
			stripeLight = light,
			stripeDark = dark,
			rank = table.find(self.rarityOrder, name) or 1,
		}
	end

	function theme.font(self: any): Font
		return Font.new(self.preset.font, (Enum.FontWeight :: any)[self.preset.fontWeight])
	end

	return theme
end

return Theme
