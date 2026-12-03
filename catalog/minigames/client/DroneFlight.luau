--[[
	Drone Flight: a flappy game (its look: MinigameSkin.DroneFlight: the flyer is its `player`
	kind, the pillars its `pillar` hazard). The flyer falls with gravity; press (tap, click,
	Space, W, Up, gamepad A) to fly up through the gaps between the pillars; S / Down / Ctrl
	(gamepad X, the touch Dive button) dives: straight to Dive falling speed. One crash ends it
	(no hearts). The run's first input is a free flap, so nobody drops before their first tap.

	Pillars stand at fixed distances along the flight (FirstAt, then every Spacing units: the
	same rule the server clamps the score with, MinigameMath.maxScore), so the score never
	depends on the screen's width or on how you fly. Score = pillars passed. It speeds up
	and the gaps narrow (Speed, Gap); a gap's middle moves at most GapStep from the last one.
	The top is a ceiling (it stops you, it doesn't kill); the ground does.
	Pillars come from a pool (two of each warmed up front), the scene's layers slide.
]]

local Features = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Features"):WaitForChild("minigames")
local MinigameMath = require(Features:WaitForChild("MinigameMath"))
local Skin = require(Features:WaitForChild("MinigameSkin"))

local Art = require(script.Parent.Art)

local DroneFlight = {}
DroneFlight.__index = DroneFlight

function DroneFlight.new(canvas: Frame, g: any, rng: Random)
	local self = setmetatable({}, DroneFlight)
	self.g, self.rng = g, rng
	self.t, self.dist, self.score, self.dead = 0, 0, 0, false
	self.y, self.vy, self.anim, self.started = 46, 0, 0, false
	self.pillars = {}
	self.nextPillar = 1
	self.lastGap = 48
	local world = Art.box(canvas, { Name = "World", Anchor = Vector2.new(0, 0), Position = UDim2.fromScale(0, 0), Transparency = 1, Z = 1 })
	self.world = world
	self.field = Art.Field.new(canvas)
	local skin = Skin.of("DroneFlight") or {}
	local pillar = (skin.hazards and skin.hazards.pillar) or "pillar"
	self.scene = Art.scene(world, self.field, skin, g.Ground)
	local pal = Art.palette(skin)
	self.pool = Art.Pool.new(function(key: any)
		return Art.make(pillar, world, { top = key == "up", w = g.PillarW, pal = pal })
	end)
	self.pool:warm("up", 5)
	self.pool:warm("down", 5)
	local kind, spec = Art.flyer(skin)
	self.drone = Art.make(kind, world, spec)
	self:Render(0)
	return self
end

-- The run's first input: a free flap.
function DroneFlight:Begin()
	self.started = true
	self.vy = -self.g.Flap
end

function DroneFlight:Input(kind: string)
	if self.dead then
		return
	end
	if kind == "press" then
		self.vy = -self.g.Flap
	elseif kind == "dash" then
		self.vy = math.max(self.vy, self.g.Dive)
	end
end

local function addPillar(self)
	local g, rng = self.g, self.rng
	local k = self.nextPillar
	self.nextPillar += 1
	local gap = MinigameMath.gapAt(g, self.t)
	local lo, hi = g.GapRange[1], g.GapRange[2]
	local mid = math.clamp(self.lastGap + rng:NextNumber(-MinigameMath.gapStepAt(g, self.t), MinigameMath.gapStepAt(g, self.t)), math.max(lo, gap / 2 + 4), math.min(hi, g.Ground - gap / 2 - 4))
	self.lastGap = mid
	table.insert(self.pillars, {
		pos = g.FirstAt + (k - 1) * g.Spacing, -- (where it stands along the flight: it passes the drone when dist reaches it)
		top = mid - gap / 2,
		bottom = mid + gap / 2,
		up = self.pool:get("up"),
		down = self.pool:get("down"),
	})
end

function DroneFlight:Step(dt: number)
	if self.dead then
		return
	end
	local g = self.g
	self.dist += MinigameMath.speedAt(g.Speed, self.t) * dt
	self.t += dt
	self.vy = math.min(self.vy + g.Gravity * dt, math.max(g.MaxFall, self.vy))
	self.y += self.vy * dt
	local half = g.Drone.H / 2
	if self.y - half < g.Ceiling then
		self.y, self.vy = g.Ceiling + half, math.max(0, self.vy)
	end
	local field = self.field
	local x0 = g.Drone.X
	while g.FirstAt + (self.nextPillar - 1) * g.Spacing - self.dist < field.W + 20 do
		addPillar(self)
	end
	local hw, hh = g.Drone.W * g.Hitbox / 2, g.Drone.H * g.Hitbox / 2
	for i = #self.pillars, 1, -1 do
		local p = self.pillars[i]
		local x = x0 + (p.pos - self.dist)
		if x < -g.PillarW then
			self.pool:put("up", p.up)
			self.pool:put("down", p.down)
			table.remove(self.pillars, i)
			continue
		end
		if math.abs(x - x0) < g.PillarW / 2 + hw and (self.y - hh < p.top or self.y + hh > p.bottom) then
			self.dead = true
		end
	end
	-- pillars passed: every one whose spot the flight has reached (MinigameMath.maxScore's rule)
	self.score = if self.dist >= g.FirstAt then math.floor((self.dist - g.FirstAt) / g.Spacing) + 1 else 0
	if self.y + hh >= g.Ground then
		self.y = g.Ground - hh
		self.dead = true
	end
	self:Render(dt)
end

function DroneFlight:Render(dt: number)
	local field, g = self.field, self.g
	field:update()
	self.anim += dt
	self.scene:Render(self.dist, self.anim)
	for _, p in self.pillars do
		local x = g.Drone.X + (p.pos - self.dist)
		field:place(p.up, x, p.top, g.PillarW, 100)
		field:place(p.down, x, p.bottom, g.PillarW, 100)
	end
	-- the flyer: tilted by its speed, a hover bob while waiting, its rotor spinning
	local bob = if self.started then 0 else math.sin(self.anim * 3) * 2
	field:place(self.drone, g.Drone.X, self.y + bob, g.Drone.W, g.Drone.H)
	self.drone.Rotation = math.clamp(self.vy * 0.3, -22, 40)
	Art.animate(self.drone, self.anim)
end

function DroneFlight:Destroy()
	self.world:Destroy()
end

return DroneFlight
