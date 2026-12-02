-- StudKit/Core/World
-- What the world-space components (Components/WorldText, WorldSign, WorldPad) share: the theme
-- they read when no Provider is around (they run on the server too), text fills (a style name,
-- a tier of the ladder, a hot gradient, the rainbow), the tier ladder, a text width estimate,
-- and the ONE client driver that animates rainbow text and keeps strokes in proportion with
-- distance (docs/STYLE.md 10, "World text").
--
-- World components are plain builders, not React: a sign or a station label belongs to the
-- world. The server builds what everyone sees (it replicates, and it streams with its part);
-- a client builds only what is its own (a per-player state). Only `World.drive()` runs on a
-- client, once.

local Theme = require(script.Parent.Theme)
local Color = require(script.Parent.Color)

local World = {}

World.TAG = "StudKitWorldText" -- CollectionService tag on every BillboardGui WorldText builds

-- Sizes in studs (docs/STYLE.md 10.3). `unit` = the headline's height.
World.sizes = {
	station = { unit = 2.6, maxDistance = 110 }, -- a row of stations (pads, nodes, dummies)
	feature = { unit = 3.4, maxDistance = 200 }, -- one big thing on its own (a chest, a wheel, a limited item)
	zone = { unit = 5, maxDistance = 320 }, -- the name over an area ("AFK Area", "Motorcycle Zone")
}
-- Relative heights of the standard lines (x unit).
World.lineSizes = { top = 0.55, title = 1, sub = 0.5, price = 0.62, note = 0.42 }

World.strokeRatio = 0.11 -- text stroke = this x the line's on-screen height (min 1.5, max 7 px)
World.dropRatio = 0.06 -- the drop under each line, as a share of its height
World.navy = Color3.fromHex("#141B3C") -- the stroke of sign text (the icons' navy outline)
World.rainbowStroke = Color3.fromHex("#1E0010")

-- The theme world components use: an explicit one, else the game's GameTheme (built once).
local cached: any = nil
function World.theme(theme: any?): any
	if theme then
		return theme
	end
	if not cached then
		local okRequire, gameTheme = pcall(function()
			return require(script.Parent.Parent.GameTheme) :: any
		end)
		local gt = if okRequire and type(gameTheme) == "table" then gameTheme else {}
		cached = Theme.build(gt.preset, gt.overrides)
	end
	return cached
end

function World.font(theme: any): any
	local t = World.theme(theme)
	return Font.new(t.preset.font, (Enum.FontWeight :: any)[t.preset.fontWeight])
end

--------------------------------------------------------------------------------
-- Fills
--------------------------------------------------------------------------------

export type Fill = {
	stops: { Color3 },
	rotation: number, -- UIGradient.Rotation: 90 = vertical (a tier), 0 = across (hot, rainbow)
	stroke: Color3,
	animate: string?, -- "rainbow": the driver scrolls it (Robux / limited only)
}

-- The text stops of a base colour: lighter on top, the base at the bottom (one colour that
-- reads as one colour from far away).
local function vertical(base: Color3): { Color3 }
	return { Color.mix(base, Color3.new(1, 1, 1), 0.35), base }
end

-- A HOT fill: the base flanked by its neighbouring hues, across the text (top tiers only).
function World.hot(base: Color3): Fill
	local h, s, v = Color.toHSV(base)
	local function at(dh: number): Color3
		return Color.fromHSV((h + dh) % 360, math.clamp(s * 1.05, 0, 1), math.clamp(v * 1.08, 0, 1))
	end
	return { stops = { at(-28), Color.mix(base, Color3.new(1, 1, 1), 0.15), at(28) }, rotation = 0, stroke = Color.textStroke(base) }
end

--[[
	World.fill(style, theme?) -> Fill. style:
	  nil / "white"         white, near-black stroke
	  a textStyles key      "gold" "lime" "cash" "hype" "orange" "pink" "purple" "silver" ... (vertical)
	  "rainbow"             the 12-stop rainbow across the text, static
	  "rainbowAnimated"     the same, scrolled by the driver (Robux / limited items ONLY)
	  a role / hue / rarity name or a Color3   a vertical tint of that colour, dark tinted stroke
	  { hot = base }        World.hot(base)
	  a Fill table          used as is
]]
function World.fill(style: any, theme: any?): Fill
	local t = World.theme(theme)
	if style == nil or style == "white" then
		return { stops = { Color3.new(1, 1, 1) }, rotation = 90, stroke = t.preset.text.stroke }
	end
	if type(style) == "table" then
		if style.hot then
			return World.hot(style.hot)
		end
		if style.stops then
			return {
				stops = style.stops,
				rotation = style.rotation or 90,
				stroke = style.stroke or t.preset.text.stroke,
				animate = style.animate,
			}
		end
	end
	if style == "rainbow" or style == "rainbowAnimated" then
		return {
			stops = Color.hexList(Color.RAINBOW),
			rotation = 0,
			stroke = World.rainbowStroke,
			animate = if style == "rainbowAnimated" then "rainbow" else nil,
		}
	end
	if type(style) == "string" and t.textStyles[style] then
		local ts = t.textStyles[style]
		return { stops = ts.stops, rotation = 90, stroke = ts.stroke or t.preset.text.stroke }
	end
	local base = Theme.baseOf(t, style)
	if base then
		return { stops = vertical(base), rotation = 90, stroke = Color.textStroke(base) }
	end
	return World.fill("white", t)
end

--[[
	World.tier(i, n, opts?) -> a style for tier i of n on one station row (docs/STYLE.md 10.4):
	  - the tier's colour: opts.color (the item's own colour: the dummy, the ore, the paint)
	    or the rarity ladder Common .. Mythic spread over the row
	  - the top quarter of the row (at least one) gets a HOT gradient of that colour
	  - opts.robux: a Robux item. Only the top Robux item of a row (opts.best) scrolls the
	    rainbow; the others stay hot, so the rainbow stays special.
]]
function World.tier(i: number, n: number, opts: any?): any
	local o = opts or {}
	local t = World.theme(o.theme)
	if o.robux and o.best then
		return "rainbowAnimated"
	end
	local base = o.color
	if not base then
		local ladder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
		local k = if n <= 1 then #ladder else 1 + math.floor((i - 1) * (#ladder - 1) / (n - 1) + 0.5)
		base = t.rarity[ladder[math.clamp(k, 1, #ladder)]].base
	end
	local hotFrom = n - math.max(1, math.floor(n / 4)) + 1
	if o.robux or i >= hotFrom then
		return { hot = base }
	end
	return base
end

--------------------------------------------------------------------------------
-- Text width (an estimate: the builders run where TextService can't measure)
--------------------------------------------------------------------------------

-- Width in studs of `text` drawn `height` studs tall in the kit's heavy font (one line).
-- Measured in Studio on Montserrat Heavy's TextBounds ("The Dig Power Mine" = 9.04 em,
-- "Excavator Yard" = 6.8 em, "Practice Pit" = 5.28 em): within ~3% on mixed case.
function World.textWidth(text: string, height: number): number
	local w = 0
	for _, code in utf8.codes(text) do
		if code == 32 then
			w += 0.26
		elseif code >= 48 and code <= 57 then
			w += 0.62 -- digits
		elseif code >= 65 and code <= 90 then
			w += if code == 73 then 0.32 elseif code == 77 or code == 87 then 0.86 else 0.7 -- caps
		elseif code >= 97 and code <= 122 then
			w += if code == 105 or code == 108 or code == 106 then 0.26
				elseif code == 109 or code == 119 then 0.8
				elseif code == 114 or code == 116 or code == 102 then 0.4
				else 0.54
		elseif code < 128 then
			w += 0.34 -- punctuation
		elseif code >= 0xE000 and code <= 0xF8FF then
			w += 1.0 -- private-use glyphs (the Robux icon)
		elseif code >= 0x2000 then
			w += 1.15 -- symbols and emoji
		else
			w += 0.7 -- accented letters, x
		end
	end
	return w * height
end

World.robux = utf8.char(0xE002) -- Roblox's Robux icon, inline in any font

--------------------------------------------------------------------------------
-- The client driver: one ticker for every world label
--------------------------------------------------------------------------------

local running: (() -> ())? = nil

--[[
	World.drive() -> stop. Call it once on each client (it is idempotent). It watches every
	BillboardGui tagged World.TAG, and:
	  - 5 times a second, for the labels inside their MaxDistance only: sets each text stroke
	    to World.strokeRatio x the line's on-screen height (a fixed 3 px stroke is a blob on a
	    far label and a hairline on a near one)
	  - every frame, for those same near labels only: scrolls the "rainbow" gradients, from ONE
	    ColorSequence computed per frame (Core/Motion's shared Heartbeat; static under reduced
	    motion)
	No label runs a loop of its own.
]]
function World.drive(): () -> ()
	if running then
		return running
	end
	local CollectionService = game:GetService("CollectionService")
	local Workspace = game:GetService("Workspace")
	local Motion = require(script.Parent.Motion)

	type Entry = { gui: BillboardGui, strokes: { { stroke: UIStroke, share: number } }, anims: { UIGradient }, near: boolean, rev: any }
	local entries: { [BillboardGui]: Entry } = {}
	local rainbow = Color.hexList(Color.RAINBOW)

	local function scan(gui: BillboardGui): Entry
		local entry: Entry = { gui = gui, strokes = {}, anims = {}, near = false, rev = gui:GetAttribute("WorldRev") }
		for _, d in gui:GetDescendants() do
			if d:IsA("UIStroke") then
				local share = d:GetAttribute("WorldShare")
				if type(share) == "number" then
					table.insert(entry.strokes, { stroke = d, share = share })
				end
			elseif d:IsA("UIGradient") and d:GetAttribute("WorldAnimate") == "rainbow" then
				table.insert(entry.anims, d)
			end
		end
		return entry
	end
	local function add(inst: Instance)
		if inst:IsA("BillboardGui") then
			entries[inst] = scan(inst)
		end
	end
	local function remove(inst: Instance)
		entries[inst :: any] = nil
	end
	for _, inst in CollectionService:GetTagged(World.TAG) do
		add(inst)
	end
	local addedConn = CollectionService:GetInstanceAddedSignal(World.TAG):Connect(add)
	local removedConn = CollectionService:GetInstanceRemovedSignal(World.TAG):Connect(remove)

	local function anchorOf(gui: BillboardGui): Vector3?
		local a = gui.Adornee or gui.Parent
		local pos
		if a and a:IsA("BasePart") then
			pos = a.Position
		elseif a and a:IsA("Attachment") then
			pos = a.WorldPosition
		elseif a and a:IsA("Model") then
			pos = a:GetPivot().Position
		end
		return if pos then pos + gui.StudsOffsetWorldSpace else nil
	end

	local acc = 0
	local animating = false -- any near label with a scrolling gradient
	local function slow()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local vh = camera.ViewportSize.Y
		local k = vh / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
		animating = false
		for gui, entry in entries do
			if gui.Parent == nil then
				entries[gui] = nil
				continue
			end
			if gui:GetAttribute("WorldRev") ~= entry.rev then
				entry = scan(gui) -- (WorldText.set swapped a style: find its gradients again)
				entries[gui] = entry
			end
			local at = anchorOf(gui)
			local d = if at then (at - eye).Magnitude else math.huge
			local max = if gui.MaxDistance > 0 then gui.MaxDistance else math.huge
			entry.near = gui.Enabled and d <= max * 1.05
			if entry.near then
				animating = animating or #entry.anims > 0
				local h = gui.Size.Y
				local px = h.Scale * k / math.max(d, 1) + h.Offset -- the whole label's height on screen
				for _, s in entry.strokes do
					s.stroke.Thickness = math.clamp(World.strokeRatio * s.share * px, 1.5, 7)
				end
			end
		end
	end
	local stopFrame = Motion.onFrame(function(dt, now)
		acc += dt
		if acc >= 0.2 then
			acc = 0
			slow()
		end
		if not animating then
			return
		end
		local seq = Color.cycleSequence(rainbow, if Motion.reduced() then 0 else now / Theme.motion.rainbowCycle)
		for _, entry in entries do
			if entry.near then
				for _, g in entry.anims do
					g.Color = seq
				end
			end
		end
	end)
	slow()
	running = function()
		stopFrame()
		addedConn:Disconnect()
		removedConn:Disconnect()
		running = nil
	end
	return running :: any
end

return World
