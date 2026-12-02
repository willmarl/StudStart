--[[
	The Mini Games' art, all drawn with GUI frames (no uploaded images; the drone is the
	game's own Drill Drone pet icon): a blocky Roblox quarry in a chunky pixel-art style.
	Small rectangles, hard steps, studs on everything, bright StudKit colours, dark outlines.

	The scene (Art.scene) is layered parallax, back to front:
	  sky        stepped colour bands (day / dusk / night), the sun or the moon and stars
	  haze       far blue stepped mountains (barely moves)
	  clouds     blocky stepped pixel clouds (drift)
	  quarry     stepped sandstone / rust cliffs with strata, dark ore streaks with a bright
	             ore pixel, quarry benches, and a tiny excavator working on one of them
	  hills      rolling hills of stepped stud blocks in the hub's green with darker stripes,
	             rock piles, shrubs and pixel flowers
	  ground     a grass strip with a row of studs, then offset stone bricks with stud dots
	World ZIndex (siblings): sky 0, stars / sun 1, mountains 2, clouds 3, cliffs 4, hills 5,
	pillars 6, ground 8, obstacles 9, the player / gems / drone 10, pops 12.
	Each layer is a Strip: drawn ONCE (wider than the field by one period of its pattern)
	and slid sideways every frame (one Position per layer per frame), so a running scene
	moves 6 frames a frame however much is drawn. Obstacles, gems and pops come from Pools
	(made once, hidden and reused), so nothing is created while a game runs.

	  Art.Field.new(canvas, W?)  the play field: 100 units tall, W units wide (the canvas's
	                             aspect, or W for a card picture); field:place(obj, cx, cy, w, h)
	  Art.box(parent, props)     a Frame with { Color, Radius (px or UDim), Stroke, StrokeColor,
	                             Gradient (ColorSequence), Rotation, Z, Transparency, Anchor }
	  Art.scene(world, field, variant, ground) -> scene; scene:Render(scroll, t)
	                             variant "day" (Spike Dash) | "dusk" (Drone Flight) | "night"
	                             (Gem Catch); ground = the grass line (units from the top)
	  Art.Pool.new(make)         pool:get(key) / pool:put(key, frame) / pool:clear()
	  Art.spikes(parent, n) / bomb / flyer / pillar / drone / drop(parent, gem) / halo
	  Art.Pops.new(parent, field) a pool of "+5" labels that rise and fade (pops:add, pops:step)
	  Art.Dice                   the React dice icon (the window's header, the HUD button)
	  Art.preview(gameId, frame, thumbnail, w, h)   a card's still picture of its game
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MinigameConfig = require(Shared.Features.minigames.MinigameConfig)
local Kit = require(script.Parent.Kit)

local e = Kit.e

local Art = {}

Art.Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
Art.Outline = Color3.fromHex("#1B1D2A")

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

--[[ The field ]]

local Field = {}
Field.__index = Field
Art.Field = Field

function Field.new(canvas: GuiObject, fixedW: number?)
	local self = setmetatable({ canvas = canvas, W = fixedW or 200, fixed = fixedW }, Field)
	self:update()
	return self
end

function Field:update()
	if self.fixed then
		return
	end
	local size = self.canvas.AbsoluteSize
	self.W = if size.Y > 0 then math.clamp(100 * size.X / size.Y, 60, 400) else 200
end

-- obj's anchor at (cx, cy) units, w x h units big
function Field:place(obj: GuiObject, cx: number, cy: number, w: number?, h: number?)
	obj.Position = UDim2.fromScale(cx / self.W, cy / 100)
	if w and h then
		obj.Size = UDim2.fromScale(w / self.W, h / 100)
	end
end

-- A screen position (px) to field units (x), for drags.
function Field:toUnits(px: number): number
	local c = self.canvas
	local w = c.AbsoluteSize.X
	return if w > 0 then (px - c.AbsolutePosition.X) / w * self.W else self.W / 2
end

--[[ Pieces ]]

function Art.box(parent: Instance, p: any): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = p.Anchor or Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = p.Color or Color3.new(1, 1, 1)
	f.BackgroundTransparency = p.Transparency or 0
	f.Rotation = p.Rotation or 0
	f.ZIndex = p.Z or 2
	f.Size = p.Size or UDim2.fromScale(1, 1)
	f.Position = p.Position or UDim2.fromScale(0.5, 0.5)
	f.Name = p.Name or "Box"
	if p.Radius then
		local c = Instance.new("UICorner")
		c.CornerRadius = if typeof(p.Radius) == "UDim" then p.Radius else UDim.new(0, p.Radius)
		c.Parent = f
	end
	if p.Stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = p.Stroke
		s.Color = p.StrokeColor or Art.Outline
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.LineJoinMode = p.Join or Enum.LineJoinMode.Round
		s.Parent = f
	end
	if p.Gradient then
		local g = Instance.new("UIGradient")
		g.Color = p.Gradient
		g.Rotation = p.GradientRotation or 90
		g.Parent = f
	end
	if p.Square then
		local a = Instance.new("UIAspectRatioConstraint")
		a.Parent = f
	end
	f.Parent = parent
	return f
end

-- a child at (x, y, w, h) in 0..1 of its parent (top-left anchored)
local function rect(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, z: number, p: any?): Frame
	local props = p or {}
	props.Anchor = Vector2.zero
	props.Position = UDim2.fromScale(x, y)
	props.Size = UDim2.fromScale(w, h)
	props.Color = color
	props.Z = z
	return Art.box(parent, props)
end
Art.rect = rect

local function shade(c: Color3, k: number): Color3
	return if k >= 0 then c:Lerp(Color3.new(1, 1, 1), k) else c:Lerp(Color3.new(0, 0, 0), -k)
end
Art.shade = shade

local function seq(a: Color3, b: Color3): ColorSequence
	return ColorSequence.new(a, b)
end
Art.seq = seq

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, hex("#ff5f7a")),
	ColorSequenceKeypoint.new(0.25, hex("#ffcf3f")),
	ColorSequenceKeypoint.new(0.5, hex("#5fff8f")),
	ColorSequenceKeypoint.new(0.75, hex("#5fc8ff")),
	ColorSequenceKeypoint.new(1, hex("#b77bff")),
})
Art.Rainbow = RAINBOW

--[[ Pools: made once, hidden and reused ]]

local Pool = {}
Pool.__index = Pool
Art.Pool = Pool

-- make(key) -> Frame
function Pool.new(make: (any) -> GuiObject)
	return setmetatable({ make = make, free = {}, all = {} }, Pool)
end

function Pool:get(key: any): GuiObject
	local list = self.free[key]
	local f = list and table.remove(list)
	if not f then
		f = self.make(key)
		table.insert(self.all, f)
	end
	f.Visible = true
	return f
end

function Pool:put(key: any, f: GuiObject)
	f.Visible = false
	self.free[key] = self.free[key] or {}
	table.insert(self.free[key], f)
end

-- Make `n` of `key` up front (a game's start, not mid-run).
function Pool:warm(key: any, n: number)
	local got = {}
	for i = 1, n do
		got[i] = self:get(key)
	end
	for _, f in got do
		self:put(key, f)
	end
end

--[[ The scene ]]

Art.Palettes = {
	day = {
		sky = { "#2F7FE8", "#4A93F0", "#69A9F5", "#8BC0F8", "#AED5FB", "#D2E9FD" },
		sun = "#FFE45C", sunRim = "#FFB800",
		cloud = "#FFFFFF", cloudShade = "#C9DDF2",
		haze = "#A7C2E6", hazeDark = "#8EAEDA",
		mesa = "#D9995C", mesaLight = "#F2C48C", mesaDark = "#A8663A", strata = "#B5713F", streak = "#4A2C1E",
		hill = "#57C23A", hillDark = "#3F9F2C", hillLight = "#8BE364",
		grass = "#4CCB34", grassLight = "#93EE66", grassDark = "#2A7E1E",
		mortar = "#4E3020", brick = "#A86F45", brick2 = "#98623D", brickLight = "#C88E60",
		rock = "#A3A9B5", rockDark = "#6E7480", shrub = "#36A82E", shrubDark = "#23771E",
		silhouette = "#7B5A48",
	},
	dusk = {
		sky = { "#2B2160", "#43307E", "#6E3F93", "#A44F93", "#D8668A", "#F59A72" },
		sun = "#FFB15C", sunRim = "#FF7A3C",
		cloud = "#F7B9B0", cloudShade = "#C98AA6",
		haze = "#8A66A6", hazeDark = "#74548F",
		mesa = "#B86A48", mesaLight = "#E39A6C", mesaDark = "#86452F", strata = "#99563A", streak = "#3A2028",
		hill = "#3E9A4A", hillDark = "#2C7A3C", hillLight = "#68C267",
		grass = "#3AA445", grassLight = "#74D06E", grassDark = "#1F6A2C",
		mortar = "#3A2228", brick = "#8A5440", brick2 = "#7C4A3A", brickLight = "#AC6E55",
		rock = "#958AAA", rockDark = "#5E5672", shrub = "#2F8A3C", shrubDark = "#1E5E2A",
		silhouette = "#5A3448",
	},
	night = {
		sky = { "#0A0E2A", "#111843", "#18225A", "#1F2C6C", "#28387E", "#33468E" },
		sun = "#F2F0D8", sunRim = "#C9C6A8",
		cloud = "#45549A", cloudShade = "#323E78",
		haze = "#2C376C", hazeDark = "#252E5C",
		mesa = "#7E6A90", mesaLight = "#A892BE", mesaDark = "#584870", strata = "#67567E", streak = "#1C1428",
		hill = "#2E7050", hillDark = "#225A3E", hillLight = "#4A9A6E",
		grass = "#2F8A44", grassLight = "#56B865", grassDark = "#1A5A2C",
		mortar = "#2A1C30", brick = "#7A5E72", brick2 = "#6C5266", brickLight = "#9A7E92",
		rock = "#6A7096", rockDark = "#454A6C", shrub = "#24704A", shrubDark = "#174C32",
		silhouette = "#2A2240",
		stars = true,
	},
}

local ORES = { hex("#FFCF2E"), hex("#7FF3FF"), hex("#FF4D6A"), hex("#3DF07E"), hex("#C06BFF") }

-- A layer drawn once and slid sideways (see the header).
local Strip = {}
Strip.__index = Strip

function Strip.new(parent: Instance, field: any, top: number, height: number, period: number, z: number, build: (any, number) -> (), background: Color3?)
	local self = setmetatable({ field = field, top = top, height = height, period = period, build = build, length = 0, shownW = -1 }, Strip)
	self.frame = Art.box(parent, { Name = "Strip", Anchor = Vector2.zero, Color = background, Transparency = if background then 0 else 1, Z = z })
	self:ensure()
	return self
end

function Strip:ensure()
	local need = self.field.W + self.period + 2
	if need > self.length then
		self.frame:ClearAllChildren()
		self.length = math.ceil(need / self.period) * self.period
		self.build(self, self.length)
	end
end

-- a child at (x, y) units in the strip (y from its top), w x h units
function Strip:add(x: number, y: number, w: number, h: number, color: Color3, p: any?): Frame
	return rect(self.frame, x / self.length, y / self.height, w / self.length, h / self.height, color, self.frame.ZIndex, p)
end

function Strip:render(scroll: number)
	self:ensure()
	local W = self.field.W
	local off = scroll % self.period
	self.frame.Position = UDim2.fromScale(-off / W, self.top / 100)
	if self.shownW ~= W then
		self.shownW = W
		self.frame.Size = UDim2.fromScale(self.length / W, self.height / 100)
	end
end

-- a blocky pixel cloud (stepped rows), its bottom-left at (x, y), s = scale (~30 s units wide)
local function cloud(strip: any, x: number, y: number, s: number, pal: any)
	local c, sh = hex(pal.cloud), hex(pal.cloudShade)
	local rows = { { 0, 30, 3 }, { 3, 23, 3 }, { 7, 14, 3 }, { 10, 7, 1.5 } }
	local yy = y
	for i, r in rows do
		local h = r[3] * s
		yy -= h
		strip:add(x + r[1] * s, yy, r[2] * s, h + 0.05, c)
		if i == 1 then
			strip:add(x + 1 * s, y - 0.9 * s, 28 * s, 0.9 * s, sh) -- (the shaded underside)
		end
	end
end

-- a stepped quarry cliff: main block + a bench, strata, ore streaks
local function mesa(strip: any, x: number, top: number, w: number, bottom: number, pal: any, k: number)
	local m, light, dark = hex(pal.mesa), hex(pal.mesaLight), hex(pal.mesaDark)
	local grad = ColorSequence.new({ ColorSequenceKeypoint.new(0, shade(m, 0.08)), ColorSequenceKeypoint.new(0.7, m), ColorSequenceKeypoint.new(1, dark) })
	-- the bench (a lower step on one side, like a quarry's terraces)
	local benchW = math.floor(w * 0.32)
	local bx = if k % 2 == 0 then x + w - 2 else x - benchW + 2
	strip:add(bx, top + 9, benchW, bottom - top - 9, m, { Gradient = grad, GradientRotation = 0 })
	strip:add(bx, top + 9, benchW, 1.3, light)
	strip:add(x, top, w, bottom - top, m, { Gradient = grad, GradientRotation = 0 })
	strip:add(x, top, w, 1.4, light) -- (the lit ledge)
	strip:add(x + 2, top + 1.4, w - 4, 0.8, shade(light, -0.15))
	-- strata: broken darker lines
	for i, sy in { top + 7, top + 13.5, top + 20 } do
		local x0 = x + 1 + ((k + i) % 3) * 3
		local x1 = x + w - 2 - ((k * 2 + i) % 4) * 3
		local mid = math.floor((x0 + x1) / 2) + ((k + i) % 2) * 4
		if sy < bottom - 2 then
			strip:add(x0, sy, mid - x0 - 1.5, 1.1, hex(pal.strata))
			strip:add(mid + 1.5, sy, x1 - mid - 1.5, 1.1, hex(pal.strata))
		end
	end
	-- ore streaks: a dark slot with a bright ore pixel
	for i = 1, 3 do
		local ox = x + 4 + ((k * 7 + i * 13) % math.max(1, math.floor(w - 10)))
		local oy = top + 4 + ((k * 5 + i * 6) % 15)
		if oy < bottom - 3 then
			strip:add(ox, oy, 4.2, 1.5, hex(pal.streak))
			strip:add(ox + (if i % 2 == 0 then 0.6 else 2.6), oy + 0.3, 1, 0.9, ORES[(k + i) % #ORES + 1])
		end
	end
end

-- a tiny excavator silhouette on a cliff top: its tracks' bottom-left at (x, y)
local function excavator(strip: any, x: number, y: number, pal: any)
	local c = hex(pal.silhouette)
	strip:add(x, y - 1.2, 7, 1.2, c, { Radius = UDim.new(0.5, 0) }) -- tracks
	strip:add(x + 0.8, y - 3.6, 5, 2.4, c) -- body
	strip:add(x + 3.6, y - 5.6, 2.2, 2.0, c) -- cab
	strip:add(x + 4.2, y - 5.2, 1.2, 1.0, shade(c, 0.35)) -- its window
	-- boom up-left, arm down, bucket
	local boom = strip:add(x - 3.2, y - 6.4, 6.4, 0.9, c)
	boom.Rotation = 32
	local arm = strip:add(x - 5.6, y - 5.4, 0.8, 4.0, c)
	arm.Rotation = -14
	strip:add(x - 6.6, y - 2.0, 2.0, 1.6, c)
end

-- a far stepped mountain: base centre x, base y
local function mountain(strip: any, cx: number, base: number, w: number, pal: any, k: number)
	local c = if k % 2 == 0 then hex(pal.haze) else hex(pal.hazeDark)
	local rows = 4
	for i = 0, rows - 1 do
		local rw = w * (1 - i / rows)
		local y = base - (i + 1) * 6
		strip:add(cx - rw / 2, y, rw, if i == 0 then strip.height - y else 6.05, c)
	end
end

-- a rolling hill of stepped stud blocks: base centre cx, base y, rows of 4 units
local function hill(strip: any, cx: number, base: number, w: number, rows: number, pal: any, k: number)
	local light = hex(pal.hillLight)
	for i = 0, rows - 1 do
		local rw = math.max(10, math.floor(w * math.sqrt(1 - (i / rows) ^ 2) / 2) * 2) -- (a dome, in steps)
		local y = base - (i + 1) * 4
		local c = if (i + k) % 2 == 0 then hex(pal.hill) else hex(pal.hillDark)
		strip:add(cx - rw / 2, y, rw, if i == 0 then strip.height - y else 4.05, c)
		-- studs on the exposed ledges (both ends), the top row's along its length
		local top = i == rows - 1
		if top then
			strip:add(cx - rw / 2, y, rw, 0.8, light)
			local n = math.max(1, math.floor(rw / 5))
			for s = 1, n do
				strip:add(cx - rw / 2 + (s - 0.5) * rw / n - 1, y - 0.8, 2, 0.8, light)
			end
		else
			strip:add(cx - rw / 2 + 1.5, y - 0.8, 2, 0.8, light)
			strip:add(cx + rw / 2 - 3.5, y - 0.8, 2, 0.8, light)
		end
	end
	-- pixel flowers on its face
	local flowers = { hex("#FFE14D"), hex("#FF7EB6"), hex("#FFFFFF") }
	for f = 1, 3 do
		local fx = cx - w / 2 + 4 + ((k * 11 + f * 17) % math.max(1, math.floor(w - 8)))
		strip:add(fx, base - 1.5 - (f % 2) * 2.5, 0.9, 0.9, flowers[(k + f) % 3 + 1])
	end
end

local function shrub(strip: any, x: number, base: number, pal: any)
	strip:add(x, base - 3.2, 4.4, 3.2, hex(pal.shrub), { Radius = 3 })
	strip:add(x + 2.6, base - 4.6, 3.8, 4.6, hex(pal.shrub), { Radius = 3 })
	strip:add(x + 1, base - 2.2, 2.2, 1, hex(pal.shrubDark))
	strip:add(x + 3.4, base - 3.8, 1.4, 1, hex(pal.hillLight))
end

local function rocks(strip: any, x: number, base: number, pal: any)
	local r, d = hex(pal.rock), hex(pal.rockDark)
	strip:add(x, base - 2.4, 4.2, 2.4, r, { Stroke = 1, StrokeColor = d })
	strip:add(x + 3.4, base - 1.8, 3.2, 1.8, d, { Stroke = 1, StrokeColor = shade(d, -0.3) })
	strip:add(x + 1.6, base - 4.2, 2.8, 1.9, r, { Stroke = 1, StrokeColor = d })
end

--[[
	The ground: grass with a row of studs over offset stone bricks with stud dots. Its strip
	starts 1.5 units over the grass line (the studs) and scrolls 1:1 with the run.
]]
local BRICK_W, BRICK_H = 12, 6.4
local GROUND_PERIOD = BRICK_W * 4

local function groundBuild(pal: any)
	return function(strip: any, length: number)
		local grass, gl, gd = hex(pal.grass), hex(pal.grassLight), hex(pal.grassDark)
		local top = 1.5 -- (the grass line, in the strip)
		strip:add(0, top, length, 4.6, grass)
		strip:add(0, top, length, 0.7, gl)
		strip:add(0, top + 4.6, length, 0.8, gd)
		for x = 0, length - 4, 4 do
			strip:add(x + 0.8, top - 1.1, 2.4, 1.2, grass, { Radius = 2 })
			strip:add(x + 1.2, top - 1.1, 1.4, 0.45, gl)
		end
		local bricks = { hex(pal.brick), hex(pal.brick2) }
		local bl = hex(pal.brickLight)
		local row, y = 0, top + 5.4
		while y < strip.height do
			local off = if row % 2 == 0 then 0 else -BRICK_W / 2
			local k = 0
			local x = off
			while x < length do
				local c = bricks[((k * 3 + row) % 4 == 0) and 2 or 1]
				local bx, bw = math.max(0, x), math.min(x + BRICK_W - 0.6, length) - math.max(0, x)
				if bw > 0.5 then
					strip:add(bx, y + 0.3, bw, BRICK_H - 0.6, c, { Gradient = seq(shade(c, 0.12), shade(c, -0.12)) })
					for _, sx in { x + 1.6, x + BRICK_W - 4.4 } do -- (the full brick's studs, so the seam repeats)
						if sx >= 0 and sx + 2 <= length then
							strip:add(sx, y + 1.0, 2, 0.9, bl)
						end
					end
				end
				x += BRICK_W
				k += 1
			end
			y += BRICK_H
			row += 1
		end
	end
end

local Scene = {}
Scene.__index = Scene

--[[ The whole scene for `variant` with the grass line at `ground` (units). ]]
function Art.scene(world: Instance, field: any, variant: string, ground: number)
	local pal = Art.Palettes[variant] or Art.Palettes.day
	local self = setmetatable({ field = field, pal = pal, variant = variant, ground = ground, strips = {} }, Scene)
	-- the sky: stepped bands to the horizon (and on, under the ground)
	local n = #pal.sky
	for i, c in pal.sky do
		local y0 = (i - 1) / n * ground
		local h = if i == n then 100 - y0 else ground / n + 0.2
		Art.box(world, { Name = "Sky", Anchor = Vector2.zero, Position = UDim2.fromScale(0, y0 / 100), Size = UDim2.fromScale(1, h / 100), Color = hex(c), Z = 0 })
	end
	if pal.stars then
		local rng = Random.new(11)
		self.stars = {}
		for i = 1, 28 do
			local s = if i % 5 == 0 then 0.0075 else 0.0045
			local star = Art.box(world, { Name = "Star", Position = UDim2.fromScale(rng:NextNumber(0.02, 0.98), rng:NextNumber(0.03, (ground - 30) / 100)), Color = hex("#FFF7D6"), Z = 1 })
			star.SizeConstraint = Enum.SizeConstraint.RelativeYY
			star.Size = UDim2.fromScale(s * 1.4, s * 1.4)
			table.insert(self.stars, star)
		end
	end
	-- the sun (day: high and small; dusk: big and low behind the cliffs) or the moon
	local sun = Art.box(world, { Name = "Sun", Color = hex(pal.sun), Radius = UDim.new(0, 4), Z = 1 })
	Art.box(sun, { Name = "Glow", Size = UDim2.fromScale(1.5, 1.5), Color = hex(pal.sun), Transparency = 0.7, Radius = UDim.new(0, 6), Z = 1 })
	Art.box(sun, { Name = "Rim", Size = UDim2.fromScale(1.22, 1.22), Color = hex(pal.sunRim), Transparency = 0.45, Radius = UDim.new(0, 5), Z = 2 })
	local core = Art.box(sun, { Name = "Core", Size = UDim2.fromScale(1, 1), Color = hex(pal.sun), Radius = UDim.new(0, 4), Z = 3 })
	if variant == "night" then
		rect(core, 0.2, 0.25, 0.22, 0.22, shade(hex(pal.sun), -0.18), 4)
		rect(core, 0.58, 0.55, 0.16, 0.16, shade(hex(pal.sun), -0.18), 4)
	else
		Art.box(core, { Name = "Shine", Position = UDim2.fromScale(0.36, 0.34), Size = UDim2.fromScale(0.3, 0.3), Color = Color3.new(1, 1, 1), Transparency = 0.35, Radius = UDim.new(0, 2), Z = 4 })
	end
	sun.BackgroundTransparency = 1
	sun.SizeConstraint = Enum.SizeConstraint.RelativeYY
	self.sun = sun

	local function strip(top, height, period, factor, drift, z, build, bg)
		local s = Strip.new(world, field, top, height, period, z, build, bg)
		table.insert(self.strips, { strip = s, factor = factor, drift = drift })
		return s
	end
	-- far mountains
	strip(ground - 46, 46, 150, 0.04, 0, 2, function(s, length)
		for k = -1, length / 75 do
			mountain(s, k * 75 + 30, 40, 70 + (k % 2) * 16, pal, k)
		end
	end)
	-- clouds
	strip(2, 40, 220, 0.07, 1.6, 3, function(s, length)
		local spots = { { 8, 16, 0.9 }, { 70, 30, 0.6 }, { 118, 12, 1.1 }, { 176, 25, 0.75 } }
		for base = -220, length - 1, 220 do
			for _, c in spots do
				cloud(s, base + c[1], c[2], c[3], pal)
			end
		end
	end)
	-- the quarry's cliffs
	strip(ground - 48, 48, 260, 0.14, 0, 4, function(s, length)
		local cliffs = { { 10, 8, 46 }, { 98, 15, 36 }, { 170, 3, 56 } }
		for base = -260, length - 1, 260 do
			for k, c in cliffs do
				mesa(s, base + c[1], c[2], c[3], 48, pal, k)
			end
			excavator(s, base + 98 + 20, 15, pal)
		end
	end)
	-- the hills, rocks and shrubs
	strip(ground - 34, 36, 180, 0.38, 0, 5, function(s, length)
		local hills = { { 22, 64, 6 }, { 66, 50, 4 }, { 112, 72, 7 }, { 158, 54, 4 } }
		for base = -180, length - 1, 180 do
			for k, h in hills do
				hill(s, base + h[1], 34, h[2], h[3], pal, k)
			end
			rocks(s, base + 44, 34, pal)
			shrub(s, base + 88, 34, pal)
			shrub(s, base + 136, 34, pal)
			rocks(s, base + 172, 34, pal)
		end
	end)
	-- the ground
	self.groundStrip = strip(ground - 1.5, 100 - ground + 2.5, GROUND_PERIOD, 1, 0, 8, groundBuild(pal), hex(pal.mortar))
	return self
end

-- scroll = units run (the ground moves 1:1), t = seconds (the clouds drift); groundScroll
-- overrides the ground's (Gem Catch: the ground stays put while the sky drifts)
function Scene:Render(scroll: number, t: number, groundScroll: number?)
	local field = self.field
	for _, s in self.strips do
		if s.strip == self.groundStrip and groundScroll then
			s.strip:render(groundScroll)
		else
			s.strip:render(scroll * s.factor + t * s.drift)
		end
	end
	local W = field.W
	if self.variant == "dusk" then
		field:place(self.sun, W * 0.7, self.ground - 34, 26, 26)
		self.sun.Size = UDim2.fromScale(0.26, 0.26)
	else
		field:place(self.sun, W * 0.62, 14, 12, 12)
		self.sun.Size = UDim2.fromScale(0.12, 0.12)
	end
end

--[[ Obstacles and items ]]

-- Metal spikes on a dark base plate: n spikes, SpikeW units each (a square turned 45°, its
-- top SPIKE share showing over the plate); the holder's bottom = the ground (place it
-- anchored at its bottom middle), w = n x spikeW, h = Art.spikeH(spikeW).
Art.PLATE = 1.4
Art.SPIKE = 0.7
function Art.spikeH(spikeW: number): number
	return spikeW * Art.SPIKE + Art.PLATE
end
function Art.spikes(parent: Instance, n: number, spikeW: number): Frame
	local w, h = n * spikeW, Art.spikeH(spikeW)
	local holder = Art.box(parent, { Name = "Spikes", Anchor = Vector2.new(0.5, 1), Transparency = 1, Z = 9 })
	holder.ClipsDescendants = true
	local side = spikeW / math.sqrt(2)
	for i = 1, n do
		local f = Art.box(holder, {
			Name = "Spike",
			Position = UDim2.fromScale((i - 0.5) * spikeW / w, (spikeW / 2) / h),
			-- (the diamond's centre sits SPIKE - 1/2 of its height over the plate)
			Size = UDim2.fromScale(side / w, side / h),
			Rotation = 45,
			Color = hex("#C9CED8"),
			Stroke = 2,
			StrokeColor = hex("#3A3F4E"),
			Join = Enum.LineJoinMode.Miter,
			Gradient = seq(hex("#FFFFFF"), hex("#7E869A")),
			GradientRotation = 0,
			Z = 4,
		})
		f.Name = "Spike"
	end
	rect(holder, 0, 1 - Art.PLATE / h, 1, Art.PLATE / h, hex("#3E4352"), 5, { Stroke = 2, StrokeColor = hex("#1E212B") })
	rect(holder, 0.04, 1 - Art.PLATE / h, 0.92, 0.35 * Art.PLATE / h, hex("#6E7486"), 5)
	return holder
end

-- An angry bomb: a black ball, mad eyes and brows, a fuse and its spark (Art.flicker).
function Art.bomb(parent: Instance): Frame
	local holder = Art.box(parent, { Name = "Bomb", Transparency = 1, Z = 9 })
	local ball = Art.box(holder, {
		Size = UDim2.fromScale(0.86, 0.86),
		Position = UDim2.fromScale(0.5, 0.56),
		Color = hex("#2B2C35"),
		Radius = UDim.new(0.5, 0),
		Stroke = 2,
		StrokeColor = hex("#0E0E14"),
		Gradient = seq(hex("#4A4D5B"), hex("#15151B")),
		GradientRotation = 60,
		Z = 4,
	})
	Art.box(ball, { Size = UDim2.fromScale(0.22, 0.14), Position = UDim2.fromScale(0.3, 0.22), Color = Color3.new(1, 1, 1), Transparency = 0.45, Radius = UDim.new(0.5, 0), Rotation = -30, Z = 5 })
	for _, side in { -1, 1 } do
		local eye = Art.box(ball, { Name = "Eye", Size = UDim2.fromScale(0.22, 0.24), Position = UDim2.fromScale(0.5 + side * 0.15, 0.56), Color = Color3.new(1, 1, 1), Radius = UDim.new(0.5, 0), Z = 5 })
		Art.box(eye, { Name = "Pupil", Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.5 - side * 0.12, 0.6), Color = hex("#0E0E14"), Radius = UDim.new(0.5, 0), Z = 6 })
		Art.box(ball, { Name = "Brow", Size = UDim2.fromScale(0.3, 0.08), Position = UDim2.fromScale(0.5 + side * 0.15, 0.39), Rotation = side * -22, Color = hex("#E8323C"), Radius = 2, Z = 6 })
	end
	Art.box(holder, { Name = "Cap", Size = UDim2.fromScale(0.26, 0.14), Position = UDim2.fromScale(0.6, 0.15), Color = hex("#9B9A9B"), Radius = 2, Stroke = 2, StrokeColor = hex("#0E0E14"), Rotation = 25, Z = 5 })
	Art.box(holder, { Name = "Fuse", Size = UDim2.fromScale(0.06, 0.22), Position = UDim2.fromScale(0.7, 0.0), Color = hex("#C8A27A"), Radius = 2, Rotation = 30, Z = 5 })
	Art.box(holder, { Name = "Spark", Size = UDim2.fromScale(0.22, 0.22), Position = UDim2.fromScale(0.77, -0.1), Color = hex("#FFC400"), Radius = UDim.new(0.5, 0), Stroke = 2, StrokeColor = hex("#FF6715"), Z = 6 })
	return holder
end

-- The spark's flicker / the flyer's flame, every frame (t = seconds).
function Art.flicker(f: Frame, t: number)
	local spark = f:FindFirstChild("Spark") :: Frame?
	if spark then
		local k = 0.18 + 0.08 * math.sin(t * 31)
		spark.Size = UDim2.fromScale(k, k)
		spark.BackgroundColor3 = if math.sin(t * 17) > 0 then hex("#FFC400") else hex("#FFF2A8")
	end
	local flame = f:FindFirstChild("Flame") :: Frame?
	if flame then
		local k = 0.2 + 0.08 * math.sin(t * 37)
		flame.Size = UDim2.fromScale(k, 0.34)
		flame.BackgroundColor3 = if math.sin(t * 23) > 0 then hex("#FFB21E") else hex("#FFE58A")
	end
end

-- A flying drill (Spike Dash, at head height: roll under it). Faces left (at you).
function Art.flyer(parent: Instance): Frame
	local holder = Art.box(parent, { Name = "Flyer", Transparency = 1, Z = 9 })
	local red = hex("#E8452C")
	Art.box(holder, { Name = "Flame", Anchor = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.86, 0.5), Size = UDim2.fromScale(0.22, 0.34), Color = hex("#FFB21E"), Radius = 3, Z = 4 })
	rect(holder, 0.74, 0.02, 0.14, 0.3, hex("#2B2C35"), 5, { Rotation = -20, Radius = 2 }) -- fins
	rect(holder, 0.74, 0.68, 0.14, 0.3, hex("#2B2C35"), 5, { Rotation = 20, Radius = 2 })
	local body = rect(holder, 0.3, 0.14, 0.58, 0.72, red, 6, { Radius = 5, Stroke = 2, StrokeColor = hex("#3A0E0A"), Gradient = seq(shade(red, 0.3), shade(red, -0.25)) })
	rect(body, 0.08, 0.1, 0.84, 0.16, Color3.new(1, 1, 1), 7, { Transparency = 0.6, Radius = 2 })
	-- an angry eye
	local eye = Art.box(body, { Name = "Eye", Size = UDim2.fromScale(0.24, 0.46), Position = UDim2.fromScale(0.32, 0.56), Color = Color3.new(1, 1, 1), Radius = UDim.new(0.5, 0), Z = 7 })
	Art.box(eye, { Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.35, 0.6), Color = hex("#0E0E14"), Radius = UDim.new(0.5, 0), Z = 8 })
	Art.box(body, { Size = UDim2.fromScale(0.34, 0.12), Position = UDim2.fromScale(0.34, 0.26), Rotation = 18, Color = hex("#1E0806"), Radius = 2, Z = 8 })
	-- the drill: stepped metal slices to a point, light / dark (a spiral)
	local slices = { { 0.24, 0.62 }, { 0.17, 0.46 }, { 0.1, 0.32 }, { 0.03, 0.18 } }
	for i, s in slices do
		local c = if i % 2 == 1 then hex("#D7DCE6") else hex("#8D94A6")
		rect(holder, s[1], 0.5 - s[2] / 2, 0.075, s[2], c, 6, { Stroke = 1, StrokeColor = hex("#2F3442") })
	end
	return holder
end

--[[
	A drill pillar (Drone Flight): stacked stone blocks with glowing ore bands, a riveted
	metal collar and a stepped drill bit at the end facing the gap. The holder is always
	100 units tall and `w` wide (its content never stretches): a top pillar is placed with
	its bottom at the gap's top (anchor 0.5, 1), a bottom one with its top at the gap's
	bottom (anchor 0.5, 0); the rest runs off the field. `top` = it hangs from the top.
]]
function Art.pillar(parent: Instance, top: boolean, w: number, variant: string?): Frame
	local holder = Art.box(parent, { Name = "Pillar", Anchor = Vector2.new(0.5, if top then 1 else 0), Transparency = 1, Z = 6 })
	local H = 100
	local night = variant == "night"
	local stone, stone2, mortar = hex("#8C8A96"), hex("#7A7886"), hex("#3A3846")
	if variant == "dusk" then
		stone, stone2, mortar = hex("#C08A6A"), hex("#A8765C"), hex("#3A2228")
	elseif night then
		stone, stone2, mortar = hex("#5E6080"), hex("#54566F"), hex("#22233A")
	end
	-- u = units from the gap end; returns the holder's 0..1 y of that point
	local function yAt(u: number, h: number): number
		return if top then (H - u - h) / H else u / H
	end
	local function band(u: number, h: number, x: number, bw: number, c: Color3, z: number, p: any?): Frame
		return rect(holder, x / w, yAt(u, h), bw / w, h / H, c, z, p)
	end
	-- the column (64 units from the gap end: the most a pillar ever shows)
	band(9, 64, 0.6, w - 1.2, mortar, 3, { Stroke = 2, StrokeColor = Art.Outline })
	local u, row = 9.4, 0
	while u < 72 do
		if row % 4 == 2 then
			-- an ore band: dark rock, glowing ore pixels
			band(u, 5, 1, w - 2, hex("#2A2536"), 3)
			for i = 1, 2 do
				local c = ORES[(row + i) % #ORES + 1]
				local ox = if i == 1 then w * 0.25 else w * 0.62
				band(u + 0.9, 3.2, ox - 1.2, 3.2, c, 3, { Transparency = 0.6, Radius = 3 })
				band(u + 1.7, 1.6, ox - 0.4, 1.6, c, 3)
			end
		else
			local c = if row % 2 == 0 then stone else stone2
			local g = seq(shade(c, 0.14), shade(c, -0.14))
			if row % 2 == 0 then
				band(u, 5, 1, w / 2 - 1.3, c, 3, { Gradient = g, GradientRotation = 0 })
				band(u, 5, w / 2 + 0.3, w / 2 - 1.3, c, 3, { Gradient = g, GradientRotation = 0 })
			else
				band(u, 5, 1, w * 0.25 - 0.6, c, 3, { Gradient = g, GradientRotation = 0 })
				band(u, 5, w * 0.25 + 0.6, w * 0.5 - 1.2, c, 3, { Gradient = g, GradientRotation = 0 })
				band(u, 5, w * 0.75, w * 0.25 - 1, c, 3, { Gradient = g, GradientRotation = 0 })
			end
		end
		u += 5.6
		row += 1
	end
	-- the collar: riveted metal, a little wider than the column
	band(6, 3.6, -0.8, w + 1.6, hex("#B7BDC9"), 4, { Stroke = 2, StrokeColor = Art.Outline, Gradient = seq(hex("#E6EAF0"), hex("#7D8494")), GradientRotation = 0 })
	for i = 1, 3 do
		band(7.3, 1, w * i / 4 - 0.5, 1, hex("#4A5060"), 4)
	end
	-- the drill bit: stepped slices to a point, light / dark (a spiral)
	local steps = { { 4.6, 0.72 }, { 3.2, 0.52 }, { 1.8, 0.34 }, { 0.4, 0.16 } }
	for i, s in steps do
		local bw = w * s[2]
		band(s[1], 1.6, (w - bw) / 2, bw, if i % 2 == 1 then hex("#D7DCE6") else hex("#8D94A6"), 4, { Stroke = 1, StrokeColor = hex("#2F3442") })
	end
	return holder
end

-- The drone: MinigameConfig.DroneImage (a detailed icon), with a spinning propeller blur on top.
function Art.drone(parent: Instance): Frame
	local holder = Art.box(parent, { Name = "Drone", Transparency = 1, Z = 10 })
	local img = Instance.new("ImageLabel")
	img.Name = "Art"
	img.BackgroundTransparency = 1
	img.Image = MinigameConfig.DroneImage
	img.ScaleType = Enum.ScaleType.Fit
	img.Size = UDim2.fromScale(1.35, 1.35)
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.ZIndex = 6
	img.Parent = holder
	Art.box(holder, { Name = "Prop", Size = UDim2.fromScale(0.9, 0.08), Position = UDim2.fromScale(0.5, -0.12), Color = Color3.new(1, 1, 1), Transparency = 0.45, Radius = UDim.new(0.5, 0), Z = 7 })
	return holder
end

-- The propeller blur's spin, every frame.
function Art.spin(drone: Frame, t: number)
	local prop = drone:FindFirstChild("Prop") :: Frame?
	if prop then
		prop.Size = UDim2.fromScale(0.25 + 0.65 * math.abs(math.sin(t * 40)), 0.08)
	end
end

-- A soft glow behind an item: two faint rings of its colour (Art.pulse breathes it).
function Art.halo(parent: Instance, color: Color3): Frame
	local h = Art.box(parent, { Name = "Halo", Size = UDim2.fromScale(2, 2), Color = color, Transparency = 0.84, Radius = UDim.new(0.5, 0), Z = 3 })
	Art.box(h, { Name = "Inner", Size = UDim2.fromScale(0.7, 0.7), Color = shade(color, 0.3), Transparency = 0.72, Radius = UDim.new(0.5, 0), Z = 3 })
	return h
end

function Art.pulse(item: Frame, t: number)
	local h = item:FindFirstChild("Halo") :: Frame?
	if h then
		local k = 1.85 + 0.18 * math.sin(t * 5)
		h.Size = UDim2.fromScale(k, k)
	end
end

-- A cut crystal: a square turned 45°, a light facet and a sparkle.
local function crystal(holder: Frame, color: Color3, rainbow: boolean?)
	local body = Art.box(holder, {
		Size = UDim2.fromScale(0.72, 0.72),
		Rotation = 45,
		Color = color,
		Radius = UDim.new(0.12, 0),
		Stroke = 2,
		StrokeColor = shade(color, -0.65),
		Gradient = if rainbow then RAINBOW else seq(shade(color, 0.4), shade(color, -0.25)),
		GradientRotation = if rainbow then 0 else 45,
		Z = 4,
	})
	rect(body, 0.12, 0.12, 0.36, 0.36, Color3.new(1, 1, 1), 5, { Transparency = 0.3, Radius = UDim.new(0.2, 0) })
	rect(body, 0.52, 0.52, 0.36, 0.36, shade(color, -0.35), 5, { Transparency = 0.4, Radius = UDim.new(0.2, 0) })
end

-- An ore nugget: a lumpy cluster of three rounded chunks with shine pixels.
local function nugget(holder: Frame, color: Color3)
	local dark = shade(color, -0.55)
	local function lump(x, y, w, h, k)
		rect(holder, x, y, w, h, color, 4, { Stroke = 2, StrokeColor = dark, Radius = UDim.new(0.3, 0), Gradient = seq(shade(color, k), shade(color, -0.25)) })
	end
	lump(0.1, 0.22, 0.46, 0.44, 0.35)
	lump(0.44, 0.16, 0.42, 0.42, 0.45)
	lump(0.18, 0.42, 0.66, 0.42, 0.25)
	rect(holder, 0.24, 0.3, 0.12, 0.09, Color3.new(1, 1, 1), 5, { Transparency = 0.15 })
	rect(holder, 0.58, 0.24, 0.09, 0.07, Color3.new(1, 1, 1), 5, { Transparency = 0.3 })
	rect(holder, 0.5, 0.62, 0.14, 0.08, dark, 5, { Transparency = 0.35 })
end

-- A falling gem (Gem Catch): low values are ore nuggets, high ones cut crystals; with a halo.
function Art.drop(parent: Instance, gem: any): Frame
	local holder = Art.box(parent, { Name = "Gem", Transparency = 1, Z = 10 })
	Art.halo(holder, gem.Color)
	if (gem.Value or 1) >= 5 then
		crystal(holder, gem.Color, gem.Rainbow)
	else
		nugget(holder, gem.Color)
	end
	return holder
end

--[[ Pops: "+5" labels that rise and fade (pooled) ]]

local Pops = {}
Pops.__index = Pops
Art.Pops = Pops

function Pops.new(parent: Instance, field: any)
	local self = setmetatable({ parent = parent, field = field, live = {}, free = {} }, Pops)
	for _ = 1, 8 do
		table.insert(self.free, self:make())
	end
	return self
end

function Pops:make(): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Art.Font
	label.TextScaled = true
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.ZIndex = 12
	label.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Art.Outline
	stroke.Parent = label
	label.Parent = self.parent
	return label
end

function Pops:add(text: string, x: number, y: number, color: Color3?)
	local label = table.remove(self.free)
	if not label then
		local oldest = table.remove(self.live, 1)
		label = oldest.label
	end
	label.Text = text
	label.TextColor3 = color or hex("#FFD23F")
	label.Visible = true
	table.insert(self.live, { label = label, x = x, y = y, t = 0 })
end

function Pops:step(dt: number)
	for i = #self.live, 1, -1 do
		local p = self.live[i]
		p.t += dt
		local k = math.min(1, p.t / 0.7)
		local eased = 1 - (1 - k) * (1 - k)
		self.field:place(p.label, p.x, p.y - 9 * eased, 18, 8)
		p.label.TextTransparency = k
		local stroke = p.label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = k
		end
		if k >= 1 then
			p.label.Visible = false
			table.remove(self.live, i)
			table.insert(self.free, p.label)
		end
	end
end

--[[ The dice icon (React) ]]

-- props: Size, tint, transparency (from Kit.Icon), Rotation
function Art.Dice(props: any)
	local pips: any = {}
	for i, p in { { 0.27, 0.27 }, { 0.73, 0.27 }, { 0.5, 0.5 }, { 0.27, 0.73 }, { 0.73, 0.73 } } do
		pips["P" .. i] = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(p[1], p[2]),
			Size = UDim2.fromScale(0.2, 0.2),
			BackgroundColor3 = hex("#6A1FC2"),
			BorderSizePixel = 0,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end
	return e("Frame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
	}, {
		Aspect = e("UIAspectRatioConstraint", {}),
		Face = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.82, 0.82),
			Rotation = props.Rotation or -12,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0.22, 0) }),
			Stroke = e("UIStroke", { Thickness = 3, Color = hex("#2A0A57"), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Gradient = e("UIGradient", { Color = seq(Color3.new(1, 1, 1), hex("#DCCBFF")), Rotation = 90 }),
			Pips = e(Kit.React.Fragment, nil, pips),
		}),
	})
end

--[[ A card's picture: the game's own scene, still ]]

Art.Variant = { SpikeDash = "day", DroneFlight = "dusk", GemCatch = "night" }

function Art.preview(gameId: string, frame: Frame, thumbnail: string, w: number, h: number, g: any)
	frame:ClearAllChildren()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local W = math.clamp(100 * w / math.max(1, h), 60, 400)
	local field = Field.new(frame, W)
	local function img(x, y, iw, ih)
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.Image = thumbnail
		i.ScaleType = Enum.ScaleType.Fit
		i.AnchorPoint = Vector2.new(0.5, 1)
		i.ZIndex = 10
		i.Parent = frame
		field:place(i, x, y, iw, ih)
		return i
	end
	if gameId == "SpikeDash" then
		local ground = 76
		Art.scene(frame, field, "day", ground):Render(30, 0)
		img(W * 0.22, ground + 2, 34, 40)
		local s = Art.spikes(frame, 2, 12)
		field:place(s, W * 0.62, ground, 24, Art.spikeH(12))
		local b = Art.bomb(frame)
		field:place(b, W * 0.86, ground - 7, 14, 14)
		local f = Art.flyer(frame)
		field:place(f, W * 0.66, ground - 30, 22, 13)
	elseif gameId == "DroneFlight" then
		local ground = 90
		Art.scene(frame, field, "dusk", ground):Render(60, 0)
		for i, x in { 0.5, 0.86 } do
			local gapY = if i == 1 then 40 else 54
			local up = Art.pillar(frame, true, 16, "dusk")
			field:place(up, W * x, gapY - 18, 16, 100)
			local down = Art.pillar(frame, false, 16, "dusk")
			field:place(down, W * x, gapY + 18, 16, 100)
		end
		local d = Art.drone(frame)
		field:place(d, W * 0.22, 44, 22, 18)
		d.Rotation = -10
	else
		local ground = 84
		Art.scene(frame, field, "night", ground):Render(10, 0)
		local gems = (g and g.Gems) or {}
		for i, gem in gems do
			local d = Art.drop(frame, gem)
			field:place(d, W * (0.1 + (i - 1) * 0.16), 14 + ((i * 37) % 4) * 11, 14, 14)
		end
		local b = Art.bomb(frame)
		field:place(b, W * 0.9, 56, 14, 14)
		img(W * 0.5, ground + 2, 32, 42)
	end
end

return Art
