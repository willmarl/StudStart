-- StudKit/Components/Confirm
-- "Are you sure?" (docs/MENUS.md M13, 4.16): a Dialog-class window stacked over its parent,
-- shifted up and left (not centred on the screen), a giant question of one or two lines, and
-- No on the left, Yes on the right. No dim: the parent stays visible.
-- Only for irreversible actions (delete or recycle a rare item, overwrite). Never before a
-- Robux prompt: Roblox confirms those.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Window = require(script.Parent.Window)
local ActionBar = require(script.Parent.ActionBar)

local e = React.createElement

--[[
	props:
	  question     "Recycle 2 Moles for 40 Ore?" (one or two lines; it shrinks to fit, >= 70%)
	  title        header (default "Are you sure?"), icon, headerVariant (default "red")
	  yes, no      button texts (default "Yes", "No")
	  yesVariant   "success" (default) | "danger" (the destructive verb: No turns neutral)
	  onYes(), onNo()   onNo also closes (X)
	  busy         both buttons disabled while the server answers
	  visible      default true
	  Position     default: up and left of the screen centre (over the parent); AnchorPoint, ZIndex
]]
local function Confirm(props: any)
	local theme = Provider.useTheme()
	local yesVariant = props.yesVariant or "success"
	local noVariant = if yesVariant == "danger" then "neutral" else "danger"
	return e(Window, {
		title = props.title or "Are you sure?",
		icon = props.icon,
		headerVariant = props.headerVariant or "red",
		size = "Dialog",
		visible = props.visible,
		onClose = props.onNo,
		Position = props.Position or UDim2.new(0.5, -70, theme.layout.window.centerY, -60),
		AnchorPoint = props.AnchorPoint,
		ZIndex = props.ZIndex or (theme.z.window + 5),
		footer = e(ActionBar, {
			busy = props.busy,
			actions = {
				{ text = props.no or "No", variant = noVariant, onActivated = props.onNo },
				{ text = props.yes or "Yes", variant = yesVariant, onActivated = props.onYes },
			},
		}),
	}, {
		Question = e(StrokedText, {
			Text = props.question or "",
			TextSize = 56,
			wrap = true,
			fit = true,
			Size = UDim2.fromScale(1, 1),
		}),
	})
end

return Confirm
