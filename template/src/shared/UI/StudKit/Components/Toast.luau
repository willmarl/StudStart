-- StudKit/Components/Toast
-- Three toast styles (layout-and-misc 2.16), shown in the announce band (~13% from the top):
--   "info"    white text, blue stroke, on a black-65% band whose ends fade out; slides down 12 px
--   "error"   orange/red text on a black-35% band; shakes twice; says what to do
--   "levelUp" no band: green line + white UPPERCASE line; pops 0.6 -> 1.1 -> 1.0
--   "success" like info with a green stroke
-- Auto-dismisses after its hold time and calls onDone (ToastStack removes it).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

local FADE_ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.25, 0),
	NumberSequenceKeypoint.new(0.75, 0),
	NumberSequenceKeypoint.new(1, 1),
})

local KIND = {
	info = { band = 0.35, fade = true, style = "info", size = 34, sound = "tick", height = 56 },
	success = {
		band = 0.35,
		fade = true,
		style = { stops = { Color3.new(1, 1, 1) }, stroke = Color3.fromHex("#0B5A00") },
		size = 34,
		sound = "reward",
		height = 56,
	},
	error = { band = 0.65, fade = false, style = "warning", size = 48, sound = "error", height = 84 },
	levelUp = { band = nil, fade = false, style = "success", size = 60, sound = "reward", height = 120 },
}

--[[
	props:
	  kind       "info" | "success" | "error" | "levelUp"   (default "info")
	  text, subtext (levelUp second line, uppercased), icon (Assets key / id)
	  hold       seconds before fading (default from theme.motion.toast)
	  persist    never auto-dismiss (gallery)
	  silent     no sound (the game plays its own, e.g. a level-up fanfare)
	  onDone()
	  width      band width (design px, default 1100)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Toast(props: any)
	local theme = Provider.useTheme()
	local kind = KIND[props.kind or "info"] or KIND.info
	local groupRef = React.useRef(nil)
	local scaleRef = React.useRef(nil)
	local shake, setShake = React.useBinding(0)
	local slide, setSlide = React.useBinding(0)
	local width = props.width or 1100

	React.useEffect(function()
		local g, s = groupRef.current, scaleRef.current
		if kind.sound and not props.silent then
			Sound.play(kind.sound)
		end
		local reduced = Motion.reduced()
		local threads = {}
		if g then
			g.GroupTransparency = if reduced then 0 else 1
			Motion.tween(g, Motion.info.fade, { GroupTransparency = 0 })
		end
		if not reduced then
			if props.kind == "levelUp" and s then
				s.Scale = 0.6
				Motion.tween(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			elseif props.kind == "error" then
				table.insert(
					threads,
					task.spawn(function()
						for _, x in { 6, -6, 6, -6, 0 } do
							setShake(x)
							task.wait(0.04)
						end
					end)
				)
			else
				setSlide(-12)
				table.insert(
					threads,
					task.spawn(function()
						local t0 = os.clock()
						while os.clock() - t0 < 0.15 do
							setSlide(-12 * (1 - Motion.ease((os.clock() - t0) / 0.15)))
							task.wait()
						end
						setSlide(0)
					end)
				)
			end
		end
		if not props.persist then
			local holds = theme.motion.toast
			local hold = props.hold or holds[props.kind or "info"] or holds.info
			table.insert(
				threads,
				task.delay(hold, function()
					if g and g.Parent then
						Motion.tween(g, TweenInfo.new(holds.fadeOut), { GroupTransparency = 1 })
					end
					task.wait(holds.fadeOut)
					if props.onDone then
						props.onDone()
					end
				end)
			)
		end
		return function()
			for _, th in threads do
				pcall(task.cancel, th)
			end
		end
	end, {})

	local lines: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
		Main = e("Frame", {
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			LayoutOrder = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
			Icon = if props.icon
				then e(Icon, { image = props.icon, size = math.floor(kind.size * 1.1), LayoutOrder = 1 })
				else nil,
			Text = e(StrokedText, {
				Text = props.text or "",
				TextSize = kind.size,
				style = kind.style,
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			}),
		}),
		Sub = if props.subtext
			then e(StrokedText, {
				Text = string.upper(props.subtext),
				TextSize = math.floor(kind.size * 0.6),
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			})
			else nil,
	}

	return e("CanvasGroup", {
		ref = groupRef,
		Size = UDim2.fromOffset(width, kind.height + (if props.subtext then 40 else 0)),
		Position = slide:map(function(y)
			local base = props.Position or UDim2.new()
			return base + UDim2.fromOffset(0, y)
		end),
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex or theme.z.toast,
		BackgroundTransparency = 1,
	}, {
		Shake = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = shake:map(function(x)
				return UDim2.fromOffset(x, 0)
			end),
			BackgroundTransparency = 1,
		}, {
			Scale = e("UIScale", { ref = scaleRef }),
			Band = if kind.band
				then e("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(0, 0, 0),
					BackgroundTransparency = kind.band,
					BorderSizePixel = 0,
					ZIndex = 1,
				}, {
					Fade = if kind.fade then e("UIGradient", { Transparency = FADE_ENDS }) else nil,
				})
				else nil,
			Lines = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, lines),
		}),
	})
end

return Toast
