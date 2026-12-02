-- StudKit/Components/ProgressBar
-- Studded light track + a separate rounded fill bar with its own outline, rim and studs
-- (game 4). The label is centred on the WHOLE bar, not on the fill. The fill never shrinks
-- below a short capsule, tweens on change (0.35 s Quad Out) and flashes white when full.
-- Optional animated diagonal stripes on the fill. Bars are not pressable: no lip on the fill.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Assets = require(script.Parent.Parent.Core.Assets)
local Color = require(script.Parent.Parent.Core.Color)
local Format = require(script.Parent.Parent.Core.Format)
local Motion = require(script.Parent.Parent.Core.Motion)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)

local e = React.createElement

--[[
	props:
	  value         0..1        (or current + max)
	  current, max  numbers -> default label "current/max" (short format)
	  label         string override (false = no label)
	  leftLabel, rightLabel   text inside the bar ends ("Level 69", "7.26k/301.71k")
	  icon          an icon at the left of the centred label (the unit: a trophy for wins)
	  unit          a word after the numbers ("Wins"): "[trophy] 2.1k/3.42k Wins" in one call
	  format        function(number) -> string for the current/max label (default Format.short)
	  variant       fill colour (default "success")
	  striped       animated diagonal stripes on the fill
	  size          Vector2 (default 531 x 64)
	  Size          UDim2 instead of size (a bar that spans its parent); `size.Y` / `height`
	                still sets the height used for the label
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function ProgressBar(props: any)
	local theme = Provider.useTheme()
	local whole = Provider.useWhole()
	local size: Vector2 = props.size or Vector2.new(531, props.height or 64)
	local value = props.value
	if value == nil and props.current and props.max then
		value = if props.max > 0 then props.current / props.max else 0
	end
	value = math.clamp(value or 0, 0, 1)
	local animated = Motion.useRollUp(value, theme.motion.progress)
	local stripePhase = Motion.useLoop(1.2, props.striped == true, 0)
	local flash, setFlash = React.useBinding(1)
	local prev = React.useRef(value)

	React.useEffect(function()
		if value >= 1 and prev.current < 1 and not Motion.reduced() then
			setFlash(0.2)
			task.delay(0.15, function()
				setFlash(1)
			end)
		end
		prev.current = value
	end, { value })

	local t = theme.preset.track
	local trackSlab = {
		outline = t.outline,
		lip = t.outline,
		rimTop = t.rim,
		rimBottom = t.rim,
		rimTransparency = 0,
		fill = Color.sequenceOf({ t.top, t.mid, t.bottom }),
		fillRotation = 90,
	}
	local m = theme:metrics("md")
	local radius = math.min(m.radius, math.floor(size.Y / 2))
	-- the fill sits on the track's outline (game 4: 1 px of the black track edge, then the fill's
	-- own tinted outline and rim); whole design px, since these are UDim offsets
	local trackLip = 2
	local inset = math.max(1, whole(m.outline, theme.preset.minStroke or 1) - 2)
	local minFill = math.floor(size.Y * 0.75)
	local labelSize = math.floor(size.Y * 0.52)

	local label = props.label
	if label == nil and props.current and props.max then
		label = if type(props.format) == "function"
			then props.format(props.current) .. "/" .. props.format(props.max)
			else Format.ratio(props.current, props.max, true)
	end
	if label and props.unit then
		label = label .. " " .. props.unit
	end

	local fillChildren: any = {}
	if props.striped and Assets.has(Assets.stripes) then
		fillChildren.Stripes = e("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 1,
		}, {
			Tiles = e("ImageLabel", {
				Size = UDim2.new(1, 64, 1, 0),
				Position = stripePhase:map(function(p)
					return UDim2.fromOffset(-64 + p * 64, 0)
				end),
				BackgroundTransparency = 1,
				Image = Assets.stripes,
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(64, 64),
				ImageTransparency = 0.8,
			}),
		})
	end
	fillChildren.Flash = e("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = flash,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, math.max(0, radius - inset)) }) })

	return e("Frame", {
		Size = props.Size or UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Track = e(Surface, {
			slab = trackSlab,
			size = "md",
			lip = trackLip,
			radius = radius,
			studTransparency = theme.preset.studs.onWhite,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
		}),
		FillArea = e("Frame", {
			Position = UDim2.fromOffset(inset, inset),
			Size = UDim2.new(1, -2 * inset, 1, -2 * inset - trackLip),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			-- a share of the track (so the bar works at any width), never under a short capsule
			Fill = e("Frame", {
				BackgroundTransparency = 1,
				Visible = value > 0,
				Size = animated:map(function(v)
					return UDim2.fromScale(math.clamp(v, 0, 1), 1)
				end),
				ZIndex = 2,
			}, {
				Min = e("UISizeConstraint", { MinSize = Vector2.new(minFill, 0) }),
				Slab = e(Surface, {
					variant = props.variant or "success",
					size = "sm",
					flat = true,
					radius = math.max(4, radius - inset),
					Size = UDim2.fromScale(1, 1),
					ZIndex = 2,
				}, fillChildren),
			}),
		}),
		Left = if props.leftLabel
			then e(StrokedText, {
				Text = props.leftLabel,
				TextSize = labelSize,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(inset + 10, 0),
				Size = UDim2.new(0.5, -inset - 10, 1, -2),
				ZIndex = 4,
			})
			else nil,
		Right = if props.rightLabel
			then e(StrokedText, {
				Text = props.rightLabel,
				TextSize = labelSize,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0.5, -inset - 10, 1, -2),
				ZIndex = 4,
			})
			else nil,
		Label = if label and props.icon
			then e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -1),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, size.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
			}, {
				Layout = e("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, math.floor(labelSize * 0.25)),
				}),
				Icon = e(Icon, { image = props.icon, size = math.floor(size.Y * 0.95), LayoutOrder = 1 }),
				Text = e(StrokedText, {
					Text = label,
					TextSize = labelSize,
					AutomaticSize = Enum.AutomaticSize.XY,
					LayoutOrder = 2,
				}),
			})
			elseif label then e(StrokedText, {
				Text = label,
				TextSize = labelSize,
				Size = UDim2.new(1, 0, 1, -2),
				ZIndex = 4,
			})
			else nil,
	})
end

return ProgressBar
