-- StudKit/Components/FeaturedCard
-- The hero of a shop (docs/MENUS.md 1.11, M2, 4.9): one limited or best item per menu, full
-- width (about 1 : 0.26), its art big on the left half over a sunburst, its name right-aligned
-- at the top in gold, its scarcity in view (pink "1,591/2,500 Remaining" bottom-left, or a
-- countdown), and a real price button with a square gift button bottom-right. Unlike grid cards
-- the hero has a real button. Sold out: a SOLD OUT stamp, the art and the button darkened and
-- the stock in red. Owned: the check, and the `ownedAction` (or "Owned") instead of the price.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Format = require(script.Parent.Parent.Core.Format)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Sunburst = require(script.Parent.Parent.Primitives.Sunburst)
local Button = require(script.Parent.Button)
local IconButton = require(script.Parent.IconButton)
local Badge = require(script.Parent.Badge)
local Pill = require(script.Parent.Pill)
local Countdown = require(script.Parent.Countdown)

local e = React.createElement

--[[
	props:
	  name, image (key / id / element: a ModelView), variant (the item's colour; default "gold")
	  sunburst     rays behind the art (default true)
	  stats        { { icon, text, variant? } } small pills under the name (what it gives)
	  stock        { remaining, max, note? } -> "312/500 Remaining" (pink; red at 0)
	  endsAt       server time: a countdown in the stock's place ("Ends in 1d 02:00:00")
	  price        { amount, currency? (default "robux"), old? } on the buy button
	  onBuy(), onGift() (shows the gift button)
	  state        "normal" | "soldOut" | "owned"
	  ownedAction  { text, onActivated } replaces the price button when owned
	  badge        Badge props on the top-left corner ({ text = "LIMITED", style = "limited" })
	  size         Vector2 (default 760 x 200; + 56 with stats)
	  Size         UDim2 instead (UDim2.new(1, 0, 0, 200): as wide as its parent, a scroll's width)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function FeaturedCard(props: any)
	local theme = Provider.useTheme()
	local glass = theme.preset.recipe == "glass"
	local stats = props.stats or {}
	local size: Vector2 = props.size or Vector2.new(760, 200 + (if #stats > 0 then 56 else 0))
	if props.Size and props.Size.Y.Offset > 0 then
		size = Vector2.new(size.X, props.Size.Y.Offset)
	end
	local state = props.state or "normal"
	local soldOut = state == "soldOut"
	local owned = state == "owned"
	local nameSize = math.min(56, math.floor(200 * 0.27))
	local buttonH = 76
	local giftSize = buttonH
	local priceShare = 0.33
	local card = theme.preset.card

	local face: any = {}
	if props.sunburst ~= false then
		face.Rays = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 1,
		}, {
			Rays = e(Sunburst, {
				Size = UDim2.fromOffset(size.Y * 2.2, size.Y * 2.2),
				Position = UDim2.fromScale(0.24, 0.5),
				transparency = 0.7,
				spin = not soldOut,
			}),
		})
	end
	if props.image then
		face.Art = e(Icon, {
			image = props.image,
			Size = UDim2.new(0.44, 0, 1, 10),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.24, 0.46),
			color = if soldOut then Color3.fromRGB(110, 110, 110) else nil,
			ZIndex = 2,
		})
	end

	-- the right column: name, stats, then the buy row
	local right = 0.52
	face.Name = e(StrokedText, {
		Text = props.name or "",
		TextSize = nameSize,
		style = "gold",
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 6),
		Size = UDim2.new(right, -16, 0, nameSize + 8),
		fit = true,
		ZIndex = 4,
	})
	if #stats > 0 then
		local row: any = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 10),
			}),
		}
		for i, s in stats do
			row["S" .. i] = e(Pill, {
				text = s.text,
				icon = s.icon,
				variant = s.variant or "info",
				size = "sm",
				width = 210,
				Size = UDim2.fromOffset(210, 48),
				LayoutOrder = i,
			})
		end
		face.Stats = e("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -16, 0, nameSize + 16),
			Size = UDim2.new(right, -16, 0, 48),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, row)
	end

	-- scarcity bottom-left (over the art's foot)
	local scarcity = nil
	if props.stock then
		local st = props.stock
		local text = Format.commas(st.remaining) .. "/" .. Format.commas(st.max) .. " Remaining"
		if st.note then
			text ..= "  " .. st.note
		end
		scarcity = e(StrokedText, {
			Text = text,
			TextSize = 28,
			style = if st.remaining <= 0 then "error" else "pink",
			TextXAlignment = Enum.TextXAlignment.Left,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -8),
			Size = UDim2.new(1 - right, 0, 0, 34),
			fit = true,
			ZIndex = 5,
		})
	elseif props.endsAt then
		scarcity = e(Countdown, {
			endsAt = props.endsAt,
			prefix = "Ends in ",
			style = "pink",
			TextSize = 28,
			TextXAlignment = Enum.TextXAlignment.Left,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -8),
			Size = UDim2.new(1 - right, 0, 0, 34),
			ZIndex = 5,
		})
	end

	local buy: any = {}
	local rowY = UDim2.new(0, 0, 1, -14 - buttonH)
	if owned then
		if props.ownedAction then
			buy.Owned = e(Button, {
				text = props.ownedAction.text,
				variant = "success",
				size = "md",
				onActivated = props.ownedAction.onActivated,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, rowY.Y.Scale, rowY.Y.Offset),
				Size = UDim2.new(priceShare, 0, 0, buttonH),
				ZIndex = 6,
			})
		else
			buy.Owned = e(StrokedText, {
				Text = "Owned",
				TextSize = 44,
				style = "success",
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -18, rowY.Y.Scale, rowY.Y.Offset),
				Size = UDim2.new(priceShare, 0, 0, buttonH),
				ZIndex = 6,
			})
		end
	else
		buy.Price = e(Button, {
			variant = "success",
			size = "md",
			disabled = soldOut,
			price = if props.price
				then { amount = props.price.amount, currency = props.price.currency or "robux", old = props.price.old }
				else nil,
			onActivated = props.onBuy,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, rowY.Y.Scale, rowY.Y.Offset),
			Size = UDim2.new(priceShare, 0, 0, buttonH),
			ZIndex = 6,
		})
		if props.onGift and not soldOut then
			buy.Gift = e(IconButton, {
				icon = "gift",
				variant = "gift",
				size = giftSize,
				onActivated = props.onGift,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1 - priceShare, -14 - 12, rowY.Y.Scale, rowY.Y.Offset),
				ZIndex = 6,
			})
		end
	end

	local overlay: any = {
		Scarcity = scarcity,
		Buy = e(React.Fragment, nil, buy),
	}
	if soldOut then
		overlay.Stamp = e(Badge, {
			kind = "stamp",
			text = "SOLD OUT",
			TextSize = 48,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.24, 0.45),
			ZIndex = 9,
		})
	end
	if owned then
		overlay.Check = e(Icon, {
			image = "check",
			size = math.floor(size.Y * 0.42),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -10, 0, 10),
			Rotation = 8,
			ZIndex = 9,
		})
	end
	if props.badge then
		local b = table.clone(props.badge)
		b.AnchorPoint = b.AnchorPoint or Vector2.new(0, 0.5)
		b.Position = b.Position or UDim2.fromOffset(12, 0)
		b.TextSize = b.TextSize or 34
		b.ZIndex = 9
		overlay.Badge = e(Badge, b)
	end

	return e(Surface, {
		variant = props.variant or "gold",
		flat = true,
		size = "lg",
		outline = card.outline + 1,
		rim = card.rim + 1,
		radius = card.radius + 4,
		outlineColor = if glass then card.outlineNeutral else nil,
		studs = theme.preset.studs.coarseTile,
		sheen = glass,
		Size = props.Size or UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		overlay = overlay,
	}, face)
end

return FeaturedCard
