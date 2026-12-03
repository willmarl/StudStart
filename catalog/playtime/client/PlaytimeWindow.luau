--[[
	Playtime gifts' window (ported from DigPower's UI/Live/Playtime via HarvestHex's
	PlaytimeWindow; the owner: "copy the code from it"). The core mounts it as window "playtime"
	(the top-right Gifts button). Props (docs/CONTRACT.md "HUD and windows"): { onClose, open,
	push, save, settings, arg }. Server: server/PlaytimeService; rules: shared/PlaytimeMath.

	An L window, its title bar the rainbow, the red X in it.
	  line     "Stay in the game to unlock free rewards!"
	  chip     the time played today (it ticks; resets at UTC midnight)
	  cards    seven, 4 over 3 (PlaytimeMath.grid): "2 MIN" on top, the main reward's art, the
	           reward lines, and at the bottom
	             locked   a live countdown ("1:47") to when it unlocks if you keep playing
	             ready    a pulsing green CLAIM over soft rays (the whole card is the tap target)
	             claimed  "CLAIMED" with a check, the card dark teal
	           Colour by the main reward (PlaytimeMath.look).
	CLAIM pays at once (ClaimPlaytime); one claim at a time. StudKit only, no emoji, no hotkeys.
	Phone: card text never under MenuLayout.minText; the art drops before the text would shrink.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local Button = require(StudKit.Components.Button)
local Countdown = require(StudKit.Components.Countdown)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Surface = require(StudKit.Primitives.Surface)
local Sunburst = require(StudKit.Primitives.Sunburst)
local Icon = require(StudKit.Primitives.Icon)
local Pressable = require(StudKit.Primitives.Pressable)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Motion = require(StudKit.Core.Motion)
local Sound = require(StudKit.Core.Sound)
local Remotes = require(Shared.Core.Remotes)
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local PlaytimeMath = require(Shared.Features.playtime.PlaytimeMath)

local e = React.createElement

local GAP = 18
local CLAIMED_FILL = ColorSequence.new(Color3.fromHex("#18343B"), Color3.fromHex("#032238"))

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

-- a card's art, from its main reward (detailed StudKit icons only)
local function art(r: any): string
	if type(r) ~= "table" then
		return "gift"
	elseif r.kind == "currency" then
		return Game.currency.icon
	elseif r.kind == "boost" then
		return "x2"
	elseif type(r.icon) == "string" then
		return r.icon -- (a feature's reward kind may name its icon)
	end
	return "gift"
end

local function ask(name: string, ...): any
	local args = table.pack(...)
	local ok, r = pcall(function()
		return Remotes.Function(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	return if ok and type(r) == "table" then r else nil
end

-- a 1 s clock (the played-today chip)
local function useSecond(): number
	local t, setT = React.useState(serverNow())
	React.useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(1)
				if alive then
					setT(serverNow())
				end
			end
		end)
		return function()
			alive = false
		end
	end, {})
	return t
end

-- One gift card (w x h). gift = GetPlaytime's Gifts[i].
local function GiftCard(props: any)
	local gift = props.gift
	local size: Vector2 = props.size
	local state = gift.State
	local claimed = state == "claimed"
	local ready = state == "ready"
	local rewards = gift.Rewards or {}
	local main = rewards[PlaytimeMath.primary(rewards)]
	local look = PlaytimeMath.look(main)
	local floorText = props.floorText or 1
	local unit = math.min(size.X, size.Y)
	local labelSize = math.max(floorText, math.clamp(math.floor(unit * 0.2), 24, 44))
	local rewardSize = math.max(floorText, math.clamp(math.floor(unit * 0.13), 18, 32))
	local footH = math.max(rewardSize + 12, math.floor(size.Y * 0.24))
	local lines = RewardMath.lines(rewards) -- (here: the player's language)
	local grey = Color3.fromRGB(120, 120, 120)
	-- the art fills the band between the label and the reward lines (none when it would be tiny)
	local labelBottom = 6 + labelSize + 6
	local rewardH = math.max(1, #lines) * (rewardSize + 2)
	local rewardBottom = size.Y - (footH + 8) - 4
	local band = rewardBottom - rewardH - 4 - labelBottom
	local artSize = math.min(band, math.floor(size.X * 0.46))
	local artShown = artSize >= 28

	local foot
	if ready then
		foot = e("Frame", {
			Size = UDim2.new(1, -16, 0, footH),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			BackgroundTransparency = 1,
			ZIndex = 6,
		}, {
			Scale = e("UIScale", { Scale = props.pulse }),
			Claim = e(Button, {
				text = "CLAIM",
				variant = "success",
				size = "sm",
				disabled = props.busy,
				fitText = true,
				Size = UDim2.fromScale(1, 1),
				onActivated = props.onClaim,
			}),
		})
	elseif claimed then
		foot = e("Frame", {
			Size = UDim2.new(1, -16, 0, footH),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			BackgroundTransparency = 1,
			ZIndex = 6,
		}, {
			Check = e(Icon, { image = "check", Size = UDim2.fromScale(0.3, 0.9), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), ZIndex = 7 }),
			Text = e(StrokedText, {
				Text = "CLAIMED",
				TextSize = rewardSize,
				style = "success",
				fit = true,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.fromScale(0.7, 0.9),
				ZIndex = 7,
			}),
		})
	else
		foot = e("Frame", {
			Size = UDim2.new(1, -16, 0, footH),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.55,
			ZIndex = 6,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Timer = e(Icon, { image = "timer", Size = UDim2.fromScale(0.3, 0.8), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.04, 0.5), ZIndex = 7 }),
			Time = if gift.UnlocksAt
				then e(Countdown, {
					endsAt = gift.UnlocksAt,
					format = PlaytimeMath.clock,
					style = "white",
					TextSize = rewardSize + 2,
					now = serverNow,
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(0.96, 0.5),
					Size = UDim2.fromScale(0.62, 0.85),
					ZIndex = 7,
					onDone = props.onUnlocked,
				})
				else nil,
		})
	end

	local function card(press: any)
		return e(Surface, {
			pressed = press and press.pressed,
			variant = look.variant,
			flat = true,
			fill = if claimed then CLAIMED_FILL else nil,
			fillRotation = if claimed then 90 else nil,
			outlineColor = if claimed then Color3.fromHex("#02121C") else nil,
			shine = ready,
			Size = UDim2.fromScale(1, 1),
		}, {
			Rays = if ready
				then e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1 }, {
					Rays = e(Sunburst, { Size = UDim2.fromScale(1.6, 1.6), Position = UDim2.fromScale(0.5, 0.45), transparency = 0.78, spin = true }),
				})
				else nil,
			Label = e(StrokedText, {
				Text = PlaytimeMath.label(gift.Index),
				TextSize = labelSize,
				style = if claimed then "grey" else "white",
				fit = true,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 6),
				Size = UDim2.new(1, -12, 0, labelSize + 6),
				ZIndex = 5,
			}),
			Art = if artShown
				then e(Icon, {
					image = art(main),
					size = artSize,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0, labelBottom + math.floor(band / 2)),
					color = if claimed then grey else nil,
					transparency = if claimed then 0.35 else nil,
					ZIndex = 3,
				})
				else nil,
			Reward = e(StrokedText, {
				Text = table.concat(lines, "\n"),
				TextSize = rewardSize,
				style = if claimed then "grey" else "white",
				fit = true,
				wrap = true,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0, rewardBottom),
				Size = UDim2.new(1, -12, 0, rewardH),
				ZIndex = 5,
			}),
			Foot = foot,
		})
	end

	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		BackgroundTransparency = 1,
		ZIndex = if ready then 3 else 2,
	}, {
		-- a ready card is the button (DayCard's rule): the whole card claims, CLAIM included
		Card = if ready
			then e(Pressable, { Size = UDim2.fromScale(1, 1), disabled = props.busy, onActivated = props.onClaim, render = card })
			else card(nil),
	})
end

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local data, setData = React.useState(nil :: any)
	local fetched = React.useRef(0)
	local busy, setBusy = React.useState(false) -- (one claim at a time, like the server)
	local now = useSecond()
	local pulse = Motion.usePulse(1.2, 1.06, not Motion.reduced())

	local function reload()
		task.spawn(function()
			local r = ask("GetPlaytime")
			if r and r.Ok then
				fetched.current = serverNow()
				setData(r)
			end
		end)
	end
	React.useEffect(function()
		reload()
		return nil
	end, {})

	local size = MenuLayout.windowRect(theme.layout, "L", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, { line = true }).main
	local gifts = data and data.Gifts or {}
	local rects = PlaytimeMath.grid(main.w, main.h, #gifts, GAP)
	local floorText = if sc.touch then MenuLayout.minText(sc.scale) else 1

	local function claim(i: number)
		if busy then
			return
		end
		setBusy(true)
		task.spawn(function()
			local res = ask("ClaimPlaytime", i)
			if res and res.Ok then
				pcall(Sound.play, "reward")
				props.push({ kind = "success", text = table.concat(res.Lines or {}, ", "), icon = "gift" })
			elseif res then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
			local r = ask("GetPlaytime")
			if r and r.Ok then
				fetched.current = serverNow()
				setData(r)
			end
			setBusy(false)
		end)
	end

	local cards: any = {}
	for i, gift in gifts do
		local r = rects[i]
		cards["Gift" .. i] = e(GiftCard, {
			gift = gift,
			size = Vector2.new(r.w, r.h),
			Position = UDim2.fromOffset(r.x, r.y),
			pulse = pulse,
			busy = busy,
			floorText = floorText,
			onClaim = function()
				claim(i)
			end,
			onUnlocked = reload,
		})
	end

	-- played today (the server's count + the time since it answered; GetPlaytime is the truth)
	local played = if data then (data.Seconds or 0) + math.max(0, now - fetched.current) else 0
	return e(Window, {
		title = "Playtime Rewards",
		icon = "gift",
		headerVariant = "rainbow",
		size = "L",
		chips = {
			{ icon = "timer", text = PlaytimeMath.clock(played), tooltip = "Played today", tooltipText = "Every gift unlocks again at midnight UTC." },
		},
		line = { text = "Stay in the game to unlock free rewards!", style = "gold" },
		onClose = props.onClose,
	}, cards)
end
