-- StudKit/Components/ClaimPopup
-- "Welcome back!" / "Bot destroyed!" (docs/MENUS.md M14, 4.17): a window with at most one line,
-- the rewards as inset rows with HUGE numbers (icon + number, one text style per currency), and
-- the claim row: the free Claim on the left, a premium "Claim x3" (Robux tag on its corner) on
-- the right. On claim the reward icons fly to the HUD counter (`flyTo`) with the `reward` sound;
-- the counter rolls up when the game updates its value. The popup stays until the icons land,
-- even when the game hides it straight away.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local Inset = require(script.Parent.Parent.Primitives.Inset)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Window = require(script.Parent.Window)
local ActionBar = require(script.Parent.ActionBar)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)

local e = React.createElement

local FLY_TIME = 0.55
local FLY_COPIES = 5
local FLY_STAGGER = 0.06

-- where to fly: a GuiObject (its centre), a Vector2 screen point, or a function returning one
local function targetPoint(flyTo: any): Vector2?
	local t = flyTo
	if type(t) == "function" then
		t = t()
	end
	if typeof(t) == "Vector2" then
		return t
	end
	if typeof(t) == "Instance" and t:IsA("GuiObject") then
		return t.AbsolutePosition + t.AbsoluteSize / 2
	end
	return nil
end

--[[
	props:
	  title, icon, headerVariant (default "cyan")
	  line         the one line over the rewards ("While you were away you earned:"), white
	  rewards      { { icon, text = "+51.8k", style? ("cash" | "gold" | ...) } } one inset row each
	  primary      { text? ("Claim"), onActivated }
	  premium      { text ("Claim x3"), price = 45 | { amount, currency }, caption?, onActivated }
	  flyTo        GuiObject | Vector2 (screen px) | function -> either: where the icons fly
	  onClose()    shows the X (omit for a popup that must be claimed)
	  busy         buttons disabled while the server answers
	  visible      default true
	  width        default 760; Position, AnchorPoint, ZIndex
]]
local function ClaimPopup(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local rewards = props.rewards or {}
	local many = #rewards > 1
	local rowH = if many then 116 else 156
	local numberSize = if many then 64 else 85
	local width = props.width or 760
	local lineH = if props.line then 48 + 14 else 0
	local premium = props.premium
	local bar = {
		actions = { { text = (props.primary and props.primary.text) or "Claim", variant = "success" } },
		premium = premium,
	}
	local footerH = MenuLayout.actionBarHeight(bar)
	local win = theme.preset.window
	local height = win.header.height + 2 * win.padding + lineH + #rewards * rowH + math.max(0, #rewards - 1) * 14 + 22 + footerH

	local iconRefs = React.useRef({})
	local flight, setFlight = React.useState(nil :: any)
	local clock, setClock = React.useBinding(0)
	Motion.useFrame(function(_, now)
		if flight then
			setClock(now - flight.start)
			if now - flight.start > FLY_TIME + FLY_STAGGER * FLY_COPIES + 0.05 then
				setFlight(nil)
			end
		end
	end, flight ~= nil)

	local function claim()
		local primary = props.primary
		local target = targetPoint(props.flyTo)
		if target and not Motion.reduced() then
			local deltas = {}
			for i in rewards do
				local inst = iconRefs.current[i]
				if inst then
					local from = inst.AbsolutePosition + inst.AbsoluteSize / 2
					-- screen px -> design px under the Provider's UIScale (and any host scale outside it)
					deltas[i] = (target - from) / math.max(0.01, sc.textScale or sc.scale)
				end
			end
			setClock(0)
			setFlight({ start = os.clock(), deltas = deltas })
		end
		Sound.play("reward")
		if primary and primary.onActivated then
			primary.onActivated()
		end
	end

	local rows: any = {
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 14),
		}),
	}
	-- a long reward ("Steel Crate: Gopher") shrinks to fit its row, or breaks onto two lines
	-- (MenuLayout.fitText); a number keeps its HUGE size. The row: the inset (86%), 24 px each
	-- side, the icon and the 18 px gap.
	local rowW = math.floor(width * 0.86)
	for i, r in rewards do
		local iconSize = math.floor(rowH * 0.72)
		local fitted = MenuLayout.fitText(r.text or "", numberSize, rowW - 48 - iconSize - 18, rowH - 16)
		local flyers: any = {}
		if flight and flight.deltas[i] then
			local d: Vector2 = flight.deltas[i]
			for k = 1, FLY_COPIES do
				local delay = (k - 1) * FLY_STAGGER
				flyers["F" .. k] = e(Icon, {
					image = r.icon,
					size = iconSize,
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = 20,
					Position = clock:map(function(t)
						local a = math.clamp((t - delay) / FLY_TIME, 0, 1)
						local ease = a * a -- Quad In: they speed up into the counter
						local arc = math.sin(a * math.pi) * (40 + 12 * k)
						return UDim2.new(0.5, d.X * ease + arc * 0.3, 0.5, d.Y * ease - arc)
					end),
					scale = clock:map(function(t)
						local a = math.clamp((t - delay) / FLY_TIME, 0, 1)
						return if a >= 1 or t < delay then 0 else 1 - 0.45 * a
					end),
				})
			end
		end
		rows["R" .. i] = e(Inset, {
			Size = UDim2.new(0.86, 0, 0, rowH),
			LayoutOrder = i,
		}, {
			Row = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, rowH),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 18),
				}),
				Icon = e("Frame", {
					Size = UDim2.fromOffset(iconSize, iconSize),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
					ref = function(inst)
						iconRefs.current[i] = inst
					end,
				}, {
					Icon = e(Icon, { image = r.icon, size = iconSize }),
					Flyers = e(React.Fragment, nil, flyers),
				}),
				-- (a box the estimate's size, `fit` on: a wider real glyph run still shrinks, never spills)
				Number = e(StrokedText, {
					Text = fitted.text,
					TextSize = fitted.size,
					style = r.style or "cash",
					Size = UDim2.fromOffset(
						math.min(rowW - 48 - iconSize - 18, math.ceil(fitted.width * 1.06) + 8),
						math.ceil(fitted.lines * fitted.size * MenuLayout.LINE_HEIGHT) + 4
					),
					fit = true,
					LayoutOrder = 2,
				}),
			}),
		})
	end

	return e(Window, {
		title = props.title or "Welcome back!",
		icon = props.icon,
		headerVariant = props.headerVariant or "cyan",
		size = Vector2.new(width, height),
		visible = props.visible ~= false or flight ~= nil,
		onClose = props.onClose,
		line = if props.line then { text = props.line, style = "white", TextSize = 34 } else nil,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ZIndex = props.ZIndex,
		footer = e(ActionBar, {
			busy = props.busy or flight ~= nil,
			actions = { { text = bar.actions[1].text, variant = "success", onActivated = claim } },
			premium = premium,
		}),
	}, {
		Rows = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, rows),
	})
end

return ClaimPopup
