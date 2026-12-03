--[[
	Spike Dash: an endless side-scrolling runner (its look: MinigameSkin.SpikeDash). Your avatar
	(UI/Minigames/Avatar, side view) runs along the ground:
	  jump        Space, W, Up, gamepad A, a tap / click on the field; once more in the air
	              (a double jump, DoubleJump), then a press just before landing is buffered
	  dash / roll S, Down, Ctrl, gamepad X, the touch Roll button: in the air a straight dash
	              down (DashFall) that rolls on landing; on the ground a roll (RollTime) at
	              RollScale of your height, under the flyers
	Obstacles (the skin's hazards: row, ball, flyer): a row of 1-3 spikes, a ball (a bomb), and
	from FlyerFrom seconds a flyer at head height (roll under it, or clear it with a well-timed
	double jump). A hit costs one
	of 3 hearts and gives Invulnerable seconds of flashing safety; no hearts = game over.
	It speeds up (Config/Minigames SpikeDash.Speed). Score = distance x Points: the run's
	speed is a time-only curve (jumps, rolls and hits never change it), the same curve the
	server clamps with (MinigameMath.maxScore).

	Fair by construction: obstacles are spaced by the jump's air time (or the roll, the
	longer) + Reaction (+ a random Spread) at the current speed, so every one can be cleared;
	the hitboxes are a share (Hitbox) of what's drawn. Nothing is created while it runs:
	obstacles come from a pool, the scene's layers slide (Art.scene).
]]

local Features = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Features"):WaitForChild("minigames")
local MinigameMath = require(Features:WaitForChild("MinigameMath"))
local Skin = require(Features:WaitForChild("MinigameSkin"))

local Art = require(script.Parent.Art)
local Avatar = require(script.Parent.Avatar)

local SpikeDash = {}
SpikeDash.__index = SpikeDash

local BUFFER = 0.14 -- seconds a too-early jump is kept for the landing

function SpikeDash.new(canvas: Frame, g: any, rng: Random)
	local self = setmetatable({}, SpikeDash)
	self.g, self.rng = g, rng
	self.t, self.dist, self.score, self.dead, self.anim = 0, 0, 0, false, 0
	self.lives, self.safe = g.Lives, 0
	self.y, self.vy, self.ground, self.buffer = 0, 0, true, 0
	self.jumps, self.dashing, self.roll = 0, false, 0
	self.obstacles = {}
	self.nextAt = g.Speed.Start * g.FirstAt + g.Player.X
	local world = Art.box(canvas, { Name = "World", Anchor = Vector2.new(0, 0), Position = UDim2.fromScale(0, 0), Transparency = 1, Z = 1 })
	self.world = world
	self.field = Art.Field.new(canvas)
	local skin = Skin.of("SpikeDash") or {}
	local hz = skin.hazards or {}
	self.scene = Art.scene(world, self.field, skin, g.Ground)
	self.pool = Art.Pool.new(function(key: any)
		if key == "bomb" then
			return Art.make(hz.ball or "bomb", world)
		elseif key == "flyer" then
			return Art.make(hz.flyer or "rocket", world)
		end
		return Art.make(hz.row or "spikes", world, { n = key, unit = g.SpikeW })
	end)
	for _, key in { 1, 2, 3, "bomb", "flyer" } do
		self.pool:warm(key, 2)
	end
	self.pops = Art.Pops.new(world, self.field)
	self.avatar = Avatar.new(world, "side")
	self.avatar:Set("idle")
	self:Render(0)
	return self
end

function SpikeDash:speed(): number
	return MinigameMath.speedAt(self.g.Speed, self.t)
end

-- The run's first input (it only starts the run).
function SpikeDash:Begin()
	self.avatar:Set("run", 1)
end

function SpikeDash:Input(kind: string, _value: any)
	if self.dead then
		return
	end
	local g = self.g
	if kind == "press" then
		if self.ground then
			self.roll = 0
			self.avatar:Roll(false)
			self.vy, self.ground, self.jumps, self.dashing = -g.Jump, false, 1, false
			self.avatar:Set("air")
		elseif self.jumps < 2 then
			self.vy, self.jumps, self.dashing = -g.DoubleJump, 2, false -- (the double jump)
			self.avatar:Set("air")
			self.avatar:Land() -- (a little squash: it reads as a kick off the air)
		else
			self.buffer = BUFFER
		end
	elseif kind == "dash" then
		if self.ground then
			self.roll = g.RollTime
			self.avatar:Roll(true)
		else
			self.vy = math.max(self.vy, g.DashFall)
			self.dashing, self.buffer = true, 0
		end
	end
end

local function spawn(self)
	local g, rng = self.g, self.rng
	local o: any = { pos = self.nextAt }
	-- the mix gets meaner the longer you last (MinigameMath.spikeMix): more flyers and bombs,
	-- less spare room between obstacles
	local spread, bombShare, flyerShare = MinigameMath.spikeMix(g, self.t)
	if self.t >= g.FlyerFrom and rng:NextNumber() < flyerShare then
		o.kind, o.key, o.w, o.h = "flyer", "flyer", g.Flyer.W, g.Flyer.H
	elseif rng:NextNumber() < bombShare then
		o.kind, o.key, o.w, o.h = "bomb", "bomb", g.BombSize, g.BombSize
	else
		o.kind = "spike"
		o.key = if self.t < 12 then rng:NextInteger(1, 2) else rng:NextInteger(1, 3)
		o.w, o.h = o.key * g.SpikeW, Art.spikeH(g.SpikeW)
	end
	o.frame = self.pool:get(o.key)
	table.insert(self.obstacles, o)
	-- the next one: the jump's air time (or the roll) + Reaction (+ Spread) at the current speed
	local air = math.max(2 * g.Jump / g.Gravity, g.RollTime)
	local gap = self:speed() * (air + g.Reaction + rng:NextNumber() * spread)
	self.nextAt += o.w + gap
end

-- An obstacle's hit band (heights over the ground, the hitbox's share of what's drawn).
local function band(g: any, o: any): (number, number)
	if o.kind == "flyer" then
		local half = o.h * g.Hitbox / 2
		return g.Flyer.Y - half, g.Flyer.Y + half
	elseif o.kind == "spike" then
		return 0, o.h * 0.85
	end
	return 0, o.h * g.Hitbox
end
SpikeDash.band = band

function SpikeDash:hit(o: any, x: number)
	self.lives -= 1
	self.safe = self.g.Invulnerable
	o.hit = true
	self.pops:add("-1", x, self.g.Ground - 26, Color3.fromHex("#FF5C5C"))
	if self.lives <= 0 then
		self.dead = true
		self.roll = 0
		self.avatar:Roll(false)
		self.avatar:Set("idle")
	end
end

function SpikeDash:Step(dt: number)
	if self.dead then
		return
	end
	local g = self.g
	local speed = self:speed()
	self.dist += speed * dt -- (the speed at the step's start: never past the server's curve)
	self.t += dt
	self.score = math.floor(self.dist * g.Points)
	-- the jump, the double jump and the dash down
	if not self.ground then
		self.vy += g.Gravity * dt
		self.y -= self.vy * dt
		if self.y <= 0 then
			self.y, self.vy, self.ground, self.jumps = 0, 0, true, 0
			self.avatar:Land()
			if self.dashing then
				self.dashing = false
				self.roll = g.RollTime -- (a dash down lands in a roll)
				self.avatar:Roll(true)
			elseif self.buffer > 0 then
				self.buffer = 0
				self.vy, self.ground, self.jumps = -g.Jump, false, 1
			end
		end
	end
	self.buffer = math.max(0, self.buffer - dt)
	if self.roll > 0 then
		self.roll -= dt
		if self.roll <= 0 then
			self.roll = 0
			self.avatar:Roll(false)
		end
	end
	self.safe = math.max(0, self.safe - dt)
	self.avatar:Set(if self.ground then "run" else "air", 0.8 + speed / g.Speed.Max * 0.9)
	-- obstacles in, out, and the hit test
	local field = self.field
	while self.nextAt - self.dist < field.W + 20 do
		spawn(self)
	end
	local px, pw = g.Player.X, g.Player.W * g.Hitbox
	local ph = g.Player.H * (if self.roll > 0 then g.RollScale else 1) * g.Hitbox
	for i = #self.obstacles, 1, -1 do
		local o = self.obstacles[i]
		local x = px + (o.pos - self.dist) + o.w / 2 -- (its centre on screen)
		if x + o.w < -10 then
			self.pool:put(o.key, o.frame)
			table.remove(self.obstacles, i)
			continue
		end
		if not o.hit and self.safe <= 0 then
			local lo, hi = band(g, o)
			if math.abs(x - px) < (pw + o.w * g.Hitbox) / 2 and self.y < hi and self.y + ph > lo then
				self:hit(o, x)
				if self.dead then
					break
				end
			end
		end
	end
	self:Render(dt)
end

function SpikeDash:Render(dt: number?)
	local field, g = self.field, self.g
	local step = dt or 0
	field:update()
	local W = field.W
	self.anim += step
	self.scene:Render(self.dist, self.anim)
	self.avatar:Step(step)
	for _, o in self.obstacles do
		local left = g.Player.X + (o.pos - self.dist)
		local f = o.frame
		if o.kind == "bomb" then
			field:place(f, left + o.w / 2, g.Ground - o.h / 2, o.w, o.h)
			Art.animate(f, self.anim + o.pos)
		elseif o.kind == "flyer" then
			local bob = math.sin((self.anim + o.pos) * 7) * 0.5
			field:place(f, left + o.w / 2, g.Ground - g.Flyer.Y + bob, o.w, o.h)
			Art.animate(f, self.anim + o.pos)
		else
			field:place(f, left + o.w / 2, g.Ground, o.w, o.h)
		end
	end
	local a = self.avatar.frame
	local h = g.Player.H * (if self.roll > 0 then g.RollScale else 1)
	a.Position = UDim2.fromScale(g.Player.X / W, (g.Ground - self.y) / 100)
	a.Size = UDim2.fromScale(g.Player.W / W, h / 100)
	a.Visible = self.safe <= 0 or math.floor(self.safe * 10) % 2 == 0 -- (flashing safety after a hit)
	self.pops:step(step)
end

function SpikeDash:Destroy()
	self.avatar:Destroy()
	self.world:Destroy()
end

return SpikeDash
