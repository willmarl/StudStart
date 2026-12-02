-- StudKit/Components/ToastStack
-- Renders queued toasts in the announce band (centred, ~13% from the top), at most 2 stacked.
-- Usage:
--   local toasts = ToastStack.useToasts()           -- in a component
--   toasts.push({ kind = "info", text = "Saved to Slot 1!" })
--   e(ToastStack.Stack, { toasts = toasts })

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Toast = require(script.Parent.Toast)
local World = require(script.Parent.Parent.Core.World) -- (pure: its text width estimate)

local e = React.createElement

local ToastStack = {}

function ToastStack.useToasts(max: number?)
	local list, setList = React.useState({})
	local nextId = React.useRef(0)
	local limit = max or 2
	local push = React.useCallback(function(toast: any)
		nextId.current += 1
		local item = table.clone(toast)
		item.id = nextId.current
		setList(function(old)
			local new = table.clone(old)
			table.insert(new, item)
			while #new > limit do
				table.remove(new, 1)
			end
			return new
		end)
	end, {})
	local remove = React.useCallback(function(id: number)
		setList(function(old)
			local new = {}
			for _, t in old do
				if t.id ~= id then
					table.insert(new, t)
				end
			end
			return new
		end)
	end, {})
	return { list = list, push = push, remove = remove }
end

--[[ props: toasts (from useToasts), y (0..1, default layout.announceY),
	align "center" (default: the announce band) | "right" (top right, under the corner
	buttons: a game whose owner wants toasts to come in from the top right)
	maxWidth design px a toast may take: its band narrows to it and a longer text
	shrinks (whole toast, UIScale) so it never reaches the HUD counter or a window header
	maxHeight (with maxWidth) design px a toast may be tall: a taller kind (error, levelUp)
	shrinks the same way, so a toast under a corner button ends above a window's header ]]
-- (each kind's text size and band height, as Toast draws them)
local KIND_FIT = {
	info = { size = 34, height = 56 },
	success = { size = 34, height = 56 },
	error = { size = 48, height = 84 },
	levelUp = { size = 60, height = 120 },
}

-- The UIScale a toast needs to fit `maxWidth` (1 = it fits), from the kit's text estimate.
function ToastStack.fitScale(kind: string?, text: string, icon: boolean, maxWidth: number): number
	local k = KIND_FIT[kind or "info"] or KIND_FIT.info
	local need = World.textWidth(text, k.size) + (if icon then math.floor(k.size * 1.1) + 10 else 0) + 40
	return math.min(1, maxWidth / need)
end

-- The height a toast is drawn at (design px), and the UIScale it needs to stay `maxHeight` tall
-- (1 = it fits): for the band under a corner button and above a window's header.
function ToastStack.height(kind: string?, subtext: boolean?): number
	local k = KIND_FIT[kind or "info"] or KIND_FIT.info
	return k.height + (if subtext then 40 else 0)
end
function ToastStack.heightScale(kind: string?, subtext: boolean?, maxHeight: number): number
	return math.min(1, maxHeight / ToastStack.height(kind, subtext))
end

function ToastStack.Stack(props: any)
	local theme = Provider.useTheme()
	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = if props.align == "right" then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	}
	for i, t in props.toasts.list do
		local p = table.clone(t)
		p.LayoutOrder = i
		p.onDone = function()
			props.toasts.remove(t.id)
		end
		if props.maxWidth then
			local k = KIND_FIT[t.kind or "info"] or KIND_FIT.info
			local s = ToastStack.fitScale(t.kind, t.text or "", t.icon ~= nil, props.maxWidth)
			if props.maxHeight then -- a taller toast shrinks to its room too
				s = math.min(s, ToastStack.heightScale(t.kind, t.subtext ~= nil, props.maxHeight))
			end
			p.width = math.floor(props.maxWidth / s)
			p.LayoutOrder = nil
			children["T" .. t.id] = e("Frame", {
				Size = UDim2.fromOffset(p.width, k.height + (if t.subtext then 40 else 0)),
				BackgroundTransparency = 1,
				LayoutOrder = i,
			}, {
				Fit = e("UIScale", { Scale = s }),
				Toast = e(Toast, p),
			})
		else
			children["T" .. t.id] = e(Toast, p)
		end
	end
	return e("Frame", {
		AnchorPoint = if props.align == "right" then Vector2.new(1, 0) else Vector2.new(0.5, 0),
		Position = if props.align == "right"
			then UDim2.new(1, -24, props.y or 0.11, 0)
			else UDim2.fromScale(0.5, props.y or theme.layout.announceY - 0.03),
		Size = if props.align == "right" then UDim2.new(0.5, 0, 0, 300) else UDim2.new(1, 0, 0, 300),
		BackgroundTransparency = 1,
		ZIndex = theme.z.toast,
	}, children)
end

return ToastStack
