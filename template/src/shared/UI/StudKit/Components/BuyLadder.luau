-- StudKit/Components/BuyLadder
-- The paid-spin ladder beside a wheel (docs/MENUS.md M6, 4.15): stacked price buttons ("Buy 1",
-- "Buy 3", ...) whose colours climb in value, the best deal rainbow with a tilted BEST! tag (the
-- only rainbow there). Each button is a price (icon + number); what you get is its caption on the
-- bottom edge. With `curveRadius` the ladder bows around the wheel: the middle buttons sit
-- further out, following the rim (Core/MenuLayout.ladderOffsets).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local Button = require(script.Parent.Button)

local e = React.createElement

local CLIMB = { "info", "currency", "premium", "magenta", "orange" }

--[[
	props:
	  items        { { price, currency? ("robux"), caption ("Buy 3"), variant?, onActivated, disabled? } }
	  best         the best deal's index (rainbow + BEST!)
	  curveRadius  bow the ladder around a circle of this radius (the wheel's, + its rim)
	  step         row pitch (default 116); buttonSize Vector2 (default 270 x 76)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function BuyLadder(props: any)
	local items = props.items or {}
	local n = #items
	local step = props.step or 116
	local bs: Vector2 = props.buttonSize or Vector2.new(270, 76)
	local offsets = MenuLayout.ladderOffsets(n, step, props.curveRadius)
	local maxOff = 0
	for _, o in offsets do
		maxOff = math.max(maxOff, o)
	end
	local children: any = {}
	for i, item in items do
		local best = props.best == i
		children["B" .. i] = e(Button, {
			variant = if best then "rainbow" else (item.variant or CLIMB[math.min(i, #CLIMB)]),
			size = "md",
			price = { amount = item.price, currency = item.currency or "robux" },
			caption = if item.caption then { text = item.caption, style = "gold" } else nil,
			tag = if best then { text = "BEST!", style = "best", rotation = 15 } else nil,
			disabled = item.disabled,
			onActivated = item.onActivated,
			Size = UDim2.fromOffset(bs.X, bs.Y),
			Position = UDim2.fromOffset(offsets[i], (i - 1) * step),
			ZIndex = n - i + 2,
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(bs.X + maxOff, (n - 1) * step + bs.Y + 20),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return BuyLadder
