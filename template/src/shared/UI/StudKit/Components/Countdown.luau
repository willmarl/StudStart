-- StudKit/Components/Countdown
-- A live countdown label (docs/MENUS.md 4.18): "+1 Free Spin in: 17:25:22". It ticks once a
-- second on SERVER time (workspace:GetServerTimeNow()), so every client and the server agree on
-- when a reward unlocks. No animation: the digits just change (no roll-up, no pulse).
-- At zero it shows `doneText` (when given) and calls onDone once.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Format = require(script.Parent.Parent.Core.Format)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

--[[
	props:
	  endsAt      server time (seconds, workspace:GetServerTimeNow() scale) when it reaches zero
	  prefix, suffix   text around the time ("+1 Free Spin in: ", "(" .. ")")
	  format      "clock" (default: 02:30, 17:25:22, 1d 23:59:20) | function(seconds) -> string
	  doneText    shown at zero instead of 00:00 ("Ready!")
	  onDone()    called once at zero
	  now         function() -> server time (tests, previews)
	  style       text style (default "gold"); TextSize (default "sm" 28)
	  TextXAlignment, Size (default auto-sized), Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function Countdown(props: any)
	local now = props.now or serverNow
	local function remainingAt(): number
		return math.max(0, (props.endsAt or 0) - now())
	end
	local remaining, setRemaining = React.useState(function()
		return math.floor(remainingAt())
	end)
	local onDone = React.useRef(props.onDone)
	onDone.current = props.onDone

	React.useEffect(function()
		local alive = true
		local thread = task.spawn(function()
			while alive do
				local r = remainingAt()
				setRemaining(math.floor(r))
				if r <= 0 then
					if onDone.current then
						onDone.current()
					end
					break
				end
				-- wake on the next whole second of the remaining time
				local frac = r - math.floor(r)
				task.wait(if frac > 0.02 then frac else 1)
			end
		end)
		return function()
			alive = false
			pcall(task.cancel, thread)
		end
	end, { props.endsAt } :: { any })

	local body
	if remaining <= 0 and props.doneText then
		body = props.doneText
	else
		local fmt = if type(props.format) == "function" then props.format else Format.clock
		body = (props.prefix or "") .. fmt(remaining) .. (props.suffix or "")
	end
	return e(StrokedText, {
		Text = body,
		TextSize = props.TextSize or "sm",
		style = props.style or "gold",
		AutomaticSize = if props.Size then nil else Enum.AutomaticSize.XY,
		Size = props.Size,
		fit = props.Size ~= nil,
		TextXAlignment = props.TextXAlignment,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	})
end

return Countdown
