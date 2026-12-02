--!strict
-- StudKit/Core/Geometry
-- Pure maths for the 3D and map components (unit-tested in Lune):
--   camera framing for Primitives/ModelView (fit a bounding box into a square view)
--   axial hexagon grids for Components/HexMap (flat-top, screen y down; redblobgames maths)

local Geometry = {}

--------------------------------------------------------------------------------
-- Camera framing
--------------------------------------------------------------------------------

-- Unit look direction for a yaw / pitch (degrees). Yaw 0 looks at the model's front (-Z):
-- the camera sits in front (-Z) and above, looking back toward the model.
function Geometry.lookDirection(yawDeg: number, pitchDeg: number): Vector3
	local yaw, pitch = math.rad(yawDeg), math.rad(pitchDeg)
	local from = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	return -from
end

-- Camera distance from the box centre so every corner of a box of `extents` fits the view.
-- look = unit vector from the camera toward the centre; fill = share of the view to use.
function Geometry.fitDistance(extents: Vector3, look: Vector3, fovDeg: number, aspect: number?, fill: number?): number
	local back = -look
	local right = Vector3.yAxis:Cross(back)
	if right.Magnitude < 1e-4 then
		right = Vector3.xAxis
	end
	right = right.Unit
	local up = back:Cross(right).Unit
	local tanV = math.tan(math.rad(fovDeg) / 2)
	local tanH = tanV * (aspect or 1)
	local f = fill or 0.9
	local need = 0
	local h = extents / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local c = Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
				local x, y, z = c:Dot(right), c:Dot(up), c:Dot(back)
				need = math.max(need, z + math.abs(x) / (tanH * f), z + math.abs(y) / (tanV * f))
			end
		end
	end
	return need
end

--------------------------------------------------------------------------------
-- Hex grids (axial q, r; flat-top; `size` = centre-to-corner radius)
--------------------------------------------------------------------------------

local SQRT3 = math.sqrt(3)

-- Clockwise from straight up: N, NE, SE, S, SW, NW.
Geometry.hexDirections = { { 0, -1 }, { 1, -1 }, { 1, 0 }, { 0, 1 }, { -1, 1 }, { -1, 0 } }

function Geometry.hexToPixel(q: number, r: number, size: number): (number, number)
	return size * 1.5 * q, size * SQRT3 * (r + q / 2)
end

function Geometry.hexRound(q: number, r: number): (number, number)
	local s = -q - r
	local rq, rr, rs = math.round(q), math.round(r), math.round(s)
	local dq, dr, ds = math.abs(rq - q), math.abs(rr - r), math.abs(rs - s)
	if dq > dr and dq > ds then
		rq = -rr - rs
	elseif dr > ds then
		rr = -rq - rs
	end
	-- (+ 0 turns -0 into 0: math.round(-0.2) is -0, and "1,-0" must name the same hex as "1,0")
	return rq + 0, rr + 0
end

-- A hex's table key ("q,r"), the same for -0 and 0.
function Geometry.hexKey(q: number, r: number): string
	return string.format("%d,%d", q, r)
end

-- The hex under a pixel (inverse of hexToPixel, rounded to the nearest hex).
function Geometry.hexFromPixel(x: number, y: number, size: number): (number, number)
	local q = (2 / 3 * x) / size
	local r = (-1 / 3 * x + SQRT3 / 3 * y) / size
	return Geometry.hexRound(q, r)
end

-- The hex (q, r) under a screen point, for a map drawn at `centre` (the map's screen
-- centre), panned by `pan` design px, zoomed by `zoom`, through a UI scale of `scale`
-- (screen px per design px). `point` and `centre` must be in the same space: an
-- InputObject's Position and a GuiObject's AbsolutePosition both are (they exclude the
-- topbar inset, whatever the ScreenGui's IgnoreGuiInset), so never add the inset.
function Geometry.hexAtPoint(point: Vector2, centre: Vector2, pan: Vector2, zoom: number, scale: number, size: number): (number, number)
	local x = (point.X - centre.X - pan.X * scale) / (zoom * scale)
	local y = (point.Y - centre.Y - pan.Y * scale) / (zoom * scale)
	return Geometry.hexFromPixel(x, y, size)
end

-- The screen point at the centre of hex (q, r) (the inverse of hexAtPoint).
function Geometry.hexScreenCentre(q: number, r: number, centre: Vector2, pan: Vector2, zoom: number, scale: number, size: number): Vector2
	local x, y = Geometry.hexToPixel(q, r, size)
	return Vector2.new(centre.X + (pan.X + x * zoom) * scale, centre.Y + (pan.Y + y * zoom) * scale)
end

function Geometry.hexDistance(q1: number, r1: number, q2: number, r2: number): number
	local dq, dr = q1 - q2, r1 - r2
	return (math.abs(dq) + math.abs(dr) + math.abs(dq + dr)) / 2
end

-- Every hex within `radius` steps of the centre.
function Geometry.hexSpiral(radius: number): { { number } }
	local out = {}
	for q = -radius, radius do
		for r = math.max(-radius, -q - radius), math.min(radius, -q + radius) do
			table.insert(out, { q, r })
		end
	end
	return out
end

-- Zoom about a screen point: the point under `around` stays put. Returns the new pan.
-- pan = canvas centre offset from the map centre (px); around is relative to the map centre.
function Geometry.zoomAbout(pan: Vector2, around: Vector2, oldZoom: number, newZoom: number): Vector2
	local rel = around - pan
	return pan + rel - rel * (newZoom / oldZoom)
end

return Geometry
