-- StudKit/Components/SpinWheel
-- The prize wheel (docs/MENUS.md M6, 4.15): equal slices labelled with their REAL chance, the
-- rarest prize resting under the pointer, a gold rim, a hub and a pointer at the top. No window:
-- it is a full-screen toy (close floats outside, the Spin CTA and the countdown go under it).
-- The result always comes from the server: set `target` (a slice index) and change `spinKey`;
-- the wheel turns 5-6 times and eases out (Quart Out, `duration` s) onto that slice, ticking
-- (`tick` sound) as each slice passes the pointer, then calls onDone(target). Reduced motion:
-- it jumps there. Labels on the lower half turn 180 degrees about themselves, so every name,
-- picture and chance reads upright (MenuLayout.uprightTurn).
-- Drawn without images (Core/MenuLayout.paint): each slice paints a half-disc with a hard
-- UIGradient edge inside two non-rotating clipping halves, so the wheel turns by recomputing
-- the slices' angles, never by rotating a frame (ClipsDescendants ignores rotated frames).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local Color = require(script.Parent.Parent.Core.Color)
local Format = require(script.Parent.Parent.Core.Format)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

local NAVY = Color3.fromHex("#0D1032")
-- opaque on the gradient's far half: rotation r covers screen angles [r, r + 180)
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.499, 1),
	NumberSequenceKeypoint.new(0.501, 0),
	NumberSequenceKeypoint.new(1, 0),
})
local RIM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FFE27A")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFB31F")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#E07A00")),
})

-- neighbouring slices never share a hue
local DEFAULT_HUES = { "orange", "cyan", "purple", "gold", "blue", "pink", "lime", "red" }

local function easeOutQuart(a: number): number
	local b = 1 - a
	return 1 - b * b * b * b
end

--[[
	props:
	  segments    { { name, percent, image?, variant? } } equal slices, clockwise from the top;
	              percent is the REAL chance shown on the slice ("1%"); variant its colour
	              ("rainbow" for the single best prize)
	  target      the slice the server picked
	  spinKey     change it to spin to `target`
	  duration    seconds (default 4.5); turns (default 5)
	  onDone(i)   when it stops
	  rest        the slice under the pointer at rest (default the rarest)
	  size        diameter in design px (default 640)
	  labels      (optional) where each slice's name, art and chance sit: { name = { r, size },
	              art = { r, size }, chance = { r, size, min?, width } }, r = distance from the
	              centre and size = text / art size, both as shares of `size` (min: the chance's
	              smallest TextSize in design px). Default: name 0.4 / 0.054, art 0.255 / 0.15,
	              chance 0.14 / 0.042 (width 0.2)
	  rimBack     (optional) an element drawn behind the slices INSTEAD of the gold rim (inside a
	              full-size frame: draw past scale 1 to show beyond the wheel's edge)
	  rimFront    (optional) an element drawn over the slices' edge, under the hub and the pointer
	  pointer     (optional) an element INSTEAD of the red diamond pointer (a full-size frame)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local DEFAULT_LABELS = {
	name = { r = 0.4, size = 0.054 },
	art = { r = 0.255, size = 0.15 },
	chance = { r = 0.14, size = 0.042, width = 0.2 },
}
local function SpinWheel(props: any)
	local theme = Provider.useTheme()
	local crisp = Provider.useCrisp()
	local segments = props.segments or {}
	local n = math.max(1, #segments)
	local len = MenuLayout.sliceAngle(n)
	local S = props.size or 640
	local restOffset = if props.rest then MenuLayout.centreOffset(n, props.rest) else MenuLayout.restOffset(segments)
	local offset, setOffset = React.useBinding(restOffset)
	local anim = React.useRef({ active = false, from = restOffset, to = restOffset, start = 0, last = restOffset })
	local onDone = React.useRef(props.onDone)
	onDone.current = props.onDone

	React.useEffect(function()
		if props.spinKey == nil or props.target == nil then
			return
		end
		local a = anim.current
		local final = MenuLayout.spinTarget(n, props.target, a.last, props.turns or 5, math.random() * 2 - 1)
		if Motion.reduced() then
			a.last = final
			setOffset(final)
			if onDone.current then
				onDone.current(props.target)
			end
			return
		end
		a.from = a.last
		a.to = final
		a.start = os.clock()
		a.active = true
		a.target = props.target
	end, { props.spinKey } :: { any })

	Motion.useFrame(function(_, now)
		local a = anim.current
		if not a.active then
			return
		end
		local t = (now - a.start) / (props.duration or 4.5)
		local off
		if t >= 1 then
			a.active = false
			off = a.to
		else
			off = a.from + (a.to - a.from) * easeOutQuart(t)
		end
		-- a tick each time a slice edge passes the pointer
		if math.floor(off / len) ~= math.floor(a.last / len) then
			Sound.play("tick")
		end
		a.last = off
		setOffset(off)
		if not a.active and onDone.current then
			onDone.current(a.target)
		end
	end, true)

	-- one paint per offset, shared by every slice's bindings
	local memo = { offset = nil :: number?, paint = nil :: any }
	local function paintAt(off: number)
		if memo.offset ~= off then
			memo.offset = off
			memo.paint = MenuLayout.paint(n, off)
		end
		return memo.paint
	end

	local function sliceFill(seg: any, i: number): (Color3, ColorSequence?)
		if seg.variant == "rainbow" then
			return Color3.new(1, 1, 1), Color.sequence(Color.RAINBOW, false)
		end
		local slab = theme:slab(seg.variant or DEFAULT_HUES[(i - 1) % #DEFAULT_HUES + 1])
		return slab.base, nil
	end

	local halves: any = {}
	for _, half in { { "right", 0.5 }, { "left", 0 } } do
		local name, x = half[1], half[2]
		local discs: any = {}
		for i, seg in segments do
			local base, rainbow = sliceFill(seg, i)
			discs["S" .. i] = e("Frame", {
				Position = UDim2.fromScale(if name == "right" then -1 else 0, 0),
				Size = UDim2.fromScale(2, 1),
				BackgroundColor3 = base,
				BorderSizePixel = 0,
				Visible = offset:map(function(off)
					return paintAt(off)[name][i].visible
				end),
				ZIndex = offset:map(function(off)
					return paintAt(off)[name][i].z
				end),
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				Gradient = e("UIGradient", {
					Transparency = HALF,
					Color = rainbow,
					Rotation = offset:map(function(off)
						return paintAt(off)[name][i].rotation
					end),
				}),
			})
		end
		halves[name] = e("Frame", {
			Position = UDim2.fromScale(x, 0),
			Size = UDim2.fromScale(0.5, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
		}, discs)
	end

	-- spokes, labels, art and chances turn with the wheel
	local deco: any = {}
	local labels = props.labels or DEFAULT_LABELS
	local L = {
		name = labels.name or DEFAULT_LABELS.name,
		art = labels.art or DEFAULT_LABELS.art,
		chance = labels.chance or DEFAULT_LABELS.chance,
	}
	local nameSize = math.floor(S * L.name.size)
	local pctSize = math.max(L.chance.min or 0, math.floor(S * L.chance.size))
	for i, seg in segments do
		local startAngle = (i - 1) * len
		deco["Spoke" .. i] = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Rotation = offset:map(function(off)
				return startAngle + off
			end),
			ZIndex = 3,
		}, {
			Bar = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0, math.max(4, math.floor(S * 0.01)), 0.5, 0),
				BackgroundColor3 = NAVY,
				BorderSizePixel = 0,
			}),
		})
		local chord = 2 * (S * (L.name.r - 0.04)) * math.sin(math.rad(math.min(len, 120) / 2))
		-- each text and picture turns about its own centre on the lower half (upright, not upside down)
		local upright = offset:map(function(off)
			return MenuLayout.uprightTurn(startAngle + len / 2 + off)
		end)
		deco["Label" .. i] = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Rotation = offset:map(function(off)
				return startAngle + len / 2 + off
			end),
			ZIndex = 4,
		}, {
			Name = e(StrokedText, {
				Text = string.upper(seg.name or ""),
				TextSize = nameSize,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5 - L.name.r),
				Size = UDim2.fromOffset(math.floor(chord * 0.78), math.floor(nameSize * 2.3)),
				wrap = true,
				fit = true,
				ZIndex = 3,
				Rotation = upright,
			}),
			Art = if seg.image
				then e(Icon, {
					image = seg.image,
					size = math.floor(S * L.art.size),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5 - L.art.r),
					ZIndex = 2,
					Rotation = upright,
				})
				else nil,
			Chance = e(StrokedText, {
				Text = if seg.percent then Format.percent(seg.percent) else "",
				TextSize = pctSize,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5 - L.chance.r),
				Size = UDim2.fromOffset(math.floor(S * (L.chance.width or 0.2)), pctSize + 6),
				fit = true,
				ZIndex = 3,
				Rotation = upright,
			}),
		})
	end

	local function circle(name: string, scale: number, props2: any, children: any?)
		local p = {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(scale, scale),
			BorderSizePixel = 0,
		}
		for k, v in props2 do
			p[k] = v
		end
		local kids = children or {}
		kids.Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) })
		return e("Frame", p, kids)
	end
	local edge = crisp(5, 2)

	return e("Frame", {
		Size = UDim2.fromOffset(S, S),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Rim = if props.rimBack
			then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 }, { Back = props.rimBack })
			else circle("Rim", 1.09, { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1 }, {
				Gradient = e("UIGradient", { Color = RIM, Rotation = 90 }),
				Stroke = e("UIStroke", { Color = NAVY, Thickness = edge, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			}),
		-- (a game's own rim over the slices' edge: over the wheel, under the hub and the pointer)
		RimFront = if props.rimFront
			then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, { Front = props.rimFront })
			else nil,
		Wheel = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, {
			Right = halves.right,
			Left = halves.left,
			Deco = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, deco),
			Ring = circle("Ring", 1, { BackgroundTransparency = 1, ZIndex = 5 }, {
				Stroke = e("UIStroke", { Color = NAVY, Thickness = edge, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			}),
		}),
		Hub = circle("Hub", 0.15, { BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, {
			Gradient = e("UIGradient", { Color = RIM, Rotation = 90 }),
			Stroke = e("UIStroke", { Color = NAVY, Thickness = edge, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		}),
		-- the pointer: a red diamond whose lower tip dips into the wheel (or the game's own)
		Pointer = if props.pointer
			then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 7 }, { Custom = props.pointer })
			else e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, -math.floor(S * 0.03)),
				Size = UDim2.fromOffset(math.floor(S * 0.085), math.floor(S * 0.085)),
				Rotation = 45,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				ZIndex = 7,
			}, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
				Gradient = e("UIGradient", { Color = theme:slab("danger").fill, Rotation = 45 }),
				Stroke = e("UIStroke", { Color = NAVY, Thickness = edge, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			}),
	})
end

return SpinWheel
