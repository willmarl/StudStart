-- StudKit/Primitives/StrokedText
-- White heavy text + dark stroke + a small same-colour drop straight down (the "extrusion").
-- Gradient fills (gold numbers, lime tags, rainbow) via `style` = Theme.textStyles key or
-- { stops = {Color3...}, stroke = Color3 }. Stroke width / drop follow the preset rule.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Color = require(script.Parent.Parent.Core.Color)

local e = React.createElement

--[[
	props:
	  Text, TextSize (number or theme.textSize key; default "md")
	  style            textStyles key / table (default "white")
	  color            solid fill Color3 (overrides style stops)
	  strokeColor, strokeWidth, drop   overrides (design px)
	  gradientOffset   binding (scrolling rainbow text)
	  font             Font override
	  fit              shrink to fit the box, never below 70% (needs a fixed Size); inside a
	                   Pressable the cap follows its hover / press scale (the label grows too)
	  wrap             TextWrapped
	  TextXAlignment, TextYAlignment, Size, Position, AnchorPoint, LayoutOrder, ZIndex,
	  Rotation, Visible, TextTransparency, AutomaticSize, scale (number/binding: UIScale)
]]
local function StrokedText(props: any)
	local theme = Provider.useTheme()
	local crisp = Provider.useCrisp()
	local whole = Provider.useWhole()
	-- UITextSizeConstraint works in screen px (after the Provider's UIScale), design px * scale
	local sc = Provider.useScale()
	local uiScale = sc.textScale or sc.scale
	-- inside a Pressable the hover / press UIScale grows the box: the cap grows with it, so a
	-- fitted label scales with its button (Provider.PressScaleContext)
	local pressScale = React.useContext(Provider.PressScaleContext)
	local size = props.TextSize or "md"
	if type(size) == "string" then
		size = theme.textSize[size] or theme.textSize.md
	end
	local style = props.style or "white"
	if type(style) == "string" then
		style = theme.textStyles[style] or theme.textStyles.white
	end
	local stops = style.stops
	local fillColor = props.color or (if #stops == 1 then stops[1] else Color3.new(1, 1, 1))
	local gradient = if props.color == nil and #stops > 1 then Color.sequenceOf(stops) else nil
	if props.rainbow then
		gradient = Color.sequence(Color.RAINBOW, true)
	end
	local defaultWidth, defaultDrop = theme:textStroke(size)
	local strokeColor = props.strokeColor or style.stroke or theme.preset.text.stroke
	-- (whole screen px, never under the preset's minStroke, and kept at their 1080 width when the
	-- HUD scales down: preset.strokeKeep). The stroke is a UIStroke (a float); the drop is an
	-- offset, so it is a whole design px (UDim offsets truncate fractions).
	local minStroke = theme.preset.minStroke or 1
	local strokeWidth = crisp(props.strokeWidth or defaultWidth, minStroke)
	local drop = whole(props.drop or defaultDrop, minStroke)
	local font = props.font or theme:font()
	local auto = props.AutomaticSize
	local boxSize = props.Size or (if auto then UDim2.new() else UDim2.fromScale(1, 1))

	local function label(isDrop: boolean)
		local children: any = {
			Stroke = e("UIStroke", {
				Color = strokeColor,
				Thickness = strokeWidth,
				LineJoinMode = Enum.LineJoinMode.Round,
				Transparency = props.TextTransparency,
			}),
		}
		if props.fit then
			local function cap(s: number)
				return math.max(1, math.floor(size * uiScale * s + 0.5))
			end
			children.Constraint = e("UITextSizeConstraint", {
				MaxTextSize = if pressScale then pressScale:map(cap) else cap(1),
				MinTextSize = math.max(1, math.floor(size * 0.7 * uiScale)),
			})
		end
		if not isDrop and (gradient or props.gradientOffset) then
			children.Gradient = e("UIGradient", {
				Color = gradient or ColorSequence.new(fillColor),
				Rotation = if props.rainbow then 0 else 90,
				Offset = props.gradientOffset,
			})
		end
		-- with AutomaticSize the labels grow on the automatic axis and fill the other one
		-- (Y-only + a fixed width = wrapping paragraphs)
		local labelSize = if auto == Enum.AutomaticSize.Y
			then UDim2.fromScale(1, 0)
			elseif auto == Enum.AutomaticSize.X then UDim2.fromScale(0, 1)
			elseif auto then UDim2.new()
			else UDim2.fromScale(1, 1)
		return e("TextLabel", {
			Size = labelSize,
			Position = if isDrop then UDim2.fromOffset(0, drop) else nil,
			AutomaticSize = auto,
			BackgroundTransparency = 1,
			Text = props.Text or "",
			TextSize = size,
			TextScaled = props.fit == true,
			TextWrapped = props.wrap == true, -- (fit alone shrinks one line; it never breaks words onto a hidden line)
			FontFace = font,
			TextColor3 = if isDrop then strokeColor else (if gradient then Color3.new(1, 1, 1) else fillColor),
			TextTransparency = props.TextTransparency,
			TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
			TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center,
			RichText = props.RichText,
			LineHeight = props.LineHeight,
			ZIndex = if isDrop then 1 else 2,
		}, children)
	end

	return e("Frame", {
		Size = boxSize,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Rotation = props.Rotation,
		Visible = props.Visible,
		AutomaticSize = auto,
		BackgroundTransparency = 1,
	}, {
		Scale = if props.scale then e("UIScale", { Scale = props.scale }) else nil,
		Drop = if drop > 0 then label(true) else nil,
		Face = label(false),
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(StrokedText)
