-- StudKit/Components/DayCard
-- One day of a reward calendar (docs/MENUS.md M4, 4.13): "Day N" straddles the top edge, under
-- it "Claim!" or the time until it unlocks, the reward's art, and the reward on the bottom line.
-- The card's colour is the reward's KIND (one colour per currency across the game); the grand
-- prize is a tall vertical rainbow (the only rainbow on the screen).
-- There is no claim button: the claimable card IS the button, and it breathes (1.0 <-> 1.04)
-- so it reads as pressable. Claimed: dark teal, the art greyed, a big green check, grey reward
-- text. Missed (a streak that broke): darkened, no check.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Color = require(script.Parent.Parent.Core.Color)
local Surface = require(script.Parent.Parent.Primitives.Surface)
local Pressable = require(script.Parent.Parent.Primitives.Pressable)
local StrokedText = require(script.Parent.Parent.Primitives.StrokedText)
local Icon = require(script.Parent.Parent.Primitives.Icon)
local Sunburst = require(script.Parent.Parent.Primitives.Sunburst)
local Countdown = require(script.Parent.Countdown)

local e = React.createElement

local CLAIMED_FILL = ColorSequence.new(Color3.fromHex("#18343B"), Color3.fromHex("#032238"))

--[[
	props:
	  label       "Day 1"
	  reward      "+1,500 Speed" (the bottom line)
	  image       the reward's art (key / id / element)
	  variant     the reward kind's colour (default "info")
	  state       "claimable" | "claimed" | "upcoming" | "missed"
	  grand       the grand prize: vertical rainbow, bigger art
	  unlocksAt   server time it unlocks (upcoming: the countdown under the label)
	  now         function() -> server time (previews, tests)
	  onClaim()   the claimable card's tap
	  size        Vector2 (default 170 x 190); Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function DayCard(props: any)
	local theme = Provider.useTheme()
	local size: Vector2 = props.size or Vector2.new(170, 190)
	local state = props.state or "upcoming"
	local claimable = state == "claimable"
	local claimed = state == "claimed"
	local missed = state == "missed"
	local grand = props.grand == true
	local pulse = Motion.usePulse(1.2, 1.04, claimable)
	local unit = math.min(size.X, if grand then size.X * 1.1 else size.Y)
	local labelSize = math.min(44, math.max(24, math.floor(unit * 0.2)))
	local subSize = math.max(18, math.floor(labelSize * 0.62))
	local rewardSize = math.max(16, math.floor(math.min(size.X, size.Y) * 0.115))
	local card = theme.preset.card

	local function body(press: any?)
		local face: any = {}
		if not claimed and not missed then
			face.Rays = e("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 1,
			}, {
				Rays = e(Sunburst, {
					Size = UDim2.fromScale(1.6, 1.6),
					Position = UDim2.fromScale(0.5, 0.52),
					transparency = 0.78,
					spin = claimable,
				}),
			})
		end
		if props.image then
			face.Art = e(Icon, {
				image = props.image,
				Size = UDim2.fromScale(if grand then 0.86 else 0.56, if grand then 0.5 else 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, if grand then 0.52 else 0.56),
				color = if claimed or missed then Color3.fromRGB(120, 120, 120) else nil,
				transparency = if claimed then 0.35 else nil,
				ZIndex = 2,
			})
		end
		local sub = nil
		if claimable then
			sub = e(StrokedText, {
				Text = "Claim!",
				TextSize = subSize + 4,
				style = "lime",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, math.floor(labelSize * 0.55)),
				Size = UDim2.new(1, -8, 0, subSize + 10),
				fit = true,
				ZIndex = 5,
			})
		elseif state == "upcoming" and props.unlocksAt then
			sub = e(Countdown, {
				endsAt = props.unlocksAt,
				now = props.now,
				prefix = "(",
				suffix = ")",
				style = "white",
				TextSize = subSize,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, math.floor(labelSize * 0.55)),
				Size = UDim2.new(1, -8, 0, subSize + 6),
				ZIndex = 5,
			})
		end
		face.Sub = sub
		face.Reward = e(StrokedText, {
			Text = props.reward or "",
			TextSize = rewardSize,
			style = if claimed or missed then "grey" else "white",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -10, 0, rewardSize + 6),
			fit = true,
			ZIndex = 5,
		})

		local overlay: any = {
			Label = e(StrokedText, {
				Text = props.label or "",
				TextSize = labelSize,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(1, 0, 0, labelSize + 8),
				fit = true,
				ZIndex = 8,
			}),
		}
		if claimed then
			overlay.Check = e(Icon, {
				image = "check",
				size = math.floor(math.min(size.X, size.Y) * 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 7,
			})
		end

		local fill, rotation = nil, nil
		if claimed then
			fill, rotation = CLAIMED_FILL, 90
		elseif grand and not missed then
			fill, rotation = Color.sequence(Color.RAINBOW, false), 90
		end
		return e(Surface, {
			variant = if grand then "rainbow" else (props.variant or "info"),
			flat = not claimable,
			size = "md",
			outline = card.outline + 1,
			rim = card.rim,
			radius = card.radius,
			disabled = missed,
			fill = fill,
			fillRotation = rotation,
			outlineColor = if claimed
				then Color3.fromHex("#02121C")
				elseif theme.preset.recipe == "glass" then card.outlineNeutral
				else nil,
			pressed = press and press.pressed,
			shine = if claimable then true else false,
			shineTrigger = press and press.shineTick,
			studs = theme.preset.studs.coarseTile,
			Size = UDim2.fromScale(1, 1),
			overlay = overlay,
		}, face)
	end

	local inner = if claimable
		then e(Pressable, {
			Size = UDim2.fromScale(1, 1),
			hoverScale = theme.preset.cardHoverScale,
			onActivated = props.onClaim,
			render = body,
		})
		else body(nil)

	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Scale = e("UIScale", { Scale = pulse }),
		Card = inner,
	})
end

return DayCard
