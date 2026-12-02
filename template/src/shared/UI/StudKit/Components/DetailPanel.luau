-- StudKit/Components/DetailPanel
-- The right-hand panel of a collection (docs/MENUS.md 1.10, M3, 4.7): the grey inset
-- (Primitives/Inset), the selection's name as its title, its big card, optional stat pills, and
-- its actions stacked at the bottom (positive first). A destructive action (Delete, Recycle)
-- sits last, under a 24 px gap, in red; with `confirm` it asks first (Components/Confirm,
-- stacked over the window). Selecting another item pops the card (0.9 -> 1) with a `tick`.
-- Never blank: when nothing is selected, show the best or first item instead.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local World = require(script.Parent.Parent.Core.World)
local Inset = require(script.Parent.Parent.Primitives.Inset)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Button = require(script.Parent.Button)
local Pill = require(script.Parent.Pill)
local Confirm = require(script.Parent.Confirm)

local e = React.createElement

local function PopCard(props: any)
	local ref = Motion.usePopIn(0.9, 0)
	return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, {
		Scale = e("UIScale", { ref = ref }),
		Layout = e("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		Card = props.card,
	})
end

--[[
	props:
	  title        the selection's name (fits, >= 70%)
	  card         an element (an ItemCell / ItemCard at about 1.3x a grid cell); the panel's title
	               already names it, so a component card is drawn with `hideName = true`
	  cardHeight   room for the card (default 180)
	  stats        { { icon, text, variant } } Pills under the card (optional)
	  actions      { { text, variant? ("success"), onActivated, disabled?, reason?, onDisabledActivated?,
	                   price? ({ amount, currency }), tag?, keyCode? } } stacked
	  destructive  { text, onActivated, confirm? = "Recycle 2 Moles?", yes?, no? } last, red
	  buttonHeight default 72; on touch never under the tap floor (MenuLayout.detailButton: 36 screen px)
	  pillShare    (optional) the pill fit rule's one-line share (MenuLayout.pillText, default 0.7):
	               more breaks a long label onto two lines sooner, at a bigger size
	  minCard      the card height the panel may shrink to before a pill drops (default 72)
	  height       (optional) the panel's height in design px: on a short panel the card shrinks
	               (scaled about its top centre) and then the stats go, so nothing overlaps
	               (MenuLayout.detailFit)
	  Size (default fills the parent), Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function DetailPanel(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local confirming, setConfirming = React.useState(false)
	local pad = MenuLayout.DETAIL_PAD
	local buttonH = MenuLayout.detailButton(props.buttonHeight, sc.scale, sc.touch) -- (touch: the tap floor)
	local minButton = if sc.touch then buttonH else nil -- (a short panel shortens its buttons, never under the floor)
	local gap = theme.space.sm
	local first = React.useRef(true)
	React.useEffect(function()
		if first.current then
			first.current = false
			return
		end
		Sound.play("tick")
	end, { props.title } :: { any })

	local list = {}
	for _, a in props.actions or {} do
		table.insert(list, a)
	end
	local destructive = props.destructive

	-- a short panel (a phone): the card gives up height (and shrinks what it holds), then the
	-- stat pills go, then the buttons tighten, so the actions never sit on anything
	-- (MenuLayout.detailFit)
	local titleH = MenuLayout.DETAIL_TITLE
	local wantCard = props.cardHeight or 180
	local cardH = wantCard
	local cardScale = 1
	local stats = props.stats
	local statH = MenuLayout.STAT_HEIGHT
	local destructiveGap = MenuLayout.DESTRUCTIVE_GAP
	-- (touch fit) the panel measures its own size (design px): against a 100 px ruler inside the
	-- same UIScales, so the window's open pop never skews it. The height fits the stack when no
	-- `height` is passed; the width decides each pill's text (one line, or two and a taller pill)
	local measured, setMeasured = React.useState(nil :: Vector2?)
	local boxRef = React.useRef(nil :: Frame?)
	local rulerRef = React.useRef(nil :: Frame?)
	local function measure()
		local box, ruler = boxRef.current, rulerRef.current
		if box and ruler and ruler.AbsoluteSize.Y > 0 then
			local k = 100 / ruler.AbsoluteSize.Y
			local m = Vector2.new(math.floor(box.AbsoluteSize.X * k + 0.5), math.floor(box.AbsoluteSize.Y * k + 0.5))
			setMeasured(function(old)
				return if old == m then old else m
			end)
		end
	end
	React.useEffect(function()
		measure()
	end, {})
	local height = props.height or (if measured then measured.Y else nil)
	-- the pill fit rule (MenuLayout.pillText): label room = the panel's inner width minus the icon
	local pillTexts = {}
	local extras = {}
	if measured and stats then
		local labelW = measured.X - 2 * pad - math.floor(math.floor(MenuLayout.STAT_HEIGHT * 1.05) * 0.75) - 8
		for i, s in stats do
			pillTexts[i] = MenuLayout.pillText(s.text or "", labelW, nil, props.pillShare)
			extras[i] = pillTexts[i].extra
		end
	end
	if height then
		local fit = MenuLayout.detailFit(height, {
			cardHeight = wantCard,
			statExtra = extras,
			stats = if stats then #stats else 0,
			actions = #list,
			destructive = destructive ~= nil,
			minCard = props.minCard, -- a panel may let its card go smaller before a pill goes
			buttonHeight = buttonH,
			minButton = minButton,
			gap = gap,
		})
		cardH = fit.card
		cardScale = fit.scale
		buttonH = fit.buttonHeight
		destructiveGap = fit.destructiveGap
		statH = fit.statHeight or statH
		if not fit.stats then
			stats = nil
		elseif stats and fit.statCount and fit.statCount < #stats then
			stats = table.move(stats, 1, fit.statCount, 1, {}) -- (the last pills go first)
		end
	end

	-- the title: one line (shrunk down to 70% by StrokedText fit), else MenuLayout.fitText's best of
	-- one smaller line or two, once the panel has measured its width
	local titleFit: any = { text = props.title or "", size = theme.textSize.lg, lines = 1 }
	if measured and props.title then
		local roomW = measured.X - 2 * pad
		local one = World.textWidth(props.title, theme.textSize.lg * 0.7)
		if one > roomW then
			titleFit = MenuLayout.fitText(props.title, theme.textSize.lg, roomW, titleH, 0.7)
			titleFit.small = true
		end
	end

	-- the action stack, bottom-up
	local buttons: any = {}
	local stackH = #list * buttonH + math.max(0, #list - 1) * gap
	if destructive then
		stackH += buttonH + (if #list > 0 then destructiveGap else 0)
	end
	local y = 0
	for i, a in list do
		buttons["A" .. i] = e(Button, {
			fitText = true,
			text = a.text,
			variant = a.variant or "success",
			disabled = a.disabled,
			caption = if a.disabled and a.reason then { text = a.reason, style = "white" } else nil,
			onActivated = a.onActivated,
			onDisabledActivated = a.onDisabledActivated,
			price = a.price,
			tag = a.tag,
			keyCode = a.keyCode,
			textSize = 34,
			Size = UDim2.new(1, 0, 0, buttonH),
			Position = UDim2.fromOffset(0, y),
		})
		y += buttonH + gap
	end
	if destructive then
		y += if #list > 0 then destructiveGap - gap else 0
		buttons.Destructive = e(Button, {
			fitText = true,
			text = destructive.text,
			icon = destructive.icon,
			variant = "danger",
			disabled = destructive.disabled,
			textSize = 34,
			Size = UDim2.new(1, 0, 0, buttonH),
			Position = UDim2.fromOffset(0, y),
			onActivated = function()
				if destructive.confirm then
					setConfirming(true)
				elseif destructive.onActivated then
					destructive.onActivated()
				end
			end,
		})
	end


	local statList: any = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, MenuLayout.STAT_GAP),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		}),
	}
	for i, s in stats or {} do
		local pt = pillTexts[i]
		statList["S" .. i] = e(Pill, {
			text = if pt then pt.text else s.text,
			TextSize = if pt then math.min(pt.size, MenuLayout.STAT_TEXT) else nil,
			icon = s.icon,
			variant = s.variant,
			size = "sm",
			Size = UDim2.new(1, 0, 0, statH + (extras[i] or 0)),
			LayoutOrder = i,
		})
	end

	return e(Inset, {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	}, {
		-- (the self-measure; invisible, never catches input)
		Measure = e("Frame", {
				ref = boxRef,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[React.Change.AbsoluteSize] = measure,
			}),
		Ruler = e("Frame", {
				ref = rulerRef,
				Size = UDim2.fromOffset(1, 100),
				BackgroundTransparency = 1,
				[React.Change.AbsoluteSize] = measure,
			}),
		Inner = e("Frame", {
			Position = UDim2.fromOffset(pad, pad),
			Size = UDim2.new(1, -2 * pad, 1, -2 * pad),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, {
			-- (a long name: MenuLayout.fitText, one line or two inside the title's height, so it is
			-- never cut to its first word. fit alone wraps a TextScaled label onto a hidden line:
			-- "Golden Block Straight" drew as "Golden Block")
			Title = e(StrokedText, {
				Text = titleFit.text,
				TextSize = titleFit.size,
				Size = UDim2.new(1, 0, 0, titleH),
				fit = titleFit.lines == 1 and not titleFit.small,
			}),
			-- (laid out at its asked-for height and scaled about its top centre when the panel is short)
			Card = if props.card
				then e("Frame", {
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, titleH + 4),
					Size = UDim2.new(1, 0, 0, wantCard),
					BackgroundTransparency = 1,
					ZIndex = 2,
				}, {
					Fit = if cardScale < 1 then e("UIScale", { Scale = cardScale }) else nil,
					["Pop_" .. tostring(props.title)] = e(PopCard, {
						-- (no second name under the title)
						card = if type(props.card) == "table" and type(props.card.type) == "function"
							then React.cloneElement(props.card, { hideName = true })
							else props.card,
					}),
				})
				else nil,
			Stats = if stats
				then e("Frame", {
					Position = UDim2.fromOffset(0, titleH + 4 + cardH + 10),
					Size = UDim2.new(1, 0, 1, -(titleH + 4 + cardH + 10 + stackH + gap)),
					BackgroundTransparency = 1,
					ClipsDescendants = false,
				}, statList)
				else nil,
			Actions = e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, stackH),
				BackgroundTransparency = 1,
				ZIndex = 4,
			}, buttons),
		}),
		Confirm = if confirming and destructive
			then e(Confirm, {
				question = destructive.confirm,
				yes = destructive.yes or destructive.text,
				no = destructive.no or "Keep",
				yesVariant = "danger",
				-- stacked over the window: it grows leftwards from the panel's right edge
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 40, 0.45, 0),
				ZIndex = 20,
				onNo = function()
					setConfirming(false)
				end,
				onYes = function()
					setConfirming(false)
					if destructive.onActivated then
						destructive.onActivated()
					end
				end,
			})
			else nil,
	})
end

return DetailPanel
