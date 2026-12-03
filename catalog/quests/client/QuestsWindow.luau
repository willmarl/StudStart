--[[
	Quests' window (ported from DigPower's Live/Quests via HarvestHex's QuestsWindow; MENUS
	pattern M8): an M window, the scroll icon in its header, the red X, two header tabs. The core
	mounts it as window "quests" (the top-right Quests button). Props (docs/CONTRACT.md): { onClose,
	open, push, save, settings, arg }. The rules are the server's (server/QuestService,
	shared/QuestMath); this window only shows them.
	  Daily    today's quests (a new set at 00:00 UTC), then the bonus row: claim the whole set
	           and the bonus pays with the last claim (QuestConfig.DailyBonus)
	  Weekly   this week's quests (a new set Monday 00:00 UTC), bigger rewards
	  a row    the quest's icon, its text, the bar ("12 / 40"), its reward as chips (checked
	           once claimed), Claim when done (the whole row is one tap target), Claimed after
	  line     the reset countdown on real server time ("New quests in 5:12:09")
	The tabs say how many are ready ("Daily 2"). While open, GetQuests is asked every 5 s.
	Words: the server sends data (Kind, Target, Value, Rewards); this window makes the sentences
	in its player's language (shared/Text, Loc.t; QuestMath.text / label, RewardMath.lines).
	No hotkeys, no emoji, StudKit only.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ListRow = require(StudKit.Components.ListRow)
local Tabs = require(StudKit.Components.Tabs)
local ScrollGrid = require(StudKit.Components.ScrollGrid)
local Pressable = require(StudKit.Primitives.Pressable)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Remotes = require(Shared.Core.Remotes)
local Game = require(Shared.Config.Game)
local Loc = require(Shared.Core.Loc)
local RewardMath = require(Shared.Core.RewardMath)
local QuestMath = require(Shared.Features.quests.QuestMath)

local e = React.createElement

local ROW_H = 170
local GAP = 14
local POLL = 5

local TABS = {
	Daily = { label = "Daily", variant = "green", ends = "DailyEnds", reset = function(left: string): string
		return Loc.t("quests.newIn", { left })
	end },
	Weekly = { label = "Weekly", variant = "purple", ends = "WeeklyEnds", reset = function(left: string): string
		return Loc.t("quests.newWeeklyIn", { left })
	end },
}

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

local function ask(name: string, ...): any
	local args = table.pack(...)
	local ok, r = pcall(function()
		return Remotes.Function(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	return if ok and type(r) == "table" then r else nil
end

-- A reward chip's art (detailed StudKit icons only).
local function art(r: any): string
	if type(r) ~= "table" then
		return "gift"
	elseif r.kind == "currency" then
		return Game.currency.icon
	elseif r.kind == "boost" then
		return "x2"
	elseif type(r.icon) == "string" then
		return r.icon
	end
	return "gift"
end

-- The reward chips: one per reward, checked once paid (the lines made here, in this player's language).
local function chips(rewards: any, done: boolean): { any }
	local out = {}
	local list = if type(rewards) == "table" then rewards else {}
	local lines = RewardMath.lines(list)
	for i, r in list do
		table.insert(out, { icon = art(r), text = (lines or {})[i] or "", done = done })
	end
	return out
end

-- The reset countdown: "5:12:09" under a day, "3d 4h" past it (the weekly set).
local function left(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return Loc.t("quests.daysHours", { tostring(s // 86400), tostring((s % 86400) // 3600) })
	end
	return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
end

-- A quest's words, made here from Kind / Target / Value; the server's English is the fallback.
local function questText(q: any): string
	if type(q.Kind) == "string" and type(q.Target) == "number" then
		return QuestMath.text(q.Kind, q.Target)
	end
	return q.Text or ""
end
local function questLabel(q: any): string?
	if type(q.Kind) == "string" and type(q.Target) == "number" and type(q.Value) == "number" then
		return QuestMath.label(q.Kind, q.Value, q.Target)
	end
	return q.Label
end

local function readyIn(list: { any }?): number
	local n = 0
	for _, q in list or {} do
		if q.Done and not q.Claimed then
			n += 1
		end
	end
	return n
end

-- A quest row: claimable = the whole row is one Pressable (the tap floor) over its ListRow.
local function Row(props: any)
	local pressable = props.action ~= nil and props.action.onActivated ~= nil and not props.action.disabled
	return e(Pressable, {
		onActivated = if pressable then props.action.onActivated else nil,
		disabled = not pressable,
		sound = pressable,
		raiseOnHover = false,
		Size = UDim2.fromOffset(props.size.X, props.size.Y),
		LayoutOrder = props.LayoutOrder,
		render = function()
			return e(ListRow, props.row)
		end,
	})
end

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local data, setData = React.useState(nil :: any)
	local tab, setTab = React.useState("Daily")
	local claiming, setClaiming = React.useState(nil :: string?) -- (one claim at a time, like the server)
	local now, setNow = React.useState(serverNow())

	local function reload()
		task.spawn(function()
			local r = ask("GetQuests")
			if r and r.Ok then
				setData(r)
			end
		end)
	end
	-- on open and every POLL seconds while open (progress made elsewhere moves the bars)
	React.useEffect(function()
		reload()
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(POLL)
				if alive then
					reload()
				end
			end
		end)
		return function()
			alive = false
		end
	end, {})
	-- the countdown's clock (once a second, server time)
	React.useEffect(function()
		local alive = true
		task.spawn(function()
			while alive do
				task.wait(1)
				if alive then
					setNow(serverNow())
				end
			end
		end)
		return function()
			alive = false
		end
	end, {})

	local function claim(period: string, q: any)
		if claiming ~= nil then
			return
		end
		setClaiming(`{period}{q.Index}`)
		task.spawn(function()
			local r = ask("ClaimQuest", period, q.Index)
			if r and r.Ok then
				-- (r.Lines / r.Bonus: the granted lines, already in this player's language: the server's
				-- RewardMath.apply with the player)
				props.push({ kind = "success", text = `{questText(q)}! {table.concat(r.Lines or {}, ", ")}`, icon = "quests" })
				if r.Bonus then
					props.push({ kind = "levelUp", text = Loc.t("quests.allDone", { table.concat(r.Bonus, ", ") }), icon = "gift" })
				end
			elseif r then
				props.push({ kind = "error", text = r.Reason or "Try again" })
			end
			local get = ask("GetQuests")
			if get and get.Ok then
				setData(get)
			end
			setClaiming(nil)
		end)
	end

	-- geometry: the M window's main region under the line
	local size = MenuLayout.windowRect(theme.layout, "M", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, { line = true }).main
	local tap = if sc.touch then MenuLayout.minTap(sc.scale) else 0
	local rowW = math.floor(main.w - 2 * GAP - 16) -- (the padding both sides, the scrollbar)
	local rowH = math.max(ROW_H, tap)

	local items = {}
	for i, q in data and data[tab] or {} do
		local action
		if q.Claimed then
			action = { text = "Claimed", variant = "neutral", disabled = true }
		elseif q.Done then
			action = {
				text = "Claim",
				variant = "success",
				disabled = claiming ~= nil,
				onActivated = function()
					claim(tab, q)
				end,
			}
		end
		table.insert(items, e(Row, {
			key = `{tab}{i}`,
			LayoutOrder = i,
			size = Vector2.new(rowW, rowH),
			action = action,
			row = {
				tone = if q.Done and not q.Claimed then "gold" else TABS[tab].variant,
				icon = q.Icon or "quests",
				title = questText(q),
				progress = if q.Claimed then nil else { current = q.Value, max = q.Target, label = questLabel(q) },
				status = if q.Claimed then "Done" else nil,
				chips = chips(q.Rewards, q.Claimed == true),
				action = action,
				selected = q.Done and not q.Claimed,
				size = Vector2.new(rowW, rowH),
			},
		}))
	end
	-- the dailies' bonus: paid with the last claim of the set
	local bonus = data and data.Bonus
	if tab == "Daily" and bonus and (bonus.Count or 0) > 0 then
		table.insert(items, e(Row, {
			key = "bonus",
			LayoutOrder = #items + 1,
			size = Vector2.new(rowW, rowH),
			row = {
				tone = "pink",
				icon = "chest",
				title = Loc.t("quests.finishAll", { tostring(bonus.Count) }),
				progress = if bonus.Paid then nil else { current = bonus.Claimed or 0, max = bonus.Count, label = Loc.t("quests.claimedOf", { tostring(bonus.Claimed or 0), tostring(bonus.Count) }) },
				status = if bonus.Paid then "Paid" else nil,
				chips = chips(bonus.Rewards, bonus.Paid == true),
				size = Vector2.new(rowW, rowH),
			},
		}))
	end

	local daily, weekly = readyIn(data and data.Daily), readyIn(data and data.Weekly)
	local spec = TABS[tab]
	local ends = data and data[spec.ends]
	local line = if ends then { text = spec.reset(left(ends - now)), style = "gold" } else { text = "Loading quests...", style = "white" }
	return e(Window, {
		title = "Quests",
		icon = "quests",
		headerVariant = "orange",
		size = "M",
		headerContent = e(Tabs, {
			placement = "header",
			items = {
				{ id = "Daily", label = if daily > 0 then Loc.t("quests.tabDaily", { tostring(daily) }) else "Daily", variant = TABS.Daily.variant },
				{ id = "Weekly", label = if weekly > 0 then Loc.t("quests.tabWeekly", { tostring(weekly) }) else "Weekly", variant = TABS.Weekly.variant },
			},
			selected = tab,
			onSelect = setTab,
		}),
		line = line,
		empty = if data and #items == 0 then { icon = "quests", text = "No quests right now" } else nil,
		onClose = props.onClose,
	}, {
		List = if data and #items > 0
			then e(ScrollGrid, {
				key = "list-" .. tab,
				list = true,
				items = items,
				gap = GAP,
				padding = GAP,
				popIn = false,
				Size = UDim2.fromScale(1, 1),
			})
			else nil,
	})
end
