-- StudKit/Components/Window
-- A menu window: header slab (icon, title, header content, close) over a body.
--   Toy (game 4):   full-width header bar overhanging a narrower white studded body by 15 px on
--                   both sides; icon inside the header, tilted; black outlines; radii 19 / 15.
--   Glass (game 3): one frame; header slab with a lip; 44% black body with a white-50% ring;
--                   a big icon overhanging the top-left corner; radius 4.
-- Open: pop 0.85 -> 1.0 (0.22 s Back Out) + "open" sound. Close: 1.0 -> 0.9 (0.14 s) then hidden.
-- No backdrop dim by default: the world stays visible (both reference games).
-- `galaxy = true` puts the slow animated galaxy behind the body content.
-- Menu anatomy (docs/MENUS.md 2, "Shared window anatomy"):
--   size     a class ("S" | "M" | "L" | "Wide" | "Dialog" | "Panel", Theme.layout.window.classes;
--            90% x 84% of the screen on phones) or a Vector2
--   chips    header status chips (StatChip) right-aligned before the close button
--   line     the one warning line at the top of the body (at most 7 words)
--   footer   pinned at the bottom of the body (an ActionBar); never scrolls
--   empty    a designed empty state in place of the body (the footer hides)
--   frame    "panel": no header bar; the title straddles the body's top edge and the close
--            button floats outside the top-right corner (world panels: crates, stations)

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Panel = require(script.Parent.Parent.Primitives.Panel)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Galaxy = require(script.Parent.Parent.Primitives.Galaxy)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local CloseButton = require(script.Parent.CloseButton)
local StatChip = require(script.Parent.StatChip)
local EmptyState = require(script.Parent.EmptyState)

local e = React.createElement

local function useOpenMotion(visible: boolean)
	local scaleRef = React.useRef(nil)
	local shown, setShown = React.useState(visible)
	local first = React.useRef(true)
	React.useEffect(function()
		local s = scaleRef.current
		if visible then
			setShown(true)
			if not first.current then
				Sound.play("open")
			end
			if s and not Motion.reduced() then
				s.Scale = Motion.T.openFrom
				Motion.tween(s, Motion.info.openIn, { Scale = 1 })
			end
		elseif shown then
			if s and not Motion.reduced() then
				Motion.tween(s, Motion.info.closeOut, { Scale = Motion.T.closeTo })
				local th = task.delay(Motion.T.closeOut, function()
					setShown(false)
				end)
				first.current = false
				return function()
					pcall(task.cancel, th)
				end
			end
			setShown(false)
		end
		first.current = false
		return nil
	end, { visible })
	return scaleRef, shown
end

--[[
	props:
	  title, icon (Assets / Icons key / id), headerVariant (hue/role/Color3; default "cyan" Toy,
	                  "info" Glass)
	  size            "S" | "M" | "L" | "Wide" | "Dialog" | "Panel" | Vector2 (default 760 x 600)
	  visible         default true (animated open/close)
	  onClose()       shows the close button
	  chips           { { icon, text, onPlus?, plusTag?, warn?, tooltip?, style? } } header chips
	  headerContent   other elements right-aligned in the header, after the chips (Tabs
	                  placement = "header", a gift-mode button)
	  line            "Rebirth resets your level!" | { text, style? (default "error") }
	  footer          an element pinned at the body's bottom (ActionBar)
	  footerHeight    its height (default MenuLayout.actionBarHeight(footer.props))
	  empty           { icon, text, action? } EmptyState in place of the children
	  frame           "window" (default) | "panel"
	  overlay         elements positioned against the whole window (Tabs placement = "outside")
	  galaxy          animated galaxy background in the body
	  padding         body padding (default preset)
	  children        body content (fills the main region: under the line, above the footer)
	  Position (default centre, y = layout.window.centerY), AnchorPoint (default 0.5, 0.5), ZIndex
]]
local function Window(props: any)
	local theme = Provider.useTheme()
	local preset = theme.preset
	local w = preset.window
	local hdr = w.header
	local glass = preset.recipe == "glass"
	local sc = Provider.useScale()
	local visible = props.visible ~= false
	local panel = props.frame == "panel"
	local scaleRef, shown = useOpenMotion(visible)
	local headerVariant = props.headerVariant or (if glass then "info" else "cyan")
	local padding = props.padding or w.padding
	local headerH = hdr.height
	local closeSize: Vector2 = w.close
	if sc.touch then
		-- (CloseButton grows to 48 pt on touch: reserve what it really takes)
		local minDesign = theme.layout.touch.closeMin / sc.scale
		closeSize = Vector2.new(math.max(closeSize.X, minDesign), math.max(closeSize.Y, minDesign))
	end
	-- on touch the window stays under the topbar and off the thumbstick and jump
	-- button (MenuLayout.windowRect); the panel frame's close floats outside its right edge
	local placed = MenuLayout.windowRect(theme.layout, props.size, sc, {
		extent = if panel and props.onClose then { right = 16 + math.ceil(closeSize.X) } else nil,
	})
	local size: Vector2 = placed.size
	local faceH = headerH - hdr.lip - 2 * hdr.outlineWidth

	-- header pieces ---------------------------------------------------------
	local iconSize = math.floor(headerH * hdr.iconScale)
	local titleX
	local headerChildren: any = {}
	if props.icon then
		if hdr.iconInside then
			headerChildren.Icon = e(Icon, {
				image = props.icon,
				size = iconSize,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 6, 0.5, 0),
				Rotation = hdr.iconRotation,
				ZIndex = 4,
			})
			titleX = 6 + iconSize + 10
		else
			titleX = math.floor(iconSize * 0.72)
		end
	else
		titleX = 20
	end
	local rightReserve = if props.onClose then closeSize.X + 16 else 16
	-- the chips' width is estimated so a long title shrinks before it runs under them
	local function chipWidth(chip: any): number
		return 70 + math.floor(#tostring(chip.text or "") * 43 * 0.62) + (if chip.onPlus then 46 else 0) + 24
	end
	-- a narrow window drops its LAST chips until the title fits at 70% (otherwise the title
	-- shrinks to one letter); the first chip (the currency) stays
	local chips = table.clone(props.chips or {})
	-- (MenuLayout.titleMin: 70% of the title's width plus a margin, since the width estimate runs
	-- short and a short title wrapped mid-word beside a wide chip)
	local titleMin = MenuLayout.titleMin(props.title or "", hdr.titleSize)
	local function chipsWidth(): number
		local sum = 0
		for _, chip in chips do
			sum += chipWidth(chip)
		end
		return sum
	end
	while #chips > 1 and size.X - titleX - rightReserve - chipsWidth() < titleMin do
		table.remove(chips)
	end
	local chipReserve = chipsWidth()
	headerChildren.Title = e(StrokedText, {
		Text = props.title or "",
		TextSize = hdr.titleSize,
		strokeColor = hdr.titleStroke,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(titleX, 0),
		Size = UDim2.new(1, -titleX - rightReserve - chipReserve, 1, 0),
		fit = true,
		ZIndex = 4,
	})
	if props.headerContent or props.chips then
		local items: any = {}
		for i, chip in chips do -- (the chips that fit)
			items["Chip" .. i] = e(StatChip, {
				icon = chip.icon,
				text = chip.text,
				onPlus = chip.onPlus,
				plusTag = chip.plusTag,
				warn = chip.warn,
				tooltip = chip.tooltip,
				tooltipText = chip.tooltipText,
				style = chip.style,
				size = chip.size or math.floor(faceH * 0.8),
				LayoutOrder = i,
			})
		end
		items.Extra = e(React.Fragment, nil, props.headerContent)
		headerChildren.Extra = e("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -rightReserve, 0.5, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, -8),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 16),
			}),
			Items = e(React.Fragment, nil, items),
		})
	end
	if props.onClose then
		headerChildren.Close = e(CloseButton, {
			onActivated = props.onClose,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(if glass then 8 else 6), 0.5, 0),
			ZIndex = 5,
		})
	end

	local headerSlab = theme:slab(headerVariant)
	if not glass then
		-- game 4 headers use a black outline (windows are neutral surfaces)
		headerSlab = table.clone(headerSlab)
		headerSlab.outline = hdr.outline
		headerSlab.lip = hdr.outline
	end

	local header = e(Surface, {
		slab = headerSlab,
		outline = hdr.outlineWidth,
		rim = hdr.rimWidth,
		lip = hdr.lip,
		flat = hdr.lip == 0,
		radius = hdr.radius,
		shine = true,
		Size = UDim2.new(1, 0, 0, headerH),
		ZIndex = 3,
	}, headerChildren)

	-- body -------------------------------------------------------------------
	local bodyTop = if panel
		then MenuLayout.panelBodyTop(w)
		elseif glass then headerH - hdr.outlineWidth
		else headerH - w.bodyRadius - 4
	local bodyInsetX = if panel then 0 else hdr.overhang
	local empty = props.empty
	local line = props.line
	if type(line) == "string" then
		line = { text = line }
	end
	local footer = if empty then nil else props.footer
	local footerHeight = if footer
		then (props.footerHeight or MenuLayout.actionBarHeight(if type(footer) == "table" then footer.props else nil))
		else 0
	local regions = MenuLayout.windowRegions(size, w, {
		frame = props.frame,
		line = line ~= nil,
		footerHeight = footerHeight,
		padding = padding,
	})
	local function rect(r: any, z: number, children: any)
		return e("Frame", {
			Position = UDim2.fromOffset(r.x, r.y),
			Size = UDim2.fromOffset(r.w, r.h),
			BackgroundTransparency = 1,
			ZIndex = z,
		}, children)
	end
	local content = e(React.Fragment, nil, {
		Line = if line
			then rect(regions.line, 4, {
				Text = e(StrokedText, {
					Text = line.text or "",
					style = line.style or "error",
					TextSize = line.TextSize or 40,
					fit = true,
				}),
			})
			else nil,
		Main = rect(
			regions.main,
			4,
			if empty
				then { Empty = e(EmptyState, { icon = empty.icon, text = empty.text, action = empty.action }) }
				else props.children
		),
		Footer = if footer then rect(regions.footer, 5, { Footer = footer }) else nil,
	})

	local body
	if glass then
		body = e(Panel, {
			Position = UDim2.fromOffset(0, bodyTop),
			Size = UDim2.new(1, 0, 1, -bodyTop),
			color = w.body,
			transparency = w.bodyTransparency,
			outline = w.bodyOutline,
			outlineWidth = w.bodyOutlineWidth,
			ring = w.bodyRim,
			ringTransparency = w.bodyRimTransparency,
			ringWidth = w.bodyRimWidth,
			radius = w.bodyRadius,
			ZIndex = 1,
		}, {
			Galaxy = if props.galaxy
				then e(Galaxy, { radius = w.bodyRadius, Size = UDim2.fromScale(1, 1), ZIndex = 0 })
				else nil,
		})
	else
		body = e(Surface, {
			slab = {
				outline = w.bodyOutline,
				lip = w.bodyOutline,
				rimTop = w.bodyRim,
				rimBottom = w.bodyRim,
				rimTransparency = 0,
				fill = ColorSequence.new(w.body),
				fillRotation = 90,
			},
			outline = w.bodyOutlineWidth,
			rim = w.bodyRimWidth,
			lip = w.bodyLip,
			radius = w.bodyRadius,
			studs = if props.galaxy then false else preset.studs.bodyTile,
			studTransparency = preset.studs.onWhite,
			Position = UDim2.fromOffset(bodyInsetX, bodyTop),
			Size = UDim2.new(1, -2 * bodyInsetX, 1, -bodyTop),
			ZIndex = 1,
		}, {
			Galaxy = if props.galaxy
				then e(Galaxy, { radius = w.bodyRadius - w.bodyOutlineWidth, Size = UDim2.fromScale(1, 1), ZIndex = 0 })
				else nil,
		})
	end

	-- glass icon overhangs the top-left corner
	local overhangIcon = if props.icon and not hdr.iconInside
		then e(Icon, {
			image = props.icon,
			size = iconSize,
			Position = UDim2.fromOffset(-math.floor(iconSize * 0.18), -math.floor(iconSize * 0.12)),
			Rotation = hdr.iconRotation,
			ZIndex = 6,
		})
		else nil

	-- panel frame: the title straddles the body's top edge, the close floats outside
	local panelTitle, panelClose = nil, nil
	if panel then
		header = nil
		local ts = MenuLayout.panelTitleSize(w)
		panelTitle = e(StrokedText, {
			Text = props.title or "",
			TextSize = ts,
			strokeColor = hdr.titleStroke,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, bodyTop),
			Size = UDim2.new(0.8, 0, 0, ts + 8),
			fit = true,
			ZIndex = 6,
		})
		if props.onClose then
			panelClose = e(CloseButton, {
				onActivated = props.onClose,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(1, 16, 0, bodyTop),
				ZIndex = 7,
			})
		end
		overhangIcon = if props.icon
			then e(Icon, {
				image = props.icon,
				size = math.floor(ts * 1.5),
				AnchorPoint = Vector2.new(0.35, 0.5),
				Position = UDim2.fromOffset(0, bodyTop),
				Rotation = hdr.iconRotation,
				ZIndex = 6,
			})
			else nil
	end

	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position
			or (if placed.mode == "desktop"
				then UDim2.fromScale(0.5, theme.layout.window.centerY)
				else UDim2.fromOffset(placed.centre.X, placed.centre.Y)),
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		ZIndex = props.ZIndex or theme.z.window,
		Visible = shown,
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { ref = scaleRef }),
		Body = body,
		Header = header,
		HeaderIcon = overhangIcon,
		PanelTitle = panelTitle,
		PanelClose = panelClose,
		Content = content,
		Overlay = if props.overlay
			then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8 }, props.overlay)
			else nil,
	})
end

return Window
