--[[
	The "+N" pops beside the currency counter (server "Gain"). Each rises a little and fades,
	then is dropped; at most MAX at once (a fast loop never floods the screen).
	  local pops = GainPops.usePops(); pops.add(amount, kind?)
	  e(GainPops.Layer, { pops = pops, hud = <HudShell props> })
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Provider = require(StudKit.Core.Provider)
local HudShell = require(StudKit.Blocks.HudShell)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Format = require(StudKit.Core.Format)
local Motion = require(StudKit.Core.Motion)

local e = React.createElement

local GainPops = {}

local MAX = 4
local LIFE = 0.9

function GainPops.usePops()
	local list, setList = React.useState({})
	local nextId = React.useRef(0)
	local add = React.useCallback(function(amount: number, kind: string?)
		nextId.current += 1
		local item = { id = nextId.current, amount = amount, kind = kind }
		setList(function(old)
			local new = table.clone(old)
			table.insert(new, item)
			while #new > MAX do
				table.remove(new, 1)
			end
			return new
		end)
		task.delay(LIFE, function()
			setList(function(old)
				local new = {}
				for _, p in old do
					if p.id ~= item.id then
						table.insert(new, p)
					end
				end
				return new
			end)
		end)
	end, {})
	return { list = list, add = add }
end

local function Pop(props: any)
	local t, setT = React.useState(0)
	local start = React.useRef(os.clock())
	Motion.useFrame(function(_, now)
		setT(math.min(1, (now - start.current) / LIFE))
	end, t < 1)
	return e(StrokedText, {
		Text = `+{Format.short(props.amount)}`,
		TextSize = 34,
		style = "gold",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(props.x, props.y - t * 40),
		TextTransparency = math.max(0, t * 1.6 - 0.6),
		AutomaticSize = Enum.AutomaticSize.XY,
	})
end

function GainPops.Layer(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local l = HudShell.layout(sc, theme, HudShell.resolve(props.hud))
	local c = l.counters[1]
	local x = if c then c.x + c.w + 12 else 200
	local y = if c then c.y + c.h / 2 else 120
	local children = {}
	for i, p in props.pops.list do
		children["Pop" .. p.id] = e(Pop, { amount = p.amount, x = x, y = y - (i - 1) * 6 })
	end
	return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, children)
end

return GainPops
