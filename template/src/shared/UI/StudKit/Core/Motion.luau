-- StudKit/Core/Motion
-- All animation goes through here: tween presets, one shared frame ticker, and React hooks
-- (shine sweep, loops, pulses, number roll-up, galaxy). Every hook cleans up on unmount and
-- respects reduced motion (GameTheme.reducedMotion or the player's Roblox setting).

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local React = require(script.Parent.Parent.Packages).React
local Theme = require(script.Parent.Theme)

local Motion = {}
Motion.T = Theme.motion

--------------------------------------------------------------------------------
-- Reduced motion
--------------------------------------------------------------------------------

local forcedReduced = false

function Motion.setReducedMotion(value: boolean)
	forcedReduced = value
end

function Motion.reduced(): boolean
	if forcedReduced then
		return true
	end
	local ok, value = pcall(function()
		return (GuiService :: any).ReducedMotionEnabled
	end)
	return ok and value == true
end

--------------------------------------------------------------------------------
-- Tweens
--------------------------------------------------------------------------------

local S, D = Enum.EasingStyle, Enum.EasingDirection

-- Named tween presets (time, style, direction). Times come from Theme.motion.
Motion.info = {
	hoverIn = TweenInfo.new(Theme.motion.hoverIn, S.Back, D.Out),
	hoverOut = TweenInfo.new(Theme.motion.hoverOut, S.Quad, D.Out),
	press = TweenInfo.new(Theme.motion.press, S.Quad, D.Out),
	release = TweenInfo.new(Theme.motion.release, S.Back, D.Out),
	openIn = TweenInfo.new(Theme.motion.openIn, S.Back, D.Out),
	closeOut = TweenInfo.new(Theme.motion.closeOut, S.Quad, D.In),
	progress = TweenInfo.new(Theme.motion.progress, S.Quad, D.Out),
	fade = TweenInfo.new(0.15, S.Quad, D.Out),
	popOvershoot = TweenInfo.new(0.18, S.Back, D.Out),
}

-- Tween `instance` to `props`. Under reduced motion the props are applied instantly.
function Motion.tween(instance: Instance?, info: TweenInfo, props: { [string]: any }): Tween?
	if not instance then
		return nil
	end
	if Motion.reduced() then
		for k, v in props do
			(instance :: any)[k] = v
		end
		return nil
	end
	local tween = TweenService:Create(instance, info, props)
	tween:Play()
	return tween
end

function Motion.ease(alpha: number, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): number
	return TweenService:GetValue(math.clamp(alpha, 0, 1), style or S.Quad, direction or D.Out)
end

--------------------------------------------------------------------------------
-- Shared frame ticker: one Heartbeat connection for the whole kit
--------------------------------------------------------------------------------

local subscribers: { [number]: (dt: number, now: number) -> () } = {}
local nextId = 0
local count = 0
local connection: RBXScriptConnection? = nil

local function step(dt: number)
	local now = os.clock()
	for _, fn in subscribers do
		fn(dt, now)
	end
end

-- Call fn(dt, now) every frame until the returned function is called.
function Motion.onFrame(fn: (dt: number, now: number) -> ()): () -> ()
	nextId += 1
	local id = nextId
	subscribers[id] = fn
	count += 1
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
	return function()
		if subscribers[id] then
			subscribers[id] = nil
			count -= 1
			if count == 0 and connection then
				connection:Disconnect()
				connection = nil
			end
		end
	end
end

--------------------------------------------------------------------------------
-- Hooks
--------------------------------------------------------------------------------

-- Run fn(dt, now) every frame while `enabled` (default true). Cleaned up on unmount.
function Motion.useFrame(fn: (dt: number, now: number) -> (), enabled: boolean?)
	local fnRef = React.useRef(fn)
	fnRef.current = fn
	React.useEffect(function()
		if enabled == false then
			return nil
		end
		return Motion.onFrame(function(dt, now)
			fnRef.current(dt, now)
		end)
	end, { enabled })
end

-- A looping phase 0..1 (period seconds). Static at `rest` under reduced motion.
function Motion.useLoop(period: number, enabled: boolean?, rest: number?): any
	local binding, set = React.useBinding(rest or 0)
	local start = React.useRef(os.clock() - math.random() * period)
	local on = enabled ~= false and not Motion.reduced()
	Motion.useFrame(function(_, now)
		set(((now - start.current) / period) % 1)
	end, on)
	return binding
end

-- Gentle scale pulse 1 <-> amp (Sine InOut).
function Motion.usePulse(period: number?, amp: number?, enabled: boolean?): any
	local p = period or Theme.motion.badgePulse.period
	local a = amp or Theme.motion.badgePulse.scale
	local phase = Motion.useLoop(p, enabled, 0)
	return phase:map(function(t)
		return 1 + (a - 1) * (0.5 - 0.5 * math.cos(t * math.pi * 2))
	end)
end

--[[
	Shine sweep. Returns (offsetBinding, fire).
	offset runs -1.3 -> 1.3 over `duration` (Sine InOut), then rests at -1.3 (off-face).
	Repeats every periodMin..periodMax seconds with a random phase, so buttons never flash
	together. fire() plays one sweep now (hover).
]]
function Motion.useShine(opts: {
	enabled: boolean?,
	auto: boolean?,
	duration: number?,
	periodMin: number?,
	periodMax: number?,
}?): (any, () -> ())
	local o = opts or {}
	local cfg = Theme.motion.shine
	local duration = o.duration or cfg.duration
	local pmin, pmax = o.periodMin or cfg.periodMin, o.periodMax or cfg.periodMax
	local offset, setOffset = React.useBinding(-1.3)
	local state = React.useRef({ start = -1, nextAt = os.clock() + math.random() * (pmax + 2), active = false })
	local enabled = o.enabled ~= false and not Motion.reduced()
	local auto = o.auto ~= false

	Motion.useFrame(function(_, now)
		local st = state.current
		if not st.active and auto and now >= st.nextAt then
			st.active = true
			st.start = now
		end
		if st.active then
			local a = (now - st.start) / duration
			if a >= 1 then
				st.active = false
				st.nextAt = now + pmin + math.random() * (pmax - pmin)
				setOffset(-1.3)
			else
				setOffset(-1.3 + 2.6 * Motion.ease(a, S.Sine, D.InOut))
			end
		end
	end, enabled)

	local fire = React.useCallback(function()
		local st = state.current
		if not st.active and not Motion.reduced() then
			st.active = true
			st.start = os.clock()
		end
	end, {})
	return offset, fire
end

-- Number roll-up: the returned binding eases from the previous value to `target`.
function Motion.useRollUp(target: number, duration: number?): (any, any)
	local value, setValue = React.useBinding(target)
	local pulse, setPulse = React.useBinding(1)
	local anim = React.useRef({ from = target, to = target, start = 0, active = false, last = target })
	local d = duration or Theme.motion.rollUp

	React.useEffect(function()
		local a = anim.current
		if target == a.to then
			return
		end
		if Motion.reduced() then
			a.from, a.to, a.last = target, target, target
			setValue(target)
			return
		end
		a.from = a.last
		a.to = target
		a.start = os.clock()
		a.active = true
	end, { target })

	Motion.useFrame(function(_, now)
		local a = anim.current
		if not a.active then
			return
		end
		local t = (now - a.start) / d
		if t >= 1 then
			a.active = false
			a.last = a.to
			setValue(a.to)
			setPulse(1)
			return
		end
		local v = a.from + (a.to - a.from) * Motion.ease(t, S.Quad, D.Out)
		a.last = v
		setValue(v)
		-- 1 -> 1.12 -> 1 pulse over the roll
		setPulse(1 + (Theme.motion.rollPulse - 1) * math.sin(t * math.pi))
	end, true)

	return value, pulse
end

--[[
	Galaxy background drive. Returns bindings:
	  pan      UDim2 offset for the stud layer (1 tile per panSeconds, diagonal, looping)
	  rotation degrees for the nebula (360 per rotateSeconds)
	  breathe  scale 1 +- breathe over breatheSeconds
]]
function Motion.useGalaxy(tile: number, enabled: boolean?): (any, any, any)
	local g = Theme.motion.galaxy
	local pan = Motion.useLoop(g.panSeconds, enabled, 0)
	local rot = Motion.useLoop(g.rotateSeconds, enabled, 0)
	local br = Motion.useLoop(g.breatheSeconds, enabled, 0)
	return pan:map(function(t)
		return UDim2.fromOffset(-tile + t * tile, -tile + t * tile)
	end),
		rot:map(function(t)
			return t * 360
		end),
		br:map(function(t)
			return 1 + g.breathe * math.sin(t * math.pi * 2)
		end)
end

-- Scrolling looping gradient: a ColorSequence binding (use as UIGradient.Color / Surface fill).
-- Static (phase 0) when disabled or under reduced motion.
function Motion.useCycle(colors: { Color3 }, period: number?, enabled: boolean?): any
	local Color = require(script.Parent.Color)
	local phase = Motion.useLoop(period or Theme.motion.rainbowCycle, enabled, 0)
	return phase:map(function(t)
		return Color.cycleSequence(colors, t)
	end)
end

-- Pop-in on mount: returns a ref for a UIScale that tweens from `from` to 1.
function Motion.usePopIn(from: number?, delay: number?): any
	local ref = React.useRef(nil)
	React.useEffect(function()
		local s = ref.current
		if not s then
			return
		end
		if Motion.reduced() then
			s.Scale = 1
			return
		end
		s.Scale = from or Theme.motion.openFrom
		local thread = task.delay(delay or 0, function()
			if s.Parent then
				Motion.tween(s, Motion.info.openIn, { Scale = 1 })
			end
		end)
		return function()
			pcall(task.cancel, thread)
		end
	end, {})
	return ref
end

return Motion
