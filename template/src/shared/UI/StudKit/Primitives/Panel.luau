-- StudKit/Primitives/Panel
-- Translucent / flat surface: fill (+ transparency), inner outline stroke, inner ring stroke.
-- Used for Glass window bodies (44% black + white-50% ring), inset panels, tooltips, toast bands.
-- Strokes are drawn INSIDE the bounds (BorderStrokePosition.Inner) so layout sizes are exact.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Assets = require(script.Parent.Parent.Core.Assets)

local e = React.createElement

--[[
	props:
	  color, transparency          fill (default black, 0.56)
	  gradient                     ColorSequence (optional) + gradientRotation
	  outline, outlineWidth        outer line (inside the bounds)
	  ring, ringTransparency, ringWidth   inner ring just inside the outline
	  radius
	  studs                        true to tile the preset's stud texture (faint)
	  ClipsDescendants, Size, Position, AnchorPoint, LayoutOrder, ZIndex, Visible
	  children
]]
local function Panel(props: any)
	local theme = Provider.useTheme()
	local crisp = Provider.useCrisp()
	local preset = theme.preset
	local w = if props.outlineWidth and props.outlineWidth > 0 then crisp(props.outlineWidth, preset.minStroke or 1) else 0
	local rw = if props.ringWidth and props.ringWidth > 0 then crisp(props.ringWidth, 1) else 0
	local r = props.radius or 6

	-- (both lines are inner UIStrokes on full-size frames, never inset frames: UDim offsets are
	-- whole numbers and would truncate a fractional crisp width; see Primitives/Surface)
	local function line(thickness: number, color: Color3, transparency: number?, z: number)
		return e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z }, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, r) }),
			Stroke = e("UIStroke", {
				Color = color,
				Transparency = transparency or 0,
				Thickness = thickness,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		})
	end

	local children: any = {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, r) }),
		Ring = if rw > 0
			then line(w + rw, props.ring or Color3.new(1, 1, 1), props.ringTransparency or 0.5, 1)
			else nil,
		Outline = if w > 0 then line(w, props.outline or Color3.new(0, 0, 0), nil, 2) else nil,
		Gradient = if props.gradient
			then e("UIGradient", { Color = props.gradient, Rotation = props.gradientRotation or 90 })
			else nil,
		Studs = if props.studs and Assets.has(Assets[preset.studs.image])
			then e("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = Assets[preset.studs.image],
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(preset.studs.bodyTile, preset.studs.bodyTile),
				ImageTransparency = props.studTransparency or 0.93,
				ZIndex = 0,
			}, { Corner = e("UICorner", { CornerRadius = UDim.new(0, r) }) })
			else nil,
		Content = e(React.Fragment, nil, props.children),
	}

	return e("Frame", {
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		Visible = props.Visible,
		ClipsDescendants = props.ClipsDescendants,
		BackgroundColor3 = if props.gradient then Color3.new(1, 1, 1) else (props.color or Color3.new(0, 0, 0)),
		BackgroundTransparency = if props.transparency ~= nil then props.transparency else 0.56,
		BorderSizePixel = 0,
	}, children)
end

return Panel
