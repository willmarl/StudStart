-- StudKit/Components/PriceChip
-- Currency icon + amount. Never type "R$": a price is always icon + number.
-- styles: "plain" (white, inside buttons), "lime" (premium tag overhanging a corner, game 3),
-- "gold" (in-game currency), "cash" (green). `old` adds a struck-through previous price.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Format = require(script.Parent.Parent.Core.Format)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

local ICON_TINT = {
	plain = nil,
	lime = Color3.fromHex("#A4FF00"),
	gold = nil,
	cash = Color3.fromHex("#7BEA3A"),
}

local function amountText(amount: any, format: any): string
	if type(amount) ~= "number" then
		return tostring(amount)
	end
	if type(format) == "function" then
		return format(amount)
	end
	if format == "commas" or (format == nil and math.abs(amount) < 100000) then
		return Format.commas(amount)
	end
	return Format.short(amount)
end

--[[
	props:
	  amount        number | string
	  currency      "robux" | "coin" | any Assets key / rbxassetid   (default "robux")
	  style         "plain" | "lime" | "gold" | "cash"               (default "plain")
	  TextSize      number | token (default "md")
	  format        "short" | "commas" | function(number) -> string (the game's own)
	  old           previous price (number) -> struck through, smaller, before the new one
	  Position, AnchorPoint, LayoutOrder, ZIndex, Rotation, scale
]]
local function PriceChip(props: any)
	local theme = Provider.useTheme()
	local size = props.TextSize or "md"
	if type(size) == "string" then
		size = theme.textSize[size]
	end
	local style = props.style or "plain"
	local textStyle = if style == "plain" then "white" else style
	local iconSize = math.floor(size * (if style == "lime" then 1.15 else 1.0))
	local currency = props.currency or "robux"

	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, math.floor(size * 0.18)),
		}),
	}
	if props.old then
		local oldSize = math.floor(size * 0.8)
		children.Old = e("Frame", {
			LayoutOrder = 0,
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
		}, {
			Text = e(StrokedText, {
				Text = amountText(props.old, props.format),
				TextSize = oldSize,
				color = Color3.fromHex("#E8E8E8"),
				AutomaticSize = Enum.AutomaticSize.XY,
				TextTransparency = 0.25,
			}),
			Slash = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, 10, 0, math.max(4, math.floor(oldSize * 0.16))),
				Rotation = -12,
				BackgroundColor3 = Color3.fromHex("#FF3737"),
				BorderSizePixel = 0,
				ZIndex = 3,
			}, {
				Stroke = e("UIStroke", { Color = Color3.fromHex("#2B0000"), Thickness = 2 }),
				Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			}),
		})
	end
	children.Icon = e(Icon, {
		image = currency,
		size = iconSize,
		color = ICON_TINT[style],
		-- Roblox's Robux icon is flat white: give it the same dark ring + drop as the number
		outline = if currency == "robux"
			then (theme.textStyles[textStyle] or theme.textStyles.white).stroke or theme.preset.text.stroke
			else nil,
		LayoutOrder = 1,
	})
	children.Amount = e(StrokedText, {
		Text = amountText(props.amount, props.format),
		TextSize = size,
		style = textStyle,
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = 2,
	})

	return e("Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Rotation = props.Rotation,
		BackgroundTransparency = 1,
	}, {
		Scale = if props.scale then e("UIScale", { Scale = props.scale }) else nil,
		Row = e("Frame", {
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(),
			BackgroundTransparency = 1,
		}, children),
	})
end

return PriceChip
