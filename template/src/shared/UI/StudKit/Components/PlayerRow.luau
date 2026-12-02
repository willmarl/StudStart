-- StudKit/Components/PlayerRow
-- A row for one player (docs/MENUS.md M10, 4.12): the gift picker and leaderboards. A round
-- headshot (Players:GetUserThumbnailAsync, 150 x 150, no frame), the display name big and the
-- @name small, an optional value (icon + number) and one action on the right ("GIFT!"). Ranks
-- 1-3 get a gold / silver / bronze medal slab, later ranks a "#12". An action that can't be
-- taken is darkened with its reason as the caption ("Has it").

local Players = game:GetService("Players")

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Button = require(script.Parent.Button)

local e = React.createElement

local MEDALS = {
	Color3.fromHex("#FFC21A"), -- gold
	Color3.fromHex("#C9D0DA"), -- silver
	Color3.fromHex("#D9874A"), -- bronze
}

-- headshots are cached per user for the session
local thumbs: { [number]: string } = {}

local function useHeadshot(userId: number?, override: string?): string?
	local image, setImage = React.useState(function()
		return override or (userId and thumbs[userId])
	end)
	React.useEffect(function()
		if override or not userId or userId <= 0 then
			return
		end
		if thumbs[userId] then
			setImage(thumbs[userId])
			return
		end
		local alive = true
		task.spawn(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			end)
			if ok and content then
				thumbs[userId] = content
				if alive then
					setImage(content)
				end
			end
		end)
		return function()
			alive = false
		end
	end, { userId, override } :: { any })
	return image
end

--[[
	props:
	  userId, displayName, name ("@name" is added)
	  image       headshot override (bots, previews)
	  rank        1-3: a medal slab; > 3: "#N"
	  value       { icon, text, style? ("gold") } (a leaderboard's number)
	  action      { text ("GIFT!"), variant? ("cta"), onActivated, disabled?, reason? / caption? }
	  tone        row colour (default "neutral"); you = true: the white outline (your own row)
	  size        Vector2 (default 760 x 130); Size UDim2 (full width)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function PlayerRow(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or Vector2.new(760, 130)
	local h = if props.Size and props.Size.Y.Offset > 0 then props.Size.Y.Offset else size.Y
	local headshot = useHeadshot(props.userId, props.image)
	local glass = theme.preset.recipe == "glass"
	local x = 16
	local face: any = {}

	if props.rank then
		local medal = MEDALS[props.rank]
		local m = math.floor(h * 0.56)
		if medal then
			face.Rank = e(Surface, {
				variant = medal,
				size = "sm",
				flat = true,
				radius = math.floor(m / 2),
				studs = false,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, x, 0.5, 0),
				Size = UDim2.fromOffset(m, m),
				ZIndex = 3,
			}, {
				N = e(StrokedText, { Text = tostring(props.rank), TextSize = math.floor(m * 0.62) }),
			})
		else
			face.Rank = e(StrokedText, {
				Text = "#" .. tostring(props.rank),
				TextSize = math.floor(m * 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, x, 0.5, 0),
				Size = UDim2.fromOffset(m, m),
				fit = true,
				ZIndex = 3,
			})
		end
		x += m + 14
	end
	local head = math.floor(h * 0.72)
	face.Head = e("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, x, 0.5, 0),
		Size = UDim2.fromOffset(head, head),
		BackgroundColor3 = Color3.fromHex("#000000"),
		BackgroundTransparency = 0.8,
		Image = headshot or "",
		ZIndex = 3,
	}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	x += head + 16

	local action = props.action
	local rightW = if action then 230 else 0
	local valueW = if props.value then 220 else 0
	local textW = UDim.new(1, -x - rightW - valueW - 24)
	face.Display = e(StrokedText, {
		Text = props.displayName or props.name or "",
		TextSize = 38,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, x, 0.5, if props.name then 6 else 22),
		Size = UDim2.new(textW.Scale, textW.Offset, 0, 46),
		fit = true,
		ZIndex = 4,
	})
	if props.name then
		face.Name = e(StrokedText, {
			Text = "@" .. props.name,
			TextSize = 26,
			style = "silver",
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.new(0, x, 0.5, 8),
			Size = UDim2.new(textW.Scale, textW.Offset, 0, 32),
			fit = true,
			ZIndex = 4,
		})
	end
	if props.value then
		face.Value = e("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -16 - rightW - (if action then 16 else 0), 0.5, 0),
			Size = UDim2.fromOffset(valueW, h),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			Icon = if props.value.icon then e(Icon, { image = props.value.icon, size = 52, LayoutOrder = 1 }) else nil,
			Text = e(StrokedText, {
				Text = props.value.text or "",
				TextSize = 42,
				style = props.value.style or "gold",
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			}),
		})
	end

	local overlay = nil
	if action then
		local caption = action.caption or (if action.disabled then action.reason else nil)
		overlay = {
			Action = e(Button, {
				fitText = true,
				text = action.text or "GIFT!",
				variant = action.variant or "cta",
				disabled = action.disabled,
				caption = if caption then { text = caption, style = if action.disabled then "white" else "lime" } else nil,
				onActivated = action.onActivated,
				textSize = 36,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -16, 0.5, 0),
				Size = UDim2.fromOffset(rightW, math.min(76, h - 30)),
				ZIndex = 5,
			}),
		}
	end

	local card = theme.preset.card
	return e(Surface, {
		variant = props.tone or "neutral",
		flat = true,
		size = "lg",
		outline = card.outline + 1,
		rim = card.rim,
		radius = card.radius + 2,
		selected = props.you == true,
		outlineColor = if props.you then nil elseif glass then card.outlineNeutral else nil,
		studs = theme.preset.studs.coarseTile,
		sheen = glass,
		Size = props.Size or UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		overlay = overlay,
	}, face)
end

return PlayerRow
