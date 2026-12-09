--[[
	The whole screen UI (React-lua + StudKit), mounted once:
	  - the HUD: StudKit's HudShell block (currency counter with "+", the left nav, the top-right
	    live-ops row, the Music / Sfx toggles, the gear -> Settings), fed from Config/Hud plus every
	    feature's manifest `hud` entries (Shared/Core/Features.hud)
	  - one window at a time, opened by id: the core's (Core/UI/Windows) or a feature's
	    (its manifest `windows`); features open them with ctx.App.open(id)
	  - toasts (server "Toast" + App.push) and the "+N" pops by the counter (server "Gain")
	  - the trailer flag (Shared/Core/Trailer): while a trailer shot runs, toasts and "+N" pops
	    are dropped and only the windows the shot asks for open (App.hold, set by the catalog
	    feature `trailer`)
	Render cost: the HUD re-renders only when what it draws changes (its entries' attributes, the
	currency, Settings, the open window); toasts, pops, the open window and countdown pills are
	their own components. Never subscribe the root to every attribute or every save push: a
	whole-HUD re-render costs ~20 ms and HP regen writes an attribute ~5x a second (frame hitches).

	A HUD entry: { slot, id, label, icon, window?, variant?, order?, badgeAttr?, progressAttr?, hideAttr?, countdownAttr? }
	  progressAttr   a LocalPlayer attribute holding a fraction 0..1 (how close the next goal is):
	                 under 1 a red "45%" badge, 1 or more a green "READY" (DigPower's Rebirth
	                 button). It wins over badgeAttr; a non-number shows nothing (e.g. maxed out)
	  badgeAttr      a LocalPlayer attribute: a number > 0 shows that number in a red dot, true
	                 shows "!", a non-empty string ("1:47", "NEW") shows a small dark pill
	  countdownAttr  a LocalPlayer attribute holding a SERVER time (Workspace:GetServerTimeNow()):
	                 while badgeAttr shows nothing, a dark pill counts down to it ("1:47"); the pill
	                 ticks itself each second (StudKit Badge `countdownTo`), the HUD does not
	                 (HarvestHex's Gifts button). The server sets it once, not every second.
	  hideAttr       a LocalPlayer attribute: true hides the entry (e.g. every gift claimed)
	A window module returns a React component; it gets props
	  { onClose, open(id), push(toast), topUp(short), save, settings (its feature's), arg? (App.open's 2nd arg) }.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local Packages = require(StudKit.Packages)
local React, ReactRoblox = Packages.React, Packages.ReactRoblox
local Provider = require(StudKit.Core.Provider)
local Hooks = require(StudKit.Core.Hooks)
local GameTheme = require(StudKit.GameTheme)
local HudShell = require(StudKit.Blocks.HudShell)
local ToastStack = require(StudKit.Components.ToastStack)
local Game = require(Shared.Config.Game)
local HudConfig = require(Shared.Config.Hud)
local Features = require(Shared.Core.Features)
local Remotes = require(Shared.Core.Remotes)
local StoreMath = require(Shared.Core.StoreMath)
local Trailer = require(Shared.Core.Trailer)
local State = require(script.Parent.Parent.State)
local Windows = require(script.Parent.Windows)
local GainPops = require(script.Parent.GainPops)

local e = React.createElement
local player = Players.LocalPlayer

local App = {}

-- Set while the app is mounted; App.open / App.push work from any controller.
local handles: any = { open = nil, push = nil }

-- A hold (the trailer director's shots, dev-only): while one is set, or the trailer flag is
-- (Shared/Core/Trailer.active), toasts (the server's and App.push) and the "+N" pops are
-- dropped, and only the windows the hold lists may open (App.open(nil) still closes).
-- App.hold({ windows = { [id] = true } }); App.hold(nil) lifts it.
local hold: any = nil
function App.hold(h: any?)
	hold = h
end
local function quiet(): boolean
	return hold ~= nil or Trailer.active(player)
end
App.quiet = quiet

function App.open(id: string?, arg: any?)
	if id ~= nil and quiet() and not (hold and type(hold.windows) == "table" and hold.windows[id]) then
		return
	end
	if handles.open then
		handles.open(id, arg)
	end
end

function App.push(toast: any)
	if quiet() then
		return
	end
	if handles.push then
		handles.push(toast)
	end
end

-- The top-up a darkened buy button offers (StudKit `onDisabledActivated`): prompt the cheapest
-- currency pack that covers `short` (Shared/Core/StoreMath.topUp). Never a random item.
function App.topUp(short: number)
	local pack = StoreMath.topUp(math.max(1, short), State.get())
	if not pack then
		return
	end
	task.spawn(function()
		local res = Remotes.Function("StorePrompt"):InvokeServer(pack.key)
		if type(res) == "table" and not res.Ok then
			App.push({ kind = "error", text = res.Reason or "Try again" })
		end
	end)
end

-- "1:47" / "12:05" / "1:02:03" for a count of seconds (the countdown pill)
local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h, m = s // 3600, (s // 60) % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s % 60)
	end
	return string.format("%d:%02d", m, s % 60)
end
App.clock = clock

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- StudKit Badge props for an entry (nil = no badge). `now` = the server time (countdowns). A
-- countdown is a self-ticking pill (Badge `countdownTo`): only the pill re-renders each second.
local function badgeOf(item: any, attrs: any, now: number?): any
	local p = item.progressAttr and attrs[item.progressAttr]
	if type(p) == "number" and p == p then
		local ready = p >= 1
		return {
			kind = "dot",
			text = if ready then "READY" else `{math.clamp(math.floor(p * 100 + 1e-6), 0, 99)}%`,
			variant = if ready then "success" else "danger",
			notifyKey = ready, -- (the badge sound plays again when it turns READY, not on every %)
			attention = ready, -- (a percent doesn't light the nav's More "!"; READY does)
		}
	end
	local v = item.badgeAttr and attrs[item.badgeAttr]
	if type(v) == "number" and v > 0 then
		return v
	elseif v == true then
		return "!"
	elseif type(v) == "string" and v ~= "" then
		return { kind = "pill", text = v, variant = "dark", notify = false }
	end
	local at = item.countdownAttr and attrs[item.countdownAttr]
	if type(at) == "number" and at > (now or serverNow()) then
		return { kind = "pill", countdownTo = at, format = clock, now = serverNow, variant = "dark", notify = false }
	end
	return nil
end
App.badgeOf = badgeOf

-- every LocalPlayer attribute a HUD entry reads (badgeAttr / progressAttr / hideAttr / countdownAttr): the HUD
-- re-renders when one of THESE changes, never on Hp & co
local function attrNames(lists: { { any } }): { string }
	local seen, out = {}, {}
	for _, list in lists do
		for _, item in list do
			for _, k in { "badgeAttr", "progressAttr", "hideAttr", "countdownAttr" } do
				local n = item[k]
				if type(n) == "string" and not seen[n] then
					seen[n] = true
					table.insert(out, n)
				end
			end
		end
	end
	table.sort(out)
	return out
end
App.attrNames = attrNames

-- `handlers[item.id]` = one stable onActivated per entry (the buttons' props stay equal, so the
-- memoized StudKit buttons skip re-rendering)
local function entries(list: { any }, attrs: any, handlers: { [string]: () -> () }): { any }
	local out = {}
	for _, item in list do
		if not (item.hideAttr and attrs[item.hideAttr] == true) then
			table.insert(out, {
				id = item.id,
				label = item.label,
				icon = item.icon,
				variant = item.variant,
				badge = badgeOf(item, attrs),
				onActivated = handlers[item.id],
			})
		end
	end
	return out
end

local function sorted(a: { any }, b: { any }): { any }
	local all = table.clone(a)
	table.move(b, 1, #b, #all + 1, all)
	table.sort(all, function(x, y)
		return (x.order or 100) < (y.order or 100)
	end)
	return all
end

local DEFAULT_SETTINGS = table.freeze({ Music = true, Sfx = true })

local function selectCurrency(save: any): number
	return if save then save[Game.currency.key] or 0 else 0
end

local function selectSettings(save: any): any
	return (save and save.Settings) or DEFAULT_SETTINGS
end

-- the open window: its own component, so a save push re-renders IT (it gets the whole save)
local function WindowHost(props: any)
	local save = State.useSave()
	return e(props.component, {
		arg = props.arg,
		save = save,
		settings = Windows.settingsOf(props.id),
		onClose = props.onClose,
		open = props.open,
		push = props.push,
		topUp = App.topUp, -- (a darkened buy button's offer: the cheapest pack covering `short`)
	})
end

-- the toasts: their own component (a toast re-renders the stack, not the HUD)
local function Toasts(_props: any)
	local toasts = ToastStack.useToasts(2)
	handles.push = toasts.push
	React.useEffect(function()
		local c = Remotes.Event("Toast").OnClientEvent:Connect(function(text, kind, icon)
			if quiet() then
				return
			end
			toasts.push({ text = text, kind = kind or "info", icon = icon })
		end)
		return function()
			c:Disconnect()
		end
	end, {})
	return e(ToastStack.Stack, { toasts = toasts })
end

-- the "+N" pops by the counter: their own component too
local function Pops(props: any)
	local pops = GainPops.usePops()
	React.useEffect(function()
		local c = Remotes.Event("Gain").OnClientEvent:Connect(function(amount, kind)
			if quiet() then
				return
			end
			pops.add(amount, kind)
		end)
		return function()
			c:Disconnect()
		end
	end, {})
	return e(GainPops.Layer, { pops = pops, hud = props.hud })
end

local function push(toast: any)
	App.push(toast)
end

local function Root()
	-- only the slices the HUD draws: a save push re-renders it only when one of these changes
	local currency = State.useSaveSelector(selectCurrency)
	local settings = State.useSaveSelector(selectSettings)
	local openState, setOpenState = React.useState({ id = nil, arg = nil })

	local setOpen = React.useCallback(function(id: string?, arg: any?)
		setOpenState({ id = id, arg = arg })
	end, {})
	handles.open = setOpen

	-- the entry lists, their attribute names and the stable handlers: built once
	local static = React.useMemo(function()
		local navList = sorted(HudConfig.nav, Features.hud("nav"))
		local liveList = sorted(HudConfig.liveops, Features.hud("liveops"))
		local handlers = {}
		for _, list in { navList, liveList } do
			for _, item in list do
				handlers[item.id] = function()
					setOpen(item.window or item.id)
				end
			end
		end
		return {
			navList = navList,
			liveList = liveList,
			names = attrNames({ navList, liveList }),
			handlers = handlers,
			onPlus = function()
				setOpen("shop", "packs")
			end,
			onGear = function()
				setOpen("settings")
			end,
			onDev = function()
				setOpen("dev")
			end,
			onClose = function()
				setOpen(nil)
			end,
		}
	end, {})
	local attrs = Hooks.useAttributes(player, static.names)

	local nav = React.useMemo(function()
		return entries(static.navList, attrs, static.handlers)
	end, { attrs })
	local liveOps = React.useMemo(function()
		return entries(static.liveList, attrs, static.handlers)
	end, { attrs })

	local music = settings.Music
	local onMusic = React.useCallback(function()
		Remotes.Event("Setting"):FireServer("Music", not music)
	end, { music })
	local toggles = React.useMemo(function()
		local list = {
			{ id = "music", icon = "music", on = music, tooltip = "Music", onActivated = onMusic },
		}
		if RunService:IsStudio() then
			table.insert(list, 1, { id = "dev", icon = "settings", label = "DEV", on = true, tooltip = "Dev panel", onActivated = static.onDev })
		end
		return list
	end, { music, onMusic } :: { any })

	local hud = React.useMemo(function()
		return {
			counters = {
				{
					id = "currency",
					icon = Game.currency.icon,
					value = currency,
					style = Game.currency.style,
					onPlus = static.onPlus,
				},
			},
			nav = nav,
			liveOps = liveOps,
			toggles = toggles,
			gear = { tooltip = "Settings", onActivated = static.onGear },
		}
	end, { currency, nav, liveOps, toggles } :: { any })

	local window = nil
	if openState.id then
		local Component = Windows.get(openState.id)
		if Component then
			window = e(WindowHost, {
				key = openState.id,
				id = openState.id,
				component = Component,
				arg = openState.arg,
				onClose = static.onClose,
				open = setOpen,
				push = push,
			})
		end
	end

	return e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, {
		Hud = e(HudShell.Block, hud),
		Window = window,
		Toasts = e(Toasts),
		Pops = e(Pops, { hud = hud }),
	})
end

-- (exported for tools/checks/ui: the HUD rendered in Lune)
App.Root = Root

-- React's scheduler yields every 15 ms by default (a 15 ms slice + the frame's own work = a
-- 31 ms frame). 5 ms slices spread any leftover render work thinner across frames.
-- (unstable_forceFrameRate(0) resets the slice to 5 ms in React-lua 17.)
function App.tuneScheduler()
	pcall(function()
		local index = ReplicatedStorage:FindFirstChild("Packages")
		index = index and index:FindFirstChild("_Index")
		if not index then
			return
		end
		for _, pkg in index:GetChildren() do
			if string.match(pkg.Name, "^jsdotlua_scheduler@") then
				local mod = pkg:FindFirstChild("scheduler")
				local Scheduler = mod and require(mod) :: any
				if Scheduler and type(Scheduler.unstable_forceFrameRate) == "function" then
					Scheduler.unstable_forceFrameRate(0)
				end
			end
		end
	end)
end

function App.Start()
	App.tuneScheduler()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	local gui = Instance.new("ScreenGui")
	gui.Name = "GameUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local root = ReactRoblox.createRoot(gui)
	root:render(e(Provider.Provider, Provider.fromGameTheme(GameTheme), { App = e(Root) }))
end

return App
