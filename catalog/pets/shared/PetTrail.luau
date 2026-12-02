--[[
	The maths of pets following their owner, PURE (ported from HarvestHex's Shared/PetMath; the
	client's PetFollow draws with it, the checks test it).
	- The trail: the owner leaves breadcrumbs as they walk; pet i walks `slot(i)` studs back
	  along them, a little to one side, so pets follow your path round corners instead of cutting
	  across. A critically damped spring on top keeps the motion smooth (no snapping, no
	  overshoot).
	- budget(): which owners get their pets drawn when the server is full (nearest first).
	Web analogy: a selector + a layout function, kept apart from the view.
]]

local PetTrail = {}

PetTrail.step = 0.6 -- a breadcrumb every 0.6 studs walked
PetTrail.length = 26 -- studs of trail kept
PetTrail.firstGap = 3.6 -- the first pet's distance behind you
PetTrail.gapStep = 2.0 -- each next pet's extra distance
PetTrail.side = 1.1 -- pets alternate this far left / right of the path
PetTrail.snapDistance = 40 -- farther than this from the owner (a teleport, a respawn): snap

-- How far back along the trail pet i (1-based) walks, and its side offset.
function PetTrail.slot(i: number): (number, number)
	local gap = PetTrail.firstGap + (i - 1) * PetTrail.gapStep
	local side = if i % 2 == 1 then -PetTrail.side else PetTrail.side
	if i == 1 then
		side *= 0.4 -- the first pet walks almost in your footsteps
	end
	return gap, side
end

-- Adds the owner's position to a trail (newest first) when they moved far enough; trims it.
function PetTrail.push(trail: { Vector3 }, pos: Vector3): boolean
	local head = trail[1]
	if head and (Vector3.new(pos.X - head.X, 0, pos.Z - head.Z)).Magnitude < PetTrail.step then
		return false
	end
	table.insert(trail, 1, pos)
	local keep = math.ceil(PetTrail.length / PetTrail.step) + 2
	while #trail > keep do
		table.remove(trail)
	end
	return true
end

-- The point `dist` studs back along [owner, trail[1], trail[2], ...] (flat XZ) and the path's
-- direction there (pointing toward the owner). A short trail extends straight back along `facing`.
function PetTrail.along(trail: { Vector3 }, owner: Vector3, dist: number, facing: Vector3): (Vector3, Vector3)
	local prev = owner
	local left = dist
	local dir = Vector3.new(facing.X, 0, facing.Z)
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
	for _, p in trail do
		local seg = Vector3.new(prev.X - p.X, 0, prev.Z - p.Z)
		local len = seg.Magnitude
		if len > 1e-4 then
			if len >= left then
				local u = seg / len
				return Vector3.new(prev.X - u.X * left, owner.Y, prev.Z - u.Z * left), u
			end
			left -= len
			dir = seg / len
		end
		prev = p
	end
	return Vector3.new(prev.X - dir.X * left, owner.Y, prev.Z - dir.Z * left), dir
end

-- Pet i's target: back along the trail, then `side` studs to the right of the path.
function PetTrail.target(trail: { Vector3 }, owner: Vector3, i: number, facing: Vector3): (Vector3, Vector3)
	local gap, side = PetTrail.slot(i)
	local p, dir = PetTrail.along(trail, owner, gap, facing)
	local right = Vector3.new(-dir.Z, 0, dir.X)
	return p + right * side, dir
end

-- A critically damped spring step: the new position and velocity. omega ~ 1 / response time.
function PetTrail.spring(pos: Vector3, vel: Vector3, target: Vector3, omega: number, dt: number): (Vector3, Vector3)
	local x = pos - target
	local exp = math.exp(-omega * dt)
	local tmp = (vel + x * omega) * dt
	local newVel = (vel - tmp * omega) * exp
	local newPos = target + (x + tmp) * exp
	return newPos, newVel
end

-- Turns angle a toward b by at most rate*dt (radians, the shortest way round).
function PetTrail.turn(a: number, b: number, rate: number, dt: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	local stepMax = rate * dt
	return a + math.clamp(d, -stepMax, stepMax)
end

-- Which owners get pets drawn: owners = { { key, dist, count } }. The nearest first until
-- `maxPets` pets are drawn; owners past `maxDist` never. Returns a set { [key] = true }.
function PetTrail.budget(owners: { any }, maxPets: number, maxDist: number): { [any]: boolean }
	local sorted = table.clone(owners)
	table.sort(sorted, function(a, b)
		return a.dist < b.dist
	end)
	local out, used = {}, 0
	for _, o in sorted do
		if o.count > 0 and o.dist <= maxDist and used + o.count <= maxPets then
			out[o.key] = true
			used += o.count
		end
	end
	return out
end

return PetTrail
