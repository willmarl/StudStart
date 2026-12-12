--[[
	The Dev Gallery's layout, PURE (the Lune checks run all of it): one display per item in rows
	far off the map's side, each a plinth with the model seated on it and a board beside it
	with the item's icon, name and id; the camera framing for each display; the tour's timeline
	(the contact sheet's recording).

	  GalleryLayout.ORIGIN                  the floor's front-middle (world studs); x {{originX}}
	  GalleryLayout.CELL                    studs per display, both ways ({{cell}})
	  GalleryLayout.places(n) -> { { x, z } }   each display's plinth centre, gallery-local
	  GalleryLayout.floor(n) -> { w, d, cz }    the floor (covers every display; cz its centre z)
	  GalleryLayout.PLINTH                  { w, h }: the plinth's side and height (its top is
	                                        the floor's top + h)
	  GalleryLayout.fits(size) -> boolean   a model of this size fits its cell's plinth
	  GalleryLayout.extents(model) -> (lo, hi)?   the world box of what draws in it
	  GalleryLayout.seat(model, at: Vector3)   moves the model (every part, anchored) so the
	                                        bottom of what draws sits on `at` and its middle is over it
	  GalleryLayout.frame(lo, hi, aspect, fovDeg) -> (eye, look)   a 3/4 front view that fits
	                                        the model in the left 62% of the screen (the tour's icon
	                                        panel takes the right)
	  GalleryLayout.TOUR                    { slate, hold, lead, page }: seconds; items a page
	  GalleryLayout.tour(n) -> ({ { kind = "slate" | "item", i?, at, dur } }, total)
	      red slate, item 1, red slate, item 2, ..., item n, red slate (the sheet tool cuts at
	      the slates, so no clock has to match)
	  GalleryLayout.pages(n) -> number      tour pages for n items (Studio's video_capture stops
	                                        at 30 s: a page of 12 films in 28 s)
	  GalleryLayout.page(n, p) -> (from, to)    the items on page p (clamped to 1..pages)

	Models face -Z (Roblox's LookVector): the camera looks at their front from -Z (and a little
	from +X), the board stands on their left (-X: on the screen's right, from the front, where
	it never hides the model), the label floats in front.
]]

local GalleryLayout = {}

GalleryLayout.ORIGIN = { x = tonumber("{{originX}}") or 4000, y = 20, z = 0 }
GalleryLayout.CELL = tonumber("{{cell}}") or 24
GalleryLayout.PER_ROW = 8
GalleryLayout.PLINTH = { w = 10, h = 0.6 }
GalleryLayout.BOARD = { w = 6, h = 6, dx = -8.5 } -- the icon board: its size, and its x from the plinth's centre (the model's left)
GalleryLayout.TOUR = { slate = 0.6, hold = 1.6, lead = 1.0, page = 12 }

function GalleryLayout.places(n: number): { { x: number, z: number } }
	local out = {}
	local C, R = GalleryLayout.CELL, GalleryLayout.PER_ROW
	for i = 1, n do
		local col, row = (i - 1) % R, (i - 1) // R
		table.insert(out, { x = (col - (math.min(n, R) - 1) / 2) * C, z = 20 + row * C })
	end
	return out
end

function GalleryLayout.floor(n: number): { w: number, d: number, cz: number }
	local C, R = GalleryLayout.CELL, GalleryLayout.PER_ROW
	local rows = math.max(1, math.ceil(n / R))
	local w = math.max(1, math.min(n, R)) * C + 24
	-- (from the front edge, z 0, where a dev arrives, to a cell past the last row)
	local d = 20 + rows * C + 4
	return { w = w, d = d, cz = d / 2 }
end

-- A model this size stands on its plinth without hanging over the board or its neighbours.
function GalleryLayout.fits(size: Vector3): boolean
	return size.X <= GalleryLayout.CELL - GalleryLayout.BOARD.w - 3 and size.Z <= GalleryLayout.CELL - 6
end

local function boxOf(p: any): (Vector3, Vector3)
	local cf, h = p.CFrame, p.Size / 2
	if p.ClassName == "Part" and p.Shape == Enum.PartType.Ball then
		local r = math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2
		return cf.Position - Vector3.new(r, r, r), cf.Position + Vector3.new(r, r, r)
	end
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local e = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
	return cf.Position - e, cf.Position + e
end

local function parts(model: Instance): { any }
	local out = {}
	if model:IsA("BasePart") then
		table.insert(out, model)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- The world box of the model's drawing parts (Transparency < 0.99), or nil when nothing draws.
function GalleryLayout.extents(model: Instance): (Vector3?, Vector3?)
	local lo, hi = nil, nil
	for _, p in parts(model) do
		if p.Transparency < 0.99 then
			local a, b = boxOf(p)
			lo = if lo then Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) else a
			hi = if hi then Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) else b
		end
	end
	return lo, hi
end

-- Moves every part (anchored: a gallery model never falls) so the bottom of what draws is on
-- `at` and the box's middle is over it. Moves parts, not the pivot: Lune's Model has no PivotTo.
function GalleryLayout.seat(model: Instance, at: Vector3)
	local lo, hi = GalleryLayout.extents(model)
	if not (lo and hi) then
		return
	end
	local shift = Vector3.new(at.X - (lo.X + hi.X) / 2, at.Y - lo.Y, at.Z - (lo.Z + hi.Z) / 2)
	for _, p in parts(model) do
		p.Anchored = true
		p.CFrame = p.CFrame + shift
	end
end

-- The camera for one display: from the front-right and a little above, far enough that the
-- model's bounding sphere fits the screen's height and the left 62% of its width; the camera is
-- slid right so the model sits in that left part.
function GalleryLayout.frame(lo: Vector3, hi: Vector3, aspect: number, fovDeg: number): (Vector3, Vector3)
	local centre = (lo + hi) / 2
	local radius = math.max((hi - lo).Magnitude / 2, 0.5)
	local tv = math.tan(math.rad(fovDeg) / 2)
	local th = tv * aspect
	-- the visible half-height and the usable half-width (0.62 of the screen) at distance 1
	local fit = math.min(tv, th * 0.62)
	local dist = radius / fit * 1.15
	local dir = Vector3.new(0.55, 0.42, -1).Unit
	local eye = centre + dir * dist
	-- slide right along the camera's right so the centre lands at 31% of the width
	local fwd = (centre - eye).Unit
	local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
	local slide = right * (dist * th * 0.38)
	return eye + slide, centre + slide
end

function GalleryLayout.tour(n: number): ({ any }, number)
	local T = GalleryLayout.TOUR
	local out = {}
	local t = T.lead
	for i = 1, n do
		table.insert(out, { kind = "slate", at = t, dur = T.slate })
		t += T.slate
		table.insert(out, { kind = "item", i = i, at = t, dur = T.hold })
		t += T.hold
	end
	table.insert(out, { kind = "slate", at = t, dur = T.slate })
	t += T.slate
	return out, t
end

function GalleryLayout.pages(n: number): number
	return math.max(1, math.ceil(n / GalleryLayout.TOUR.page))
end

function GalleryLayout.page(n: number, p: number): (number, number)
	local k = math.clamp(math.floor(p), 1, GalleryLayout.pages(n))
	local from = (k - 1) * GalleryLayout.TOUR.page + 1
	return from, math.min(n, from + GalleryLayout.TOUR.page - 1)
end

return GalleryLayout
