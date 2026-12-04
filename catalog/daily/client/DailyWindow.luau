--[[
	The Daily Rewards window (manifest `windows.daily`; the core mounts it). Ported from HarvestHex
	UI/DailyWindow (itself DigPower's Daily Login window). Props (docs/CONTRACT.md "HUD and
	windows"): { onClose, open, push, save, settings, arg }. Rules: DailyMath (the same the server
	runs); layout: DailyLayout (a big window; a phone's 90% x 84%).
	  lines    "Log in every day for big rewards!" and, in yellow, "Miss a day? Your place is
	           kept!"; one row on a short body, none on the Galaxy A06 (the cards come first)
	  cards    days 1-6 a 3 x 2 grid, day 7 the tall grand card on the right (StudKit DayCard),
	           coloured by the day's headline reward; claimed days checked, today's card is the
	           Claim button (one tap, instant), the next day to unlock counts down on server time;
	           "x2!" / "OP!" stickers (DailyConfig.stickers) until claimed
	  bar      Skip Day (green, Robux) left, the countdown in the middle ("Claim today's reward!"
	           while it's open), Unlock All (orange, Robux, "N DAYS!") right; "Claim first" /
	           "All claimed" when it wouldn't pay
	A Skip Day / Unlock All receipt's DailyBought event opens a Collect popup (StudKit ClaimPopup,
	at most DailyLayout.POPUP_ROWS rows, the rest folded into the last) and every button stays off
	until Collect. No hotkeys.
]]

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local DayCard = require(StudKit.Components.DayCard)
local Countdown = require(StudKit.Components.Countdown)
local Button = require(StudKit.Components.Button)
local Badge = require(StudKit.Components.Badge)
local ClaimPopup = require(StudKit.Components.ClaimPopup)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Format = require(StudKit.Core.Format)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local StoreMath = require(Shared.Core.StoreMath)
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local DailyMath = require(Shared.Features.daily.DailyMath)
local DailyLayout = require(Shared.Features.daily.DailyLayout)
local DailyConfig = require(Shared.Features.daily.DailyConfig)

local e = React.createElement

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

-- The card's picture and colour from its headline reward (a reward's own icon / variant first).
local LOOK = {
	currency = { variant = "gold" },
	boost = { variant = "orange", image = "x2" },
	spins = { variant = "purple", image = "spin" },
	counter = { variant = "blue", image = "star" },
}
local ROW_STYLE = { currency = "gold", boost = "orange", spins = "purple" }

local function art(r: any): string
	if type(r) ~= "table" then
		return "gift"
	elseif r.icon then
		return r.icon
	elseif r.kind == "currency" then
		return Game.currency.icon
	end
	return (LOOK[r.kind] and LOOK[r.kind].image) or "gift"
end

-- One reward in about 11 characters (a card's bottom line).
local function short(r: any): string
	if type(r) ~= "table" then
		return ""
	elseif r.kind == "currency" then
		return `{Format.short(tonumber(r.amount) or 0)} {Game.currency.name}`
	elseif r.kind == "boost" then
		return `x2 {r.boost or Game.currency.name}`
	end
	return (string.gsub(RewardMath.text(r), "^%+", ""))
end

-- A receipt (DailyBought: { Rewards, Days }, data) -> the Collect popup: { title, rewards } with at
-- most `max` rows, worded here in the player's language.
local function popup(info: any, max: number): any
	local rows = {}
	for _, r in (if type(info) == "table" and type(info.Rewards) == "table" then info.Rewards else {}) do
		if type(r) == "table" then
			table.insert(rows, { text = RewardMath.text(r), kind = r.kind, icon = r.icon })
		end
	end
	local days = if type(info) == "table" and type(info.Days) == "table" then info.Days else {}
	local out = {}
	for i, row in rows do
		if i < max or #rows <= max then
			table.insert(out, { icon = art(row), text = row.text, style = ROW_STYLE[row.kind] or "white" })
		end
	end
	if #rows > max then
		local rest = {}
		for i = max, #rows do
			table.insert(rest, rows[i].text)
		end
		table.insert(out, { icon = art(rows[max]), text = table.concat(rest, ", "), style = ROW_STYLE[rows[max].kind] or "white" })
	end
	return { title = if #days > 0 then DailyMath.title(days) else "Days unlocked!", rewards = out }
end

return function(props: any)
	local save = props.save or {}
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local busy, setBusy = React.useState(false)
	local buying, setBuying = React.useState(false)
	local bought, setBought = React.useState(nil :: any)
	local tick, setTick = React.useState(0)
	local _ = tick
	local now = serverNow()
	local studio = RunService:IsStudio()
	local view = DailyMath.view(save.Daily, now)
	local bar = DailyMath.bar(save, now, { DailySkip = StoreMath.get("DailySkip"), DailyUnlockAll = StoreMath.get("DailyUnlockAll") }, studio, StoreMath.onSale())

	local size = MenuLayout.windowRect(theme.layout, DailyLayout.SIZE, sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, {}).main
	local L = DailyLayout.body(main)
	local rects = DailyLayout.calendar(L.calendar.w, L.calendar.h, L.gap)
	local locked = bought ~= nil

	React.useEffect(function()
		local conn = Remotes.Event("DailyBought").OnClientEvent:Connect(function(info)
			setBought(popup(info, DailyLayout.POPUP_ROWS))
		end)
		return function()
			conn:Disconnect()
		end
	end, {})

	local function claim()
		if busy or locked then
			return
		end
		setBusy(true)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Function("DailyClaim"):InvokeServer()
			end)
			setBusy(false)
			if not ok or type(res) ~= "table" or not res.Ok then
				props.push({ kind = "error", text = if ok and type(res) == "table" and res.Reason then res.Reason else "Try again" })
				return
			end
			props.push({ kind = "success", text = table.concat(res.Lines or {}, ", "), icon = "daily" })
		end)
	end

	local function buy(key: string)
		if buying or locked then
			return
		end
		setBuying(true)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Function("StorePrompt"):InvokeServer(key)
			end)
			setBuying(false)
			if ok and type(res) == "table" and not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end

	local function barButton(b: any, r: any, variant: string): any
		local tag = nil
		if b.soon then
			tag = { text = "SOON", style = "hype", rotation = 8 }
		elseif b.tag and not locked then
			tag = { text = b.tag, style = "best", rotation = 8 }
		elseif b.test and b.canBuy then
			tag = { text = "TEST", style = "best", rotation = 8 }
		end
		return e(Button, {
			text = b.text,
			variant = variant,
			size = L.buttonSize,
			width = r.w,
			fitText = true,
			price = if b.showPrice then { amount = b.price, currency = "robux" } else nil,
			tag = tag,
			disabled = not b.canBuy or buying or locked or busy,
			Position = UDim2.fromOffset(r.x, r.y),
			ZIndex = 3,
			onActivated = function()
				buy(b.key)
			end,
			onDisabledActivated = function()
				if b.reason and not locked then
					props.push({ kind = "info", text = b.reason })
				end
			end,
		})
	end

	-- the next day to unlock (its card counts down): tomorrow's, after today's claim
	local nextDay = if view.ready then view.today + 1 else view.today
	if not view.ready and view.claimed[view.today] then
		nextDay = view.today + 1
	end

	local cards: any = {}
	for i = 1, DailyMath.days do
		local rewards = DailyMath.rewards(i, view.round - 1)
		local head = rewards[1]
		local look = (head and LOOK[head.kind]) or { variant = "info" }
		local state
		if view.claimed[i] then
			state = "claimed"
		elseif view.ready and i == view.today then
			state = "claimable"
		else
			state = "upcoming"
		end
		local r = rects[i]
		cards["Day" .. i] = e(DayCard, {
			label = Loc.t("daily.day", { tostring(i) }),
			reward = if state == "claimed" then "Claimed" else short(head),
			image = art(head),
			variant = (head and head.variant) or look.variant,
			state = state,
			grand = i == DailyMath.days,
			unlocksAt = if state == "upcoming" and i == nextDay then view.next else nil,
			now = serverNow,
			onClaim = claim,
			size = Vector2.new(r.w, r.h),
			Position = UDim2.fromOffset(r.x, r.y),
			ZIndex = if state == "claimable" then 3 else 2,
		})
		local sticker = DailyConfig.stickers[i]
		if sticker and not view.claimed[i] then
			cards["Sticker" .. i] = e(Badge, {
				kind = "tag",
				text = sticker,
				style = "hype",
				rotation = 12,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(r.x + r.w - 18, r.y + 18),
				ZIndex = 6,
			})
		end
	end

	local function rect(r: any, p: any?, children: any?): any
		local q = p or {}
		q.Position = UDim2.fromOffset(r.x, r.y)
		q.Size = UDim2.fromOffset(r.w, r.h)
		q.BackgroundTransparency = 1
		return e("Frame", q, children)
	end

	local body: any = {
		Calendar = rect(L.calendar, { ZIndex = 2 }, cards),
		Skip = barButton(bar.skip, L.skip, "success"),
		Timer = rect(L.timer, { ZIndex = 3 }, {
			Text = if view.ready
				then e(StrokedText, {
					Text = "Claim today's reward!",
					TextSize = L.timerSize,
					style = "lime",
					Size = UDim2.fromScale(1, 1),
					fit = true,
				})
				else e(Countdown, {
					endsAt = view.next,
					-- one keyed sentence each (not prefix .. time), shrunk to the box for longer languages
					format = if bar.roundDone
						then function(seconds: number): string
							return Loc.t("daily.newRoundIn", { Format.clock(seconds) })
						end
						else function(seconds: number): string
							return Loc.t("daily.nextIn", { Format.clock(seconds) })
						end,
					style = "gold",
					TextSize = L.timerSize,
					now = serverNow,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					onDone = function()
						setTick(function(n)
							return n + 1
						end)
					end,
				}),
		}),
		Unlock = barButton(bar.unlock, L.unlock, "orange"),
	}
	if L.lines then
		body.Sub = e(StrokedText, {
			Text = DailyConfig.text.sub,
			TextSize = L.textSize.sub,
			style = "white",
			TextXAlignment = if L.oneLine then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(L.sub.x, L.sub.y),
			Size = UDim2.fromOffset(L.sub.w, L.sub.h),
			fit = true,
		})
		body.Warn = e(StrokedText, {
			Text = DailyConfig.text.warn,
			TextSize = L.textSize.warn,
			style = "gold",
			TextXAlignment = if L.oneLine then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(L.warn.x, L.warn.y),
			Size = UDim2.fromOffset(L.warn.w, L.warn.h),
			fit = true,
		})
	end

	return e(React.Fragment, nil, {
		Window = e(Window, {
			title = DailyConfig.text.title,
			icon = "daily",
			headerVariant = "cyan",
			size = DailyLayout.SIZE,
			chips = { { icon = "daily", text = Loc.t("daily.round", { tostring(view.round) }), tooltip = "Every 7 days claimed is a round" } },
			onClose = props.onClose,
		}, body),
		Bought = if bought
			then e(ClaimPopup, {
				title = bought.title,
				icon = "daily",
				headerVariant = "cyan",
				rewards = bought.rewards,
				primary = {
					text = "Collect",
					onActivated = function()
						setBought(nil)
					end,
				},
				width = 700,
				ZIndex = 60,
			})
			else nil,
	})
end
