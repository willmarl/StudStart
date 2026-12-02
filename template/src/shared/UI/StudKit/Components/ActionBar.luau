-- StudKit/Components/ActionBar
-- The pinned row of actions at the bottom of a menu (docs/MENUS.md 1.6, 1.7, 1.12, 4.5).
--   * Equal widths. One primary action, plus at most one premium alternative on its right
--     (the same size; its benefit is a caption straddling its bottom edge, its price a lime tag
--     over its corner). Bulk bars (Equip Best | Unequip All) are two plain actions.
--   * A disabled action says why: a `requirement` bar sits directly above the row, as wide as
--     the row, in the requirement's own unit ("[trophy] 2.1k/3.42k Wins"), or the action's
--     `reason` is its caption ("YOUR BEST ARE OUT").
--   * `columns` lines the buttons up with a column grid above (ComparePills' pill columns, a
--     ScrollGrid's columns: Core/MenuLayout); otherwise the buttons share the width.
--   * `busy` disables everything while the server answers.
-- Height: Core/MenuLayout.actionBarHeight(props) (Window uses it for its pinned footer).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local Button = require(script.Parent.Button)
local ProgressBar = require(script.Parent.ProgressBar)

local e = React.createElement

--[[
	props:
	  actions      { { text, variant?, onActivated, disabled?, reason?, caption?, icon?, bigIcon?,
	                   price?, tag?, keyCode? } } in order, left to right (default variant "success")
	  premium      { text, price = 45 | { amount, currency }, caption?, variant? ("premium"; "rainbow"
	                 for the single best deal), onActivated, disabled?, bigIcon? } always rightmost
	  requirement  { current, max, label?, icon?, unit?, variant? ("currency"), format? } the bar
	                 above the row; the actions stay as passed (disable them yourself)
	  columns      { { x, w } ... } button rects in the bar's own x (from Core/MenuLayout)
	  gap          between buttons when no columns (default 24)
	  size         button size "md" | "lg" (default) | "xl"
	  busy         every action disabled
	  Size (default full width x MenuLayout.actionBarHeight), Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function ActionBar(props: any)
	local theme = Provider.useTheme()
	local size = props.size or "lg"
	local buttonH = MenuLayout.BUTTON_HEIGHT[size] or MenuLayout.BUTTON_HEIGHT.lg
	local height = MenuLayout.actionBarHeight(props)
	local gap = props.gap or theme.space.xl
	local busy = props.busy == true

	local list = {}
	for _, a in props.actions or {} do
		table.insert(list, {
			text = a.text,
			variant = a.variant or "success",
			onActivated = a.onActivated,
			onDisabledActivated = a.onDisabledActivated,
			disabled = busy or a.disabled == true,
			caption = if a.disabled and a.reason
				then { text = a.reason, style = "white" }
				elseif a.caption then (if type(a.caption) == "string" then { text = a.caption } else a.caption)
				else nil,
			icon = a.icon,
			bigIcon = a.bigIcon,
			price = a.price,
			tag = a.tag,
			keyCode = a.keyCode,
		})
	end
	local premium = props.premium
	if premium then
		local price = premium.price
		local tag = nil
		if type(price) == "number" then
			tag = { price = price }
		elseif type(price) == "table" then
			-- a soft-currency price keeps its own colours ("gold"); only Robux gets the lime tint
			-- (a lime-tinted coin read as a green dot; StudStart Studio run 2026-11-30)
			local soft = price.currency ~= nil and price.currency ~= "robux"
			tag = { price = price.amount, currency = price.currency, style = price.style or (if soft then "gold" else nil) }
		end
		table.insert(list, {
			text = premium.text,
			variant = premium.variant or "premium",
			onActivated = premium.onActivated,
			onDisabledActivated = premium.onDisabledActivated,
			disabled = busy or premium.disabled == true,
			caption = if premium.caption then { text = premium.caption } else nil,
			bigIcon = premium.bigIcon,
			tag = tag,
			premium = true,
		})
	end

	local n = #list
	local columns = props.columns
	local useColumns = columns ~= nil and #columns == n
	local barTop = 0
	local rowTop = if props.requirement then MenuLayout.BAR_HEIGHT + MenuLayout.BAR_GAP else 0

	local children: any = {}
	for i, a in list do
		local pos, sz
		if useColumns then
			pos = UDim2.fromOffset(columns[i].x, rowTop)
			sz = UDim2.fromOffset(columns[i].w, buttonH)
		else
			pos = UDim2.new((i - 1) / n, math.floor((i - 1) * gap / n), 0, rowTop)
			sz = UDim2.new(1 / n, -math.floor(gap * (n - 1) / n), 0, buttonH)
		end
		children["A" .. i] = e(Button, {
			fitText = true,
			text = a.text,
			variant = a.variant,
			size = size,
			disabled = a.disabled,
			onActivated = a.onActivated,
			onDisabledActivated = a.onDisabledActivated,
			caption = a.caption,
			icon = a.icon,
			bigIcon = a.bigIcon,
			price = a.price,
			tag = if a.tag and a.premium
				then { price = a.tag.price, currency = a.tag.currency, Position = UDim2.new(1, -18, 0, 0) }
				else a.tag,
			keyCode = a.keyCode,
			Size = sz,
			Position = pos,
			ZIndex = 2,
		})
	end

	local req = props.requirement
	if req then
		local span = if useColumns then MenuLayout.span(columns) else nil
		children.Requirement = e(ProgressBar, {
			current = req.current,
			max = req.max,
			label = req.label,
			icon = req.icon,
			unit = req.unit,
			format = req.format,
			variant = req.variant or "currency",
			height = MenuLayout.BAR_HEIGHT,
			Size = if span
				then UDim2.fromOffset(span.w, MenuLayout.BAR_HEIGHT)
				else UDim2.new(1, 0, 0, MenuLayout.BAR_HEIGHT),
			Position = UDim2.fromOffset(if span then span.x else 0, barTop),
			ZIndex = 1,
		})
	end

	return e("Frame", {
		Size = props.Size or UDim2.new(1, 0, 0, height),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return ActionBar
