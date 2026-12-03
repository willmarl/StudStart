--[[
	Gem Catch (its look: MinigameSkin.GemCatch: each gem's pickup kind and colour, the drop
	hazard). Gems fall from the sky, glowing (a soft halo), slowly at first, with angry bombs
	among them; move your avatar (front view, turning the way it walks) along the ground:
	  keys   A/D, the arrows, the d-pad or the left thumbstick (MoveSpeed)
	  drag   a finger or the mouse held on the field: it walks to under the pointer (at up
	         to DragSpeed), as long as you hold
	Catch gems for their points (MinigameConfig GemCatch.Gems: rarer = more), dodge the bombs: a bomb costs one of 3 hearts
	(then a second of flashing safety), none left = game over. Missed gems cost nothing.
	Drops come at the times MinigameMath's recurrence gives (FirstAt, then spawnEvery), so the
	server's clamp counts the same drops (how you move never adds any). Faster falls, more
	drops and more bombs over time. Items come from a pool (by gem / bomb), nothing is made
	while it runs.
]]

local Features = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Features"):WaitForChild("minigames")
local MinigameMath = require(Features:WaitForChild("MinigameMath"))
local Skin = require(Features:WaitForChild("MinigameSkin"))

local Art = require(script.Parent.Art)
local Avatar = require(script.Parent.Avatar)

local GemCatch = {}
GemCatch.__index = GemCatch

function GemCatch.new(canvas: Frame, g: any, rng: Random)
	local self = setmetatable({}, GemCatch)
	self.g, self.rng = g, rng
	self.t, self.score, self.dead, self.lives, self.anim = 0, 0, false, g.Lives, 0
	self.axis, self.safe, self.target = 0, 0, nil :: number?
	self.items = {}
	self.nextDrop = g.FirstAt
	local world = Art.box(canvas, { Name = "World", Anchor = Vector2.new(0, 0), Position = UDim2.fromScale(0, 0), Transparency = 1, Z = 1 })
	self.world = world
	self.field = Art.Field.new(canvas)
	self.x = self.field.W / 2
	local skin = Skin.of("GemCatch") or {}
	local drop = (skin.hazards and skin.hazards.drop) or "bomb"
	self.scene = Art.scene(world, self.field, skin, g.Player.Y)
	self.colors = {}
	for _, gem in g.Gems do
		local _, spec = Art.pickup(gem.Id)
		self.colors[gem.Id] = spec.color:Lerp(Color3.new(1, 1, 1), 0.3) -- (its "+n" pop)
	end
	self.pool = Art.Pool.new(function(key: any)
		if key == "bomb" then
			return Art.make(drop, world)
		end
		local kind, spec = Art.pickup(key)
		return Art.make(kind, world, spec)
	end)
	self.pool:warm("bomb", 3)
	for _, gem in g.Gems do
		self.pool:warm(gem.Id, if gem.Weight >= 10 then 4 else 2)
	end
	self.pops = Art.Pops.new(world, self.field)
	self.avatar = Avatar.new(world, "front")
	self.avatar:Set("idle")
	self:Render(0)
	return self
end

-- The run's first input moves you too.
function GemCatch:Begin(kind: string, value: any)
	self:Input(kind, value)
end

function GemCatch:Input(kind: string, value: any)
	if kind == "axis" then
		self.axis = math.clamp(tonumber(value) or 0, -1, 1)
	elseif kind == "drag" then
		self.target = if type(value) == "number" then value else nil
	end
end

local function pickGem(g: any, rng: Random): any
	local total = 0
	for _, gem in g.Gems do
		total += gem.Weight
	end
	local r = rng:NextNumber() * total
	for _, gem in g.Gems do
		r -= gem.Weight
		if r <= 0 then
			return gem
		end
	end
	return g.Gems[1]
end

local function drop(self, at: number)
	local g, rng = self.g, self.rng
	local W = self.field.W
	local bomb = rng:NextNumber() < MinigameMath.bombShare(g, at)
	local item: any = {
		x = rng:NextNumber(g.ItemSize, W - g.ItemSize),
		y = -g.ItemSize,
		vy = MinigameMath.speedAt(g.Fall, at),
		bomb = bomb,
		born = at,
	}
	if bomb then
		item.key = "bomb"
	else
		item.gem = pickGem(g, rng)
		item.key = item.gem.Id
	end
	item.frame = self.pool:get(item.key)
	table.insert(self.items, item)
end

function GemCatch:Step(dt: number)
	if self.dead then
		return
	end
	local g = self.g
	self.t += dt
	-- drops on the shared schedule (MinigameMath: s_k+1 = s_k + spawnEvery(s_k))
	while self.nextDrop <= self.t do
		drop(self, self.nextDrop)
		self.nextDrop += MinigameMath.spawnEvery(g, self.nextDrop)
	end
	local field = self.field
	local W = field.W
	local half = g.Player.W / 2
	local dir = self.axis
	if self.target then
		-- a drag: walk to under the pointer
		local dx = math.clamp(self.target, half, W - half) - self.x
		local stepMax = g.DragSpeed * dt
		self.x += math.clamp(dx, -stepMax, stepMax)
		dir = if math.abs(dx) > 0.6 then math.sign(dx) else 0
	else
		self.x += self.axis * g.MoveSpeed * dt
	end
	self.x = math.clamp(self.x, half, W - half)
	self.avatar:Face(if dir > 0.1 then 1 elseif dir < -0.1 then -1 else 0)
	self.avatar:Set(if math.abs(dir) > 0.1 then "run" else "idle", 1.2)
	self.safe = math.max(0, self.safe - dt)
	-- catches: the avatar's top half (Hitbox of it) meets the item
	local cw = g.Player.W * g.Hitbox / 2 + g.ItemSize * 0.35
	local top = g.Player.Y - g.Player.H
	local mid = g.Player.Y - g.Player.H * 0.45
	for i = #self.items, 1, -1 do
		local it = self.items[i]
		it.y += it.vy * dt
		local caught = math.abs(it.x - self.x) < cw and it.y + g.ItemSize * 0.35 > top and it.y - g.ItemSize * 0.35 < mid
		if caught then
			if it.bomb then
				if self.safe <= 0 then
					self.lives -= 1
					self.safe = g.Invulnerable
					self.pops:add("-1", it.x, it.y, Color3.fromHex("#FF5C5C"))
					if self.lives <= 0 then
						self.dead = true
						self.avatar:Set("idle")
					end
				end
			else
				self.score += it.gem.Value
				self.pops:add(`+{it.gem.Value}`, it.x, it.y, self.colors[it.gem.Id])
			end
			self.pool:put(it.key, it.frame)
			table.remove(self.items, i)
		elseif it.y > 100 + g.ItemSize then
			self.pool:put(it.key, it.frame)
			table.remove(self.items, i)
		end
	end
	self:Render(dt)
end

function GemCatch:Render(dt: number)
	local field, g = self.field, self.g
	field:update()
	local W = field.W
	self.anim += dt
	self.scene:Render(self.x * 0.3, self.anim, 0) -- (the sky drifts as you walk; the ground stays put)
	self.avatar:Step(dt)
	for _, it in self.items do
		field:place(it.frame, it.x, it.y, g.ItemSize, g.ItemSize)
		if it.bomb then
			it.frame.Rotation = math.sin((self.anim - it.born) * 4) * 12
		end
		Art.animate(it.frame, self.anim + it.born)
	end
	local a = self.avatar.frame
	a.Position = UDim2.fromScale(self.x / W, g.Player.Y / 100)
	a.Size = UDim2.fromScale(g.Player.W / W, g.Player.H / 100)
	-- a second of flashing safety after a bomb
	a.Visible = self.safe <= 0 or math.floor(self.safe * 10) % 2 == 0
	self.pops:step(dt)
end

function GemCatch:Destroy()
	self.avatar:Destroy()
	self.world:Destroy()
end

return GemCatch
