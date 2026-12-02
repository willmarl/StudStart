-- StudKit/Components/ListRow
-- A full-width row for milestone lists, catalogues, mail and quests (docs/MENUS.md M8, M9, 4.11):
-- a flat slab in its CATEGORY's colour, a big icon on the left, the title (45) and the
-- requirement (32) beside it, then either the progress bar to the goal or a status ("Owned").
-- The right cluster is exactly ONE of: an action button (top-right) or a short stack of them
-- (a state over what it allows: a disabled "Claimed" over "Equip"), a price stack (currency
-- over Robux, real buttons), or a source line where an item can't be bought ("Daily Reward").
-- Long titles shrink to fit (never under 70%). Reward chips (icon + text, a check when done)
-- can sit under the requirement.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Button = require(script.Parent.Button)
local ProgressBar = require(script.Parent.ProgressBar)
local Badge = require(script.Parent.Badge)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)

local e = React.createElement

--[[
	props:
	  tone        the category's colour (role / hue / Color3; default "info")
	  icon        big art on the left (key / id / element)
	  title       "Rock Muncher"; sub "Dig 10,000 rocks"
	  progress    { current, max, label?, variant? ("success") } a bar under the text
	  status      "Owned" / "Done" (instead of the bar); statusStyle (default "success")
	  chips       { { icon, text, done? } } small rewards under the requirement
	  action      { text, variant? ("success"), onActivated, disabled?, reason? } top-right
	  actions     { action, action } buttons stacked top-right instead (Core/MenuLayout.rowActions);
	              a disabled one is a state: darker, no hover, no press, no onActivated
	  price       { { amount, currency?, onActivated?, old? } } stacked buttons (currency over Robux)
	  source      "Daily Reward" (pink, where the price would be: it can't be bought here)
	  selected    white outline (the equipped row in "Currently Using")
	  size        Vector2 (default 760 x 200); Size UDim2 (full width: UDim2.new(1, 0, 0, 200))
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function ListRow(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or Vector2.new(760, 200)
	local h = if props.Size and props.Size.Y.Offset > 0 then props.Size.Y.Offset else size.Y
	local glass = theme.preset.recipe == "glass"
	local iconSize = math.floor(math.min(h * 0.78, 170))
	local textX = 18 + iconSize + 18
	local rightShare = 0.27
	local actions: { any }? = if props.actions and #props.actions > 0 then props.actions elseif props.action then { props.action } else nil
	local hasRight = actions ~= nil or props.price ~= nil or props.source ~= nil
	local textRight = if hasRight then UDim.new(1 - rightShare, -textX - 24) else UDim.new(1, -textX - 18)
	local titleSize = theme.textSize.lg
	local subSize = 32
	local card = theme.preset.card

	local face: any = {}
	if props.icon then
		face.Icon = e(Icon, {
			image = props.icon,
			size = iconSize,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 18, 0.5, 0),
			ZIndex = 2,
		})
	end
	local y = 10
	face.Title = e(StrokedText, {
		Text = props.title or "",
		TextSize = titleSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(textX, y),
		Size = UDim2.new(textRight.Scale, textRight.Offset, 0, titleSize + 8),
		fit = true,
		ZIndex = 4,
	})
	y += titleSize + 8
	if props.sub then
		face.Sub = e(StrokedText, {
			Text = props.sub,
			TextSize = subSize,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(textX, y),
			Size = UDim2.new(textRight.Scale, textRight.Offset, 0, subSize + 6),
			fit = true,
			ZIndex = 4,
		})
		y += subSize + 10
	end
	if props.chips then
		local row: any = {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 14),
			}),
		}
		for i, chip in props.chips do
			row["C" .. i] = e("Frame", {
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 40),
				BackgroundTransparency = 1,
				LayoutOrder = i,
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
				Icon = if chip.icon then e(Icon, { image = chip.icon, size = 38, LayoutOrder = 1 }) else nil,
				Text = e(StrokedText, {
					Text = chip.text or "",
					TextSize = 26,
					style = if chip.done then "grey" else "white",
					AutomaticSize = Enum.AutomaticSize.XY,
					LayoutOrder = 2,
				}),
				Check = if chip.done then e(Icon, { image = "check", size = 30, LayoutOrder = 3 }) else nil,
			})
		end
		face.Chips = e("Frame", {
			Position = UDim2.fromOffset(textX, y),
			Size = UDim2.new(textRight.Scale, textRight.Offset, 0, 40),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, row)
		y += 46
	end
	if props.progress then
		local p = props.progress
		face.Progress = e(ProgressBar, {
			current = p.current,
			max = p.max,
			label = p.label,
			variant = p.variant or "success",
			height = 52,
			Size = UDim2.new(0.52, 0, 0, 52),
			Position = UDim2.fromOffset(textX, y),
			ZIndex = 4,
		})
	elseif props.status then
		face.Status = e(StrokedText, {
			Text = props.status,
			TextSize = subSize,
			style = props.statusStyle or "success",
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(textX, y),
			Size = UDim2.new(textRight.Scale, textRight.Offset, 0, subSize + 6),
			fit = true,
			ZIndex = 4,
		})
	end

	-- the right cluster: exactly one of action(s) / price stack / source
	local right = nil
	if actions then
		local function button(a: any, y: number, bh: number, order: number?)
			return e(Button, {
				fitText = true,
				text = a.text,
				variant = a.variant or "success",
				disabled = a.disabled,
				caption = if a.disabled and a.reason then { text = a.reason, style = "white" } else nil,
				-- (a disabled button is a state: it sends nothing)
				onActivated = if a.disabled then nil else a.onActivated,
				textSize = if bh < 72 then math.floor(36 * bh / 72) else 36,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -16, 0, y),
				Size = UDim2.new(rightShare, -16, 0, bh),
				LayoutOrder = order,
				ZIndex = 5,
			})
		end
		local stack = MenuLayout.rowActions(h, #actions)
		if #actions == 1 then
			right = button(actions[1], stack[1].y, stack[1].h)
		else
			local buttons: any = {}
			for i, a in actions do
				buttons["A" .. i] = button(a, stack[i].y, stack[i].h, i)
			end
			right = e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, buttons)
		end
	elseif props.price then
		local stack: any = {
			Layout = e("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 12),
			}),
		}
		for i, p in props.price do
			local robux = (p.currency or "robux") == "robux"
			stack["P" .. i] = e(Button, {
				fitText = true,
				variant = if robux then "premium" else "currency",
				price = { amount = p.amount, currency = p.currency or "robux", old = p.old },
				onActivated = p.onActivated,
				disabled = p.disabled,
				textSize = 32,
				Size = UDim2.new(1, 0, 0, 62),
				LayoutOrder = i,
			})
		end
		right = e("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.new(rightShare, -16, 1, -24),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, stack)
	elseif props.source then
		right = e(Badge, {
			kind = "source",
			text = props.source,
			TextSize = 34,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16, 0.5, 0),
			Size = UDim2.new(rightShare, -16, 0, 44),
			ZIndex = 5,
		})
	end

	return e(Surface, {
		variant = props.tone or "info",
		flat = true,
		size = "lg",
		outline = card.outline + 1,
		rim = card.rim,
		radius = card.radius + 2,
		selected = props.selected,
		outlineColor = if props.selected then nil elseif glass then card.outlineNeutral else nil,
		studs = theme.preset.studs.coarseTile,
		sheen = glass,
		Size = props.Size or UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		overlay = if right then { Right = right } else nil,
	}, face)
end

return ListRow
