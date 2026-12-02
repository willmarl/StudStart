-- StudKit/Components/ScrollGrid
-- A scrolling grid (or list) of cards with the themed scrollbar (a thin rounded thumb, no
-- track: Toy grey 8 px, Glass white-50% 6 px, `preset.scroll`). One gap token both ways.
-- Cells pop in on mount, staggered by motion.stagger (0.03 s) like every list that pops in.
-- `list = true` stacks items of their own heights in one column (window bodies with
-- sections: text, a row of cards, a button), centred, scrolling when they don't fit.
-- `sections` flows several titled sections through one scroll (docs/MENUS.md M2, 4.18): each a
-- centred SectionLabel, an optional full-width hero (FeaturedCard), then its grid of cells.
-- `empty` shows a designed EmptyState when there is nothing to show (MENUS 1.13).
-- `jump = { title, key }` (sections) scrolls so that section's title sits at the top: when it
-- mounts and whenever `key` changes (a menu opened "at" a section, e.g. a shop opened from a HUD
-- counter). It re-aims for a moment while the window pops in, then leaves the scroll to you.
-- Core/MenuLayout.gridColumns(width, cell.X, gap, padding, scrollbar) gives the columns' rects,
-- so an ActionBar under the grid can line its buttons up with them.

local RunService = game:GetService("RunService")

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local SectionLabel = require(script.Parent.SectionLabel)
local EmptyState = require(script.Parent.EmptyState)

local e = React.createElement

local function Cell(props: any)
	local scaleRef = Motion.usePopIn(props.popFrom, props.delay)
	return e("Frame", {
		BackgroundTransparency = 1,
		LayoutOrder = props.order,
		Size = props.Size,
		AutomaticSize = if props.autoY then Enum.AutomaticSize.Y elseif props.auto then Enum.AutomaticSize.XY else nil,
	}, {
		Scale = e("UIScale", { ref = if props.pop then scaleRef else nil }),
		Item = props.item,
	})
end

--[[
	props:
	  items          array of elements (each sized to `cell`)
	  cell           Vector2 cell size in design px (default 180 x 210)
	  list           one column, each item its own size (no cell); `gap` between items
	  gap            design px (default theme.space.md)
	  padding        inner padding (default gap; leaves room for hover growth)
	  direction      "y" (default, rows wrap and scroll down) | "x" (one row, scrolls sideways)
	  align          Enum.HorizontalAlignment for rows (default Center)
	  sections       { { title?, hero? (element), items, cell? } } one scroll of titled sections
	  empty          { icon, text, action? } shown when there are no items (EmptyState)
	  popIn          default true: cells pop 0.85 -> 1 staggered
	  jump           { title, key } (sections): scroll to the section titled `title` (see above)
	  Size, Position, AnchorPoint, LayoutOrder, ZIndex, Visible
]]
-- Scroll `frame` one step towards its child `target` sitting `pad` below the top. Run every frame
-- for a moment: a UIScale above (the window popping in, the HUD's scale) makes screen and canvas
-- distances differ a little, so it closes in over a few frames instead of trusting one measure.
-- (Roblox keeps CanvasPosition inside the canvas.)
local function aim(frame: ScrollingFrame, target: GuiObject, pad: number)
	if frame.AbsoluteWindowSize.Y <= 0 then
		return
	end
	local dy = target.AbsolutePosition.Y - frame.AbsolutePosition.Y - pad
	frame.CanvasPosition = Vector2.new(frame.CanvasPosition.X, math.max(0, frame.CanvasPosition.Y + dy))
end

local function useJump(frameRef: any, jump: any, sections: { any }?, pad: number)
	local key = if jump then jump.key else nil
	React.useEffect(function()
		if not jump or not sections then
			return nil
		end
		-- the title's LayoutOrder, counted the way the render below counts them
		local order, at = 0, nil
		for _, section in sections do
			if section.title then
				order += 1
				if section.title == jump.title then
					at = order
					break
				end
			end
			order += (if section.hero then 1 else 0) + (if section.items and #section.items > 0 then 1 else 0)
		end
		if not at then
			return nil
		end
		local function find(frame: ScrollingFrame): GuiObject?
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") and child.LayoutOrder == at then
					return child
				end
			end
			return nil
		end
		local started = os.clock()
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function()
			local frame = frameRef.current
			local target = frame and find(frame)
			if frame and target then
				aim(frame, target, pad)
			end
			if os.clock() - started > 0.6 and conn then
				conn:Disconnect()
			end
		end)
		return function()
			if conn then
				conn:Disconnect()
			end
		end
	end, { key, jump and jump.title } :: { any })
end

local function ScrollGrid(props: any)
	local theme = Provider.useTheme()
	local frameRef = React.useRef(nil :: ScrollingFrame?)
	local scroll = theme.preset.scroll
	local cell: Vector2 = props.cell or Vector2.new(180, 210)
	local gap = props.gap or theme.space.md
	local pad = props.padding or gap
	local horizontal = props.direction == "x"
	local pop = props.popIn ~= false
	useJump(frameRef, props.jump, props.sections, pad)

	local count = #(props.items or {})
	for _, section in props.sections or {} do
		count += #(section.items or {}) + (if section.hero then 1 else 0)
	end
	if count == 0 and props.empty then
		return e(EmptyState, {
			icon = props.empty.icon,
			text = props.empty.text,
			action = props.empty.action,
			Size = props.Size,
			Position = props.Position,
			AnchorPoint = props.AnchorPoint,
			LayoutOrder = props.LayoutOrder,
			ZIndex = props.ZIndex,
		})
	end

	if props.sections then
		local kids: any = {
			List = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, gap),
			}),
			Pad = e("UIPadding", {
				PaddingLeft = UDim.new(0, pad),
				PaddingRight = UDim.new(0, pad + scroll.thickness),
				PaddingTop = UDim.new(0, pad),
				PaddingBottom = UDim.new(0, pad),
			}),
		}
		local order, n = 0, 0
		for si, section in props.sections do
			if section.title then
				order += 1
				kids[string.format("S%02d_Title", si)] = e(SectionLabel, {
					text = section.title,
					gap = if si == 1 then 0 else nil,
					LayoutOrder = order,
				})
			end
			if section.hero then
				order += 1
				n += 1
				-- (the hero may size itself to the scroll's width: UDim2.new(1, 0, 0, h))
				kids[string.format("S%02d_Hero", si)] = e(Cell, {
					order = order,
					item = section.hero,
					pop = pop,
					Size = UDim2.fromScale(1, 0),
					autoY = true,
					delay = 0,
				})
			end
			if section.items and #section.items > 0 then
				order += 1
				local sc: Vector2 = section.cell or cell
				local cells: any = {
					Grid = e("UIGridLayout", {
						CellSize = UDim2.fromOffset(sc.X, sc.Y),
						CellPadding = UDim2.fromOffset(gap, gap),
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = props.align or Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Top,
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
				}
				for i, item in section.items do
					n += 1
					cells["C" .. string.format("%03d", i)] = e(Cell, {
						order = i,
						item = item,
						pop = pop,
						delay = math.min(n - 1, 20) * theme.motion.stagger,
					})
				end
				kids[string.format("S%02d_Grid", si)] = e("Frame", {
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = order,
				}, cells)
			end
		end
		return e("ScrollingFrame", {
			ref = frameRef,
			Size = props.Size or UDim2.fromScale(1, 1),
			Position = props.Position,
			AnchorPoint = props.AnchorPoint,
			LayoutOrder = props.LayoutOrder,
			ZIndex = props.ZIndex,
			Visible = props.Visible,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = scroll.thickness,
			ScrollBarImageColor3 = scroll.color,
			ScrollBarImageTransparency = scroll.transparency,
			TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
			BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
			ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		}, kids)
	end

	local children: any = {
		Grid = if props.list
			then e("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = props.align or Enum.HorizontalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, gap),
			})
			else e("UIGridLayout", {
				CellSize = UDim2.fromOffset(cell.X, cell.Y),
				CellPadding = UDim2.fromOffset(gap, gap),
				FillDirection = if horizontal then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
				FillDirectionMaxCells = if horizontal then 1 else 0,
				HorizontalAlignment = props.align or Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Top,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		Pad = e("UIPadding", {
			PaddingLeft = UDim.new(0, pad),
			PaddingRight = UDim.new(0, pad + (if horizontal then 0 else scroll.thickness)),
			PaddingTop = UDim.new(0, pad),
			PaddingBottom = UDim.new(0, pad + (if horizontal then scroll.thickness else 0)),
		}),
	}
	for i, item in props.items or {} do
		children["C" .. string.format("%03d", i)] = e(Cell, {
			order = i,
			item = item,
			pop = pop,
			auto = props.list == true,
			delay = (i - 1) * theme.motion.stagger,
		})
	end

	return e("ScrollingFrame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y,
		ScrollingDirection = if horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
		ScrollBarThickness = scroll.thickness,
		ScrollBarImageColor3 = scroll.color,
		ScrollBarImageTransparency = scroll.transparency,
		TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollingEnabled = true,
	}, children)
end

return ScrollGrid
