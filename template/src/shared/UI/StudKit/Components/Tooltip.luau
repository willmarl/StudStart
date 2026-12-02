-- StudKit/Components/Tooltip
-- Dark fill (black 90%) + white inner ring + dark outer line; coloured title + white body.
-- High contrast over any world. Fades in and rises 6 px (0.12 s). Anchor it above its target
-- (AnchorPoint 0.5, 1). On touch, show it on tap instead of hover.
-- Layering: Position / AnchorPoint are relative to the element you mount it in (its parent's
-- rect), but the panel itself is drawn in the Provider's top layer (Provider.useLayer, a portal
-- over every window, ZIndexBehavior Sibling or Global), so a tooltip in a window header is never
-- hidden behind the window body and never grows an AutomaticSize parent (header chips used to
-- jump). It follows its spot every frame and hides with it. `layer = false` draws it in place.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Panel = require(script.Parent.Parent.Primitives.Panel)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

--[[
	props:
	  title, titleStyle (textStyles key, default "error" = red like game 3's friend bonus)
	  text           body (wraps)
	  stats          { { icon, text, style? } ... } icon rows (stat preview)
	  width          design px (default 320)
	  visible        default true
	  layer          false: draw in place (inside the parent) instead of the top layer
	  Position, AnchorPoint (default 0.5, 1), ZIndex  (relative to the parent's rect)
]]

-- Is `gui` drawn? (every GuiObject up to its LayerCollector visible, the collector enabled)
local function drawn(gui: Instance?): boolean
	local node = gui
	if not node or not node.Parent then
		return false
	end
	while node do
		if node:IsA("LayerCollector") then
			return (node :: any).Enabled ~= false
		end
		if node:IsA("GuiObject") and not (node :: any).Visible then
			return false
		end
		node = node.Parent
	end
	return false
end

local function Tooltip(props: any)
	local theme = Provider.useTheme()
	local tip = theme.preset.tooltip
	local groupRef = React.useRef(nil)
	local rise, setRise = React.useBinding(6)
	local visible = props.visible ~= false
	local width = props.width or 320
	-- the panel is sized to its rows by measuring them (a CanvasGroup's AutomaticSize can't
	-- see past a full-size background child, so wrapped body text used to be cut off)
	local sc = Provider.useScale()
	local height, setHeight = React.useBinding(48)
	-- top-layer placement: the anchor is an invisible frame covering the parent's rect
	local layer = if props.layer ~= false then Provider.useLayer() else nil
	local portal = Packages.ReactRoblox and Packages.ReactRoblox.createPortal
	local inLayer = layer ~= nil and portal ~= nil
	local anchorRef = React.useRef(nil)
	local place, setPlace = React.useBinding(Vector2.zero)
	local onScreen, setOnScreen = React.useBinding(not inLayer)
	local anchorPoint = props.AnchorPoint or Vector2.new(0.5, 1)
	local offset: UDim2 = props.Position or UDim2.new()

	local function follow()
		local a = anchorRef.current
		local root = layer and layer.Parent
		if not (inLayer and a and root and root:IsA("GuiObject")) then
			return
		end
		-- screen px per design px (the layer sits at the Provider root's top-left, unsized)
		local k = (root :: GuiObject).AbsoluteSize.X / math.max(1, sc.design.X)
		if k <= 0 then
			return
		end
		local ax = (a.AbsolutePosition.X - layer.AbsolutePosition.X) / k
		local ay = (a.AbsolutePosition.Y - layer.AbsolutePosition.Y) / k
		local x = ax + offset.X.Scale * a.AbsoluteSize.X / k + offset.X.Offset
		local y = ay + offset.Y.Scale * a.AbsoluteSize.Y / k + offset.Y.Offset
		-- keep it on the screen sideways
		local margin = 8
		local left = math.clamp(x - anchorPoint.X * width, margin, math.max(margin, sc.design.X - width - margin))
		setPlace(Vector2.new(math.floor(left + anchorPoint.X * width), math.floor(y)))
		setOnScreen(drawn(a))
	end
	React.useLayoutEffect(follow)
	Motion.useFrame(follow, inLayer)

	React.useEffect(function()
		local g = groupRef.current
		if not g then
			return
		end
		if visible then
			if inLayer then
				g.GroupTransparency = 1 -- (placed first, then faded in)
			end
			Motion.tween(
				g,
				TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ GroupTransparency = 0 }
			)
			if Motion.reduced() then
				setRise(0)
			else
				task.spawn(function()
					local t0 = os.clock()
					while os.clock() - t0 < 0.12 do
						setRise(6 * (1 - (os.clock() - t0) / 0.12))
						task.wait()
					end
					setRise(0)
				end)
			end
		else
			Motion.tween(g, TweenInfo.new(0.1), { GroupTransparency = 1 })
		end
	end, { visible, inLayer } :: { any })

	local rows: any = {
		Padding = e("UIPadding", {
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 14),
		}),
		Layout = e("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 4),
		}),
	}
	if props.title then
		rows.Title = e(StrokedText, {
			Text = props.title,
			TextSize = 28,
			style = props.titleStyle or "error",
			Size = UDim2.new(1, 0, 0, 32),
			LayoutOrder = 1,
		})
	end
	if props.text then
		rows.Body = e("TextLabel", {
			Text = props.text,
			TextSize = 22,
			FontFace = theme:font(),
			TextColor3 = Color3.new(1, 1, 1),
			TextWrapped = true,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromScale(1, 0),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
		})
	end
	for i, stat in props.stats or {} do
		rows["Stat" .. i] = e("Frame", {
			Size = UDim2.new(1, 0, 0, 34),
			BackgroundTransparency = 1,
			LayoutOrder = 2 + i,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			Icon = e(Icon, { image = stat.icon, size = 30, LayoutOrder = 1 }),
			Text = e(StrokedText, {
				Text = stat.text,
				TextSize = 28,
				style = stat.style or "white",
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			}),
		})
	end

	local panel = e("CanvasGroup", {
		ref = groupRef,
		Size = height:map(function(h)
			return UDim2.fromOffset(width, h)
		end),
		Position = if inLayer
			then React.joinBindings({ rise = rise, place = place }):map(function(v)
				return UDim2.fromOffset(v.place.X, v.place.Y + v.rise)
			end)
			else rise:map(function(y)
				return offset + UDim2.fromOffset(0, y)
			end),
		AnchorPoint = anchorPoint,
		-- (in the top layer it also tops a ZIndexBehavior.Global gui)
		ZIndex = if inLayer then theme.z.layer else (props.ZIndex or theme.z.tooltip),
		Visible = if inLayer then onScreen else nil,
		BackgroundTransparency = 1,
		GroupTransparency = if visible and not inLayer then 0 else 1,
	}, {
		Panel = e(Panel, {
			AutomaticSize = nil,
			Size = UDim2.fromScale(1, 1),
			color = tip.fill,
			transparency = tip.fillTransparency,
			outline = tip.outline,
			outlineWidth = 2,
			ring = tip.ring,
			ringTransparency = 0,
			ringWidth = tip.ringWidth,
			radius = tip.radius,
		}),
		Rows = e("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromScale(1, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
			[React.Change.AbsoluteSize] = function(rbx: Frame)
				setHeight(math.ceil(rbx.AbsoluteSize.Y / math.max(sc.scale, 0.01)))
			end,
		}, rows),
	})

	if not inLayer then
		return panel
	end
	-- an invisible frame over the parent's rect marks the spot; the panel goes to the top layer
	return e("Frame", {
		ref = anchorRef,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = false,
	}, {
		Portal = portal(panel, layer),
	})
end

return Tooltip
