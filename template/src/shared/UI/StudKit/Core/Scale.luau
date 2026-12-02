--!strict
-- StudKit/Core/Scale
-- Design canvas is 1080 px tall. Everything is authored in those px and multiplied by one
-- UIScale = viewportHeight / 1080, with a touch floor so tap targets stay >= 52 pt.
-- The math functions are pure (unit-tested in Lune); the `read*` helpers touch services.

local Scale = {}

Scale.CANVAS_HEIGHT = 1080
Scale.TOUCH_FLOOR = 52 / 108 -- a 108 px nav button never renders under 52 pt on touch
Scale.DESKTOP_FLOOR = 0.5
Scale.MAX = 1.5

export type Insets = { left: number, top: number, right: number, bottom: number }
export type Device = "desktop" | "tablet" | "phone"

-- UIScale for a viewport (in screen px / pt).
function Scale.compute(viewport: Vector2, touch: boolean?): number
	local s = viewport.Y / Scale.CANVAS_HEIGHT
	local floor = if touch then Scale.TOUCH_FLOOR else Scale.DESKTOP_FLOOR
	return math.clamp(s, floor, Scale.MAX)
end

-- The design-space size of the viewport after scaling (what layouts should fit into).
function Scale.designSize(viewport: Vector2, scale: number): Vector2
	return Vector2.new(viewport.X / scale, viewport.Y / scale)
end

-- Device class from the viewport: phones are short in landscape, tablets are touch + taller.
function Scale.device(viewport: Vector2, touch: boolean?): Device
	local short = math.min(viewport.X, viewport.Y)
	if touch and short < 500 then
		return "phone"
	elseif touch then
		return "tablet"
	elseif short < 500 then
		return "phone"
	end
	return "desktop"
end

-- How many whole screen px a design-px stroke draws at a UI scale. `keep` (0..1) stops strokes
-- shrinking with the UI below that scale: with keep = 1 a 3 px outline stays 3 screen px in a small
-- window (game 4's strokes are fixed pixels) and still grows on a big screen.
function Scale.strokePx(px: number, scale: number, minPx: number?, keep: number?): number
	if px <= 0 then
		return 0
	end
	return math.max(minPx or 1, math.floor(px * math.max(scale, keep or 0) + 0.5))
end

-- A stroke width in design px that renders as whole screen px (Scale.strokePx) under the UIScale.
-- FRACTIONAL: only for float properties (UIStroke.Thickness, which UIScale multiplies). Never put
-- it in a UDim offset: offsets are whole numbers, so 2.84 truncates to 2 (that was the "missing
-- outline" bug; use Scale.whole for offsets).
function Scale.crisp(px: number, scale: number, minPx: number?, keep: number?): number
	local screen = Scale.strokePx(px, scale, minPx, keep)
	return screen / scale
end

-- A whole design px offset (UDim offsets are integers) that renders as close as possible to the
-- stroke's screen px. For layout insets next to UIStroke-drawn edges.
function Scale.whole(px: number, scale: number, minPx: number?, keep: number?): number
	local screen = Scale.strokePx(px, scale, minPx, keep)
	if screen <= 0 then
		return 0
	end
	return math.max(1, math.floor(screen / scale + 0.5))
end

-- Pixel strokes that should NOT grow or shrink with the UI (game 4 keeps 3 raw px).
-- Returns the design-px thickness that renders as `screenPx` after UIScale.
function Scale.fixed(screenPx: number, scale: number): number
	return screenPx / scale
end

-- Merge the Roblox topbar inset and device safe-area insets (all in screen px) into one
-- design-px inset rect, adding the layout edge margins.
function Scale.safeRect(viewport: Vector2, scale: number, topbar: number, device: Insets?, edge: Insets?): Insets
	local d = device or { left = 0, top = 0, right = 0, bottom = 0 }
	local e = edge or { left = 18, top = 12, right = 18, bottom = 18 }
	return {
		left = d.left / scale + e.left,
		top = math.max(topbar, d.top) / scale + e.top,
		right = d.right / scale + e.right,
		bottom = d.bottom / scale + e.bottom,
	}
end

-- Is a design-space rect (x, y, w, h) inside the touch thumbstick zone or jump-button zone?
-- Used by layout checks and the gallery overlay. The jump zone is in raw px: pass `scale` so it
-- is converted to design px (without it the raw numbers are used as design px, as before).
function Scale.hitsTouchZones(
	rect: { x: number, y: number, w: number, h: number },
	design: Vector2,
	layout: any,
	scale: number?
): boolean
	local thumb = layout.thumbZone
	local thumbRight = design.X * thumb.width
	local thumbTop = design.Y * thumb.fromY
	if rect.x < thumbRight and rect.y + rect.h > thumbTop then
		return true
	end
	local s = scale or 1
	local small = if scale then Scale.smallTouch(design * s, layout) else design.Y < 900
	local jump = if small and layout.jumpZoneSmall then layout.jumpZoneSmall else layout.jumpZone
	if rect.x + rect.w > design.X - jump.X / s and rect.y + rect.h > design.Y - jump.Y / s then
		return true
	end
	return false
end

-- Roblox draws the small touch controls (70 px jump, 74 px stick) when the viewport's short side
-- is at most 500 px, the big ones above that.
function Scale.smallTouch(viewport: Vector2, layout: any?): boolean
	local limit = if layout and layout.smallTouchMax then layout.smallTouchMax else 500
	return math.min(viewport.X, viewport.Y) <= limit
end

export type Rect = { x: number, y: number, w: number, h: number }

--[[
	touchZones(viewport, scale, layout, opts?) -> { thumb: Rect, jump: Rect? } in design px
	Where the touch controls sit AT REST (the resting thumbstick ring bottom-left, the jump
	button bottom-right), measured in Studio's Device Simulator, each grown to its screen corner
	plus a margin (layout.thumbRest / thumbRestLarge / jumpZoneSmall / jumpZone, raw px).
	A window, its action row or a panel must not overlap these (MenuLayout.clearOfZones).
	opts.jump = false when the game has no jump (JumpPower 0 hides Roblox's button).
	(The wider layout.thumbZone is where a walking thumb drags the stick: HUD rules use that.)
]]
function Scale.touchZones(viewport: Vector2, scale: number, layout: any, opts: any?): { thumb: Rect, jump: Rect? }
	local o = opts or {}
	local small = Scale.smallTouch(viewport, layout)
	local design = Scale.designSize(viewport, scale)
	local thumbRaw: Vector2 = if small
		then (layout.thumbRest or Vector2.new(120, 110))
		else (layout.thumbRestLarge or Vector2.new(220, 200))
	local jumpRaw: Vector2 = if small
		then (layout.jumpZoneSmall or Vector2.new(110, 110))
		else (layout.jumpZone or Vector2.new(180, 220))
	local tw, th = math.ceil(thumbRaw.X / scale), math.ceil(thumbRaw.Y / scale)
	local out: any = { thumb = { x = 0, y = design.Y - th, w = tw, h = th } }
	if o.jump ~= false then
		local jw, jh = math.ceil(jumpRaw.X / scale), math.ceil(jumpRaw.Y / scale)
		out.jump = { x = design.X - jw, y = design.Y - jh, w = jw, h = jh }
	end
	return out
end

--------------------------------------------------------------------------------
-- Service readers (Roblox only)
--------------------------------------------------------------------------------

function Scale.readTouch(): boolean
	local UserInputService = game:GetService("UserInputService")
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	if ok and preferred ~= nil then
		return preferred == (Enum :: any).PreferredInput.Touch
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Scale.readViewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1920, 1080)
end

function Scale.readTopbarInset(): number
	local GuiService = game:GetService("GuiService")
	local ok, rect = pcall(function()
		return (GuiService :: any).TopbarInset
	end)
	if ok and rect then
		return rect.Max.Y
	end
	return 58
end

-- Where Roblox's own top-left buttons end (screen px; 0 when unknown).
function Scale.readTopbarLeft(): number
	local GuiService = game:GetService("GuiService")
	local ok, rect = pcall(function()
		return (GuiService :: any).TopbarInset
	end)
	if ok and rect then
		return rect.Min.X
	end
	return 0
end

return Scale
