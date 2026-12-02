-- StudKit/Components/Badge
-- Frame-breaking tags and badges. Every polished widget has one overhang: use these on corners.
--   kind "tag"  plate-less gradient text, tilted ("OP!", "BEST!", "1 FREE", "KEEP LEVELS!")
--   kind "dot"  round red notification badge ("!", "3") centred on a corner
--   kind "pill" small slab with a short word ("NEW", "x2", "LIMITED")
--   kind "source" where an item comes from, in place of a price it can't have ("Daily Reward",
--               "Wheel prize"): pink gradient text, no plate, no tilt, no pulse (MENUS 1.16)
--   kind "stamp" a tilted framed word over a card ("SOLD OUT"): red text in a red frame
-- Tags and dots pulse gently (1.0 <-> 1.08 every 1.2 s) unless pulse = false.
-- Dots and pills play the "badge" sound when they appear (and when `notifyKey` changes).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Format = require(script.Parent.Parent.Core.Format)
local Hooks = require(script.Parent.Parent.Core.Hooks)

local e = React.createElement

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

-- a pill counting down to `countdownTo` (server time): it ticks ITSELF once a second, so the
-- HUD around it never re-renders for the clock; at zero it disappears
local CountdownPill
local Body

-- preset text styles per meaning
local TAG_STYLE = {
	hype = "hype", -- OP!
	best = "lime", -- BEST!, KEEP LEVELS!
	free = "lime", -- 1 FREE
	limited = "pink", -- LIMITED, 1,591/2,500 Remaining
	gold = "gold",
	new = "orange",
}

--[[
	props:
	  kind        "tag" | "dot" | "pill" | "source" | "stamp"   (default "tag")
	  text
	  style       textStyles key or TAG_STYLE key   (tag)
	  variant     slab variant                      (dot/pill; default "danger")
	  TextSize    number | token                    (tag default "md", dot/pill auto)
	  size        dot diameter / pill height (design px)
	  rotation    degrees (tag default -10)
	  pulse       default true for tag & dot
	  notify      play the "badge" sound on appear (default true for dot & pill, false for tag)
	  notifyKey   any value: the sound plays again when it changes ("READY" after "45%")
	  countdownTo (pill) a server time: the pill shows the time left and ticks itself each
	              second; `format(seconds) -> text` (default Format.clock), `now()` (default
	              workspace:GetServerTimeNow); nothing once it reaches zero
	  Position, AnchorPoint (default centre 0.5,0.5), ZIndex, LayoutOrder
]]
CountdownPill = function(props: any)
	local now = props.now or serverNow
	local fmt = props.format or Format.clock
	local left, setLeft = React.useState(function()
		return math.max(0, math.ceil(props.countdownTo - now()))
	end)
	React.useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do
				local l = math.max(0, math.ceil(props.countdownTo - now()))
				setLeft(l)
				if l <= 0 then
					break
				end
				-- wake just after the next whole second
				local frac = (props.countdownTo - now()) % 1
				task.wait(if frac > 0.02 then frac + 0.01 else 1)
			end
		end)
		return function()
			alive = false
		end
	end, { props.countdownTo, now } :: { any })
	if left <= 0 then
		return nil
	end
	local p = table.clone(props)
	p.countdownTo = nil
	p.format = nil
	p.now = nil
	p.text = fmt(left)
	return e(Body, p)
end

-- (a dispatcher without hooks: a countdown pill and a plain badge are different component
-- types, so a badge switching between them remounts instead of mixing hook lists)
local function Badge(props: any)
	if props.countdownTo ~= nil and props.kind == "pill" then
		return e(CountdownPill, props)
	end
	return e(Body, props)
end

Body = function(props: any)
	local theme = Provider.useTheme()
	local kind = props.kind or "tag"
	local pulseOn = props.pulse ~= false and kind ~= "pill" and kind ~= "source" and kind ~= "stamp"
	local pulse = Motion.usePulse(nil, nil, pulseOn)
	local wobble = Motion.useLoop(theme.motion.badgePulse.period * 2, pulseOn and kind == "tag", 0)
	local anchor = props.AnchorPoint or Vector2.new(0.5, 0.5)
	local notify = if props.notify ~= nil then props.notify else (kind == "dot" or kind == "pill")
	React.useEffect(function()
		if notify then
			Sound.play("badge")
		end
	end, { props.notifyKey } :: { any })

	if kind == "dot" then
		local d = props.size or 34
		return e(Surface, {
			variant = props.variant or "danger",
			size = "xs",
			radius = d / 2,
			lip = 2,
			studs = false,
			Size = UDim2.fromOffset(math.max(d, (#(props.text or "") - 1) * d * 0.45 + d), d),
			Position = props.Position,
			AnchorPoint = anchor,
			ZIndex = props.ZIndex or 6,
			LayoutOrder = props.LayoutOrder,
		}, {
			Scale = e("UIScale", { Scale = pulse }),
			Label = e(
				StrokedText,
				{ Text = props.text or "!", TextSize = math.floor(d * 0.72), strokeWidth = 2, drop = 1 }
			),
		})
	end

	if kind == "pill" then
		local h = props.size or 40
		local text = props.text or "NEW"
		local ts = math.floor(h * 0.6)
		return e(Surface, {
			variant = props.variant or "danger",
			size = "xs",
			radius = math.floor(h * 0.3),
			lip = 2,
			studs = false,
			Size = UDim2.fromOffset(math.floor(#text * ts * 0.68 + h * 0.6), h),
			Position = props.Position,
			AnchorPoint = anchor,
			Rotation = props.rotation,
			ZIndex = props.ZIndex or 6,
			LayoutOrder = props.LayoutOrder,
		}, {
			Label = e(StrokedText, { Text = text, TextSize = ts, strokeWidth = 2, drop = 1 }),
		})
	end

	if kind == "source" then
		return e(StrokedText, {
			Text = props.text or "",
			TextSize = props.TextSize or "sm",
			style = props.style or "pink",
			AutomaticSize = if props.Size then nil else Enum.AutomaticSize.XY,
			Size = props.Size,
			fit = props.Size ~= nil,
			Position = props.Position,
			AnchorPoint = anchor,
			ZIndex = props.ZIndex or 6,
			LayoutOrder = props.LayoutOrder,
			Rotation = props.rotation,
		})
	end

	if kind == "stamp" then
		local ts = props.TextSize or 44
		if type(ts) == "string" then
			ts = theme.textSize[ts] or 44
		end
		local red = Color3.fromHex("#FF2437")
		return e("Frame", {
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(),
			Position = props.Position,
			AnchorPoint = anchor,
			Rotation = props.rotation or -12,
			ZIndex = props.ZIndex or 7,
			LayoutOrder = props.LayoutOrder,
			BackgroundColor3 = Color3.fromHex("#1A0004"),
			BackgroundTransparency = 0.55,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, math.floor(ts * 0.2)) }),
			Frame = e("UIStroke", {
				Color = red,
				Thickness = math.max(3, math.floor(ts * 0.1)),
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, math.floor(ts * 0.35)),
				PaddingRight = UDim.new(0, math.floor(ts * 0.35)),
				PaddingTop = UDim.new(0, math.floor(ts * 0.12)),
				PaddingBottom = UDim.new(0, math.floor(ts * 0.18)),
			}),
			Label = e(StrokedText, {
				Text = props.text or "SOLD OUT",
				TextSize = ts,
				style = props.style or "error",
				AutomaticSize = Enum.AutomaticSize.XY,
			}),
		})
	end

	local style = props.style or "hype"
	style = TAG_STYLE[style] or style
	local baseRotation = props.rotation or -10
	return e(StrokedText, {
		Text = props.text or "OP!",
		TextSize = props.TextSize or "md",
		style = style,
		AutomaticSize = Enum.AutomaticSize.XY,
		Position = props.Position,
		AnchorPoint = anchor,
		ZIndex = props.ZIndex or 6,
		LayoutOrder = props.LayoutOrder,
		Rotation = wobble:map(function(t)
			return baseRotation + theme.motion.badgePulse.wobble * math.sin(t * math.pi * 2)
		end),
		scale = pulse,
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(Badge)
