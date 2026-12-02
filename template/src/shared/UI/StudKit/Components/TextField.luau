-- StudKit/Components/TextField
-- A text input on the kit's inset (docs/MENUS.md 4.18): feedback, gifting by name, codes. The
-- text is the kit's white heavy text with a dark stroke; the hint is the same text, faded (never
-- placeholder grey on a dark field). Focused: a white ring. `counter` shows "12/500" in the
-- corner (warning style at the limit); `maxLength` trims anything longer.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Inset = require(script.Parent.Parent.Primitives.Inset)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)

local e = React.createElement

--[[
	props:
	  value         the text (controlled); onChange(text)
	  placeholder   the hint shown while empty ("Enter a code")
	  maxLength     default 500
	  multiline     wraps, grows the field's use downwards (feedback)
	  counter       "12/500" in the bottom-right corner
	  onSubmit(text) Enter (single line) / focus lost with Enter
	  disabled      read-only, dimmed
	  TextSize      default 32
	  size          Vector2 (default 600 x 76; multiline 600 x 220) | Size UDim2
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function TextField(props: any)
	local theme = Provider.useTheme()
	local crisp = Provider.useCrisp()
	local focused, setFocused = React.useState(false)
	local multiline = props.multiline == true
	local size: Vector2 = props.size or Vector2.new(600, if multiline then 220 else 76)
	local maxLength = props.maxLength or 500
	local value = props.value or ""
	local ts = props.TextSize or 32
	local strokeW, _ = theme:textStroke(ts)
	local counterSize = 22
	local pad = 18
	local bottomPad = if props.counter then counterSize + 8 else 0

	return e(Inset, {
		Size = props.Size or UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	}, {
		Box = e("TextBox", {
			Position = UDim2.fromOffset(pad, if multiline then pad - 4 else 0),
			Size = UDim2.new(1, -2 * pad, 1, -(if multiline then 2 * pad - 4 else 0) - bottomPad),
			BackgroundTransparency = 1,
			Text = value,
			PlaceholderText = "",
			ClearTextOnFocus = false,
			TextEditable = props.disabled ~= true,
			MultiLine = multiline,
			TextWrapped = multiline,
			TextTruncate = if multiline then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
			TextSize = ts,
			FontFace = theme:font(),
			TextColor3 = Color3.new(1, 1, 1),
			TextTransparency = if props.disabled then 0.4 else 0,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = if multiline then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
			ZIndex = 4,
			[React.Change.Text] = function(rbx: TextBox)
				local text = rbx.Text
				if #text > maxLength then
					text = string.sub(text, 1, maxLength)
					rbx.Text = text
				end
				if text ~= value and props.onChange then
					props.onChange(text)
				end
			end,
			[React.Event.Focused] = function()
				setFocused(true)
			end,
			[React.Event.FocusLost] = function(rbx: TextBox, enter: boolean)
				setFocused(false)
				if enter and props.onSubmit then
					props.onSubmit(rbx.Text)
				end
			end,
		}, {
			Stroke = e("UIStroke", {
				Color = theme.preset.text.stroke,
				Thickness = crisp(math.max(2, strokeW - 1), 2),
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		}),
		Hint = if value == "" and props.placeholder
			then e(StrokedText, {
				Text = props.placeholder,
				TextSize = ts,
				TextTransparency = 0.45,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = if multiline then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
				Position = UDim2.fromOffset(pad, if multiline then pad - 4 else 0),
				Size = UDim2.new(1, -2 * pad, 1, -(if multiline then 2 * pad - 4 else 0) - bottomPad),
				wrap = multiline,
				ZIndex = 3,
			})
			else nil,
		Counter = if props.counter
			then e(StrokedText, {
				Text = tostring(#value) .. "/" .. tostring(maxLength),
				TextSize = counterSize,
				style = if #value >= maxLength then "warning" else "white",
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -pad + 4, 1, -6),
				Size = UDim2.fromOffset(160, counterSize + 4),
				ZIndex = 4,
			})
			else nil,
		Ring = if focused
			then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, if theme.preset.recipe == "glass" then 8 else 16) }),
				Stroke = e("UIStroke", {
					Color = theme.preset.selectedOutline,
					Thickness = crisp(3, 2),
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
			})
			else nil,
	})
end

return TextField
