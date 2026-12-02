-- StudKit/Components/HexMap
-- A pannable, zoomable hexagon map for skill trees and world maps (flat-top hexes, axial
-- q / r, Core/Geometry). Each node is drawn as a hex slab in the kit's recipe: a dark outline,
-- a pale rim and the variant's gradient fill (owned bright, locked darkened, unknown black),
-- a white outline when selected and the hover pop. The game draws what sits on each hex
-- (icon, name, price) with `renderContent`.
--
-- Input: drag to pan (mouse or one finger), scroll or pinch to zoom about the pointer, tap a
-- hex to select it (a tap on empty space clears the selection). Taps and hover are
-- hit-tested with the hex maths (Geometry.hexAtPoint), so they are exact at any zoom: the
-- pointer's InputObject.Position and the map's AbsolutePosition share one space (both
-- exclude the topbar inset, whatever IgnoreGuiInset says), so no inset is ever added, and
-- the screen scale is measured from a probe frame, so any UIScale above the map counts.
-- Panning moves one canvas and zooming sets one UIScale, so the hexes never re-layout.
--
-- Art: each slab's outer edge (its outline) is `fill` of the cell, so neighbours never
-- overlap at rest (fill < 1 leaves a gap), and the hover pop is capped so even a popped
-- hex stays inside its cell; a hovered or selected hex draws above its neighbours.
-- Full-screen maps sit on a dim backdrop (STYLE "Menus": dim only for full-screen overlays).

local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Assets = require(script.Parent.Parent.Core.Assets)
local Color = require(script.Parent.Parent.Core.Color)
local Geometry = require(script.Parent.Parent.Core.Geometry)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

local DRAG_SLOP = 8 -- screen px a press may move and still count as a tap
local UNKNOWN = Color3.fromHex("#0C0E1A")
local PROBE = 100 -- design px: the probe frame that measures the screen scale

local key = Geometry.hexKey -- ("q,r", never "-0")

-- One hex slab. Memoised: only the hexes whose look / state changed re-render.
local HexCell = React.memo(function(props: any)
	local theme = Provider.useTheme()
	local look = props.look or {}
	local scaleRef = React.useRef(nil)
	local slab = if look.unknown then theme:slab(UNKNOWN) else theme:slab(look.variant or "neutral", look.disabled)
	local outline = if props.selected
		then theme.preset.selectedOutline
		elseif look.outline then look.outline
		elseif look.unknown then Color3.fromHex("#000000")
		else slab.outline
	local image = props.image
	-- the outline is the slab's outer edge (the whole cell); a selected or outlined hex gets
	-- a thicker ring by drawing its rim and fill smaller, never by growing past the cell
	local thick = props.selected or look.outline ~= nil
	local rimSize = if thick then 0.885 else 0.925
	local fillSize = if thick then 0.825 else 0.865

	React.useEffect(function()
		local s = scaleRef.current
		if s then
			local pop = props.hoverScale or theme.preset.hoverScale
			Motion.tween(s, if props.hovered then Motion.info.hoverIn else Motion.info.hoverOut, {
				Scale = if props.hovered then math.min(look.hoverScale or pop, pop) else 1,
			})
		end
	end, { props.hovered })

	React.useEffect(function()
		-- a pop when the node is bought (look.owned flips on)
		local s = scaleRef.current
		if s and props.look and props.look.owned and props.wasOwned == false and not Motion.reduced() then
			s.Scale = 1.3
			Motion.tween(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		end
	end, { props.look and props.look.owned })

	return e("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(props.x, props.y),
		Size = UDim2.fromOffset(props.size, props.size),
		BackgroundTransparency = 1,
		ZIndex = if props.hovered then 6 elseif props.selected then 5 else 3, -- (above its neighbours)
	}, {
		Scale = e("UIScale", { ref = scaleRef }),
		Outline = if look.bare then nil else e("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = image,
			ImageColor3 = outline,
			ZIndex = 1,
		}),
		Rim = if look.bare then nil else e("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(rimSize, rimSize),
			BackgroundTransparency = 1,
			Image = image,
			ImageColor3 = slab.rimTop,
			ZIndex = 2,
		}),
		Fill = if look.bare then nil else e("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(fillSize, fillSize),
			BackgroundTransparency = 1,
			Image = image,
			ImageColor3 = Color3.new(1, 1, 1),
			ImageTransparency = look.fade or 0,
			ZIndex = 3,
		}, {
			Gradient = e("UIGradient", { Color = slab.fill, Rotation = slab.fillRotation }),
		}),
		Content = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, props.content),
	})
end)

--[[
	props:
	  nodes          { { id, q, r, ... } }   (extra fields are the game's)
	  getLook(node)  -> { variant = role/hue/Color3, disabled?, unknown?, owned?, outline? (Color3),
	                      fade? (fill transparency), bare? (no slab: renderContent draws it all),
	                      hoverScale? (this hex's hover pop, at most the default) }
	  renderContent(node, look, state) -> children drawn on the hex (state = { selected, hovered })
	  selected       id | nil
	  onSelect(id?)  tap (nil = empty space)
	  radius         centre-to-corner design px at zoom 1 (default 52)
	  fill           the slab's outer edge as a share of its cell (default 0.94; the rest is the
	                 gap between neighbours; the hover pop never grows a slab past its cell)
	  gridRadius     faint empty hexes this far out (default 0 = none)
	  labels         { { q, r, text, style?, color? } } (branch names past their ends)
	  image          hex image id (default Assets.hex)
	  zoom           initial zoom (default 1); minZoom 0.4, maxZoom 1.7
	  active         input on (default true; false while another window is on top)
	  blockers       { ref } overlays (cards, bars) that must not pan the map
	  apiRef         ref -> { setView(zoom, x, y), nodeAt(point) -> id?, centreOf(id) -> point?,
	                 view() } (points in InputObject.Position / AbsolutePosition space)
	  Size, Position, ZIndex
]]
local function HexMap(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local radius = props.radius or 52
	local fill = props.fill or 0.94
	-- the hover pop, capped so a popped slab stays inside its cell (no overlap, outline intact)
	local hoverScale = math.min(theme.preset.hoverScale, 0.99 / fill)
	local minZoom, maxZoom = props.minZoom or 0.4, props.maxZoom or 1.7
	local image = props.image or Assets.hex
	local mapRef = React.useRef(nil)
	local probeRef = React.useRef(nil)
	local pan, setPan = React.useBinding(Vector2.zero)
	local zoom, setZoom = React.useBinding(props.zoom or 1)
	local view = React.useRef({ pan = Vector2.zero, zoom = props.zoom or 1 })
	local hovered, setHovered = React.useState(nil :: string?)
	local ownedBefore = React.useRef({} :: { [string]: boolean })

	local byKey = React.useMemo(function()
		local m = {}
		for _, node in props.nodes or {} do
			m[key(node.q, node.r)] = node
		end
		return m
	end, { props.nodes })

	-- view helpers (screen px <-> design px through the Provider's scale)
	local function limitPan(p: Vector2, z: number): Vector2
		local limit = radius * 1.5 * ((props.gridRadius or 6) + 1) * z
		return Vector2.new(math.clamp(p.X, -limit, limit), math.clamp(p.Y, -limit, limit))
	end
	local function apply(p: Vector2, z: number)
		z = math.clamp(z, minZoom, maxZoom)
		p = limitPan(p, z)
		view.current.pan, view.current.zoom = p, z
		setPan(p)
		setZoom(z)
	end

	local function mapCentre(): Vector2
		local map = mapRef.current
		return map.AbsolutePosition + map.AbsoluteSize / 2
	end
	-- screen px per design px, measured (the Provider's UIScale and any other above the map)
	local function screenScale(): number
		local probe = probeRef.current
		local measured = if probe then probe.AbsoluteSize.X / PROBE else 0
		return if measured > 0 then measured else sc.scale
	end
	local function nodeAt(point: Vector2): any?
		if not mapRef.current then
			return nil
		end
		local q, r = Geometry.hexAtPoint(point, mapCentre(), view.current.pan, view.current.zoom, screenScale(), radius)
		return byKey[key(q, r)]
	end

	if props.apiRef then
		props.apiRef.current = {
			setView = function(z: number?, x: number?, y: number?)
				apply(Vector2.new(x or 0, y or 0), z or view.current.zoom)
			end,
			nodeAt = function(point: Vector2): string?
				local n = nodeAt(point)
				return n and n.id
			end,
			centreOf = function(id: string): Vector2?
				for _, n in props.nodes or {} do
					if n.id == id and mapRef.current then
						return Geometry.hexScreenCentre(n.q, n.r, mapCentre(), view.current.pan, view.current.zoom, screenScale(), radius)
					end
				end
				return nil
			end,
			view = function()
				return { zoom = view.current.zoom, pan = view.current.pan }
			end,
		}
	end

	-- input ---------------------------------------------------------------------
	local latest = React.useRef(props)
	latest.current = props
	React.useEffect(function()
		if props.active == false then
			return nil
		end
		local press: { start: Vector2, pan: Vector2, moved: boolean }? = nil
		local touches: { [InputObject]: Vector2 } = {}
		local pinch: { dist: number, zoom: number }? = nil
		-- (the same space as AbsolutePosition: never add GuiService:GetGuiInset() here)
		local function screen(input: InputObject): Vector2
			return Vector2.new(input.Position.X, input.Position.Y)
		end
		local function inside(g: GuiObject?, p: Vector2): boolean
			if not g or not g.Visible then
				return false
			end
			local a, s = g.AbsolutePosition, g.AbsoluteSize
			return p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y
		end
		local function blocked(p: Vector2): boolean
			if not inside(mapRef.current, p) then
				return true
			end
			for _, ref in latest.current.blockers or {} do
				if inside(ref.current, p) then
					return true
				end
			end
			return false
		end
		local function count(): number
			local n = 0
			for _ in touches do
				n += 1
			end
			return n
		end
		local function pinchState(): (Vector2, number)
			local list = {}
			for _, p in touches do
				table.insert(list, p)
			end
			return (list[1] + list[2]) / 2, (list[1] - list[2]).Magnitude
		end
		local function zoomAbout(newZoom: number, around: Vector2)
			local s = screenScale()
			local z = math.clamp(newZoom, minZoom, maxZoom)
			local rel = (around - mapCentre()) / s
			apply(Geometry.zoomAbout(view.current.pan, rel, view.current.zoom, z), z)
		end

		local conns = {}
		table.insert(
			conns,
			UserInputService.InputBegan:Connect(function(input)
				local t = input.UserInputType
				if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
					return
				end
				local p = screen(input)
				if blocked(p) then
					return
				end
				if t == Enum.UserInputType.Touch then
					touches[input] = p
					if count() == 2 then
						local _, dist = pinchState()
						pinch = { dist = math.max(dist, 1), zoom = view.current.zoom }
						press = nil
						return
					end
				end
				press = { start = p, pan = view.current.pan, moved = false }
			end)
		)
		table.insert(
			conns,
			UserInputService.InputChanged:Connect(function(input)
				local t = input.UserInputType
				if t == Enum.UserInputType.Touch and touches[input] then
					touches[input] = screen(input)
					if pinch and count() >= 2 then
						local mid, dist = pinchState()
						zoomAbout(pinch.zoom * dist / pinch.dist, mid)
						return
					end
				end
				if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then
					return
				end
				local p = screen(input)
				if press then
					local delta = p - press.start
					if delta.Magnitude > DRAG_SLOP then
						press.moved = true
					end
					if press.moved then
						apply(press.pan + delta / screenScale(), view.current.zoom)
					end
				elseif t == Enum.UserInputType.MouseMovement then
					local node = if blocked(p) then nil else nodeAt(p)
					setHovered(node and node.id)
				end
			end)
		)
		table.insert(
			conns,
			UserInputService.InputEnded:Connect(function(input)
				local t = input.UserInputType
				if t == Enum.UserInputType.Touch then
					touches[input] = nil
					if count() < 2 then
						pinch = nil
					end
				end
				if not press or (t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch) then
					return
				end
				local tap = not press.moved
				press = nil
				if tap then
					local node = nodeAt(screen(input))
					if node then
						Sound.play("click")
					end
					local onSelect = latest.current.onSelect
					if onSelect then
						onSelect(node and node.id)
					end
				end
			end)
		)
		local action = "StudKitHexMap" .. HttpService:GenerateGUID(false)
		ContextActionService:BindActionAtPriority(action, function(_, state, input)
			if blocked(screen(input)) then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Change then
				zoomAbout(view.current.zoom * (if input.Position.Z > 0 then 1.12 else 1 / 1.12), screen(input))
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 10, Enum.UserInputType.MouseWheel)
		return function()
			for _, c in conns do
				c:Disconnect()
			end
			ContextActionService:UnbindAction(action)
		end
	end, { props.active, sc.scale, byKey } :: { any })

	-- drawing ---------------------------------------------------------------------
	local cell = radius * 2 * fill
	local canvas: any = {
		Zoom = e("UIScale", { Scale = zoom }),
	}
	if (props.gridRadius or 0) > 0 then
		for i, h in Geometry.hexSpiral(props.gridRadius) do
			if not byKey[key(h[1], h[2])] then
				local x, y = Geometry.hexToPixel(h[1], h[2], radius)
				canvas["G" .. i] = e("ImageLabel", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(x, y),
					Size = UDim2.fromOffset(cell, cell),
					BackgroundTransparency = 1,
					Image = image,
					ImageColor3 = Color.mix(theme.baseColors.dark, Color3.new(1, 1, 1), 0.15),
					ImageTransparency = 0.72,
					ZIndex = 1,
				})
			end
		end
	end
	for i, l in props.labels or {} do
		local x, y = Geometry.hexToPixel(l.q, l.r, radius)
		canvas["L" .. i] = e(StrokedText, {
			Text = l.text,
			TextSize = l.TextSize or 26,
			style = l.style,
			color = l.color,
			AutomaticSize = Enum.AutomaticSize.XY,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			ZIndex = 2,
		})
	end
	local owned = ownedBefore.current
	for _, node in props.nodes or {} do
		local x, y = Geometry.hexToPixel(node.q, node.r, radius)
		local look = props.getLook and props.getLook(node) or {}
		local state = { selected = props.selected == node.id, hovered = hovered == node.id }
		canvas["H" .. node.id] = e(HexCell, {
			x = x,
			y = y,
			size = cell,
			image = image,
			look = look,
			hoverScale = hoverScale,
			wasOwned = owned[node.id],
			selected = state.selected,
			hovered = state.hovered,
			content = props.renderContent and props.renderContent(node, look, state) or nil,
		})
	end
	React.useEffect(function()
		local now = {}
		for _, node in props.nodes or {} do
			local look = props.getLook and props.getLook(node) or {}
			now[node.id] = look.owned == true
		end
		ownedBefore.current = now
	end)

	return e("Frame", {
		ref = mapRef,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Active = true,
	}, {
		-- (measures the screen scale; transparent, so it draws nothing but keeps its AbsoluteSize)
		Probe = e("Frame", {
			ref = probeRef,
			Size = UDim2.fromOffset(PROBE, PROBE),
			BackgroundTransparency = 1,
		}),
		Canvas = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = pan:map(function(p: Vector2)
				return UDim2.new(0.5, p.X, 0.5, p.Y)
			end),
			Size = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
		}, canvas),
	})
end

return HexMap
