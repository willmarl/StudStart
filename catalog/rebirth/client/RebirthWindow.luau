--[[
	The Rebirth window (manifest `windows.rebirth`; copied from DigPower's UI/Menus/Rebirth, StudKit
	pattern M1 Compare, docs/MENUS.md 3.1). Props: { onClose, open, push, save, settings, arg }.

	  line     "Rebirth resets your {{currency}}!" (what is lost, once)
	  compare  two columns, "Now" / "Rebirth 2" -> "Rebirth 3": one pill pair per thing that
	           improves (the {{currency}} multiplier), joined by chevrons that pulse once you can
	           rebirth; the "after" column breathes (ComparePills `wave`)
	  footer   the {{currency}} bar right above the buttons, then Rebirth (darkened until the bar is
	           full: a click offers the cheapest pack that covers the rest) beside Skip Rebirth
	           (the SkipRebirth product, caption "REBIRTH NOW"). Skip hides at Max.
	  max      one centred "MAX" column, no buttons
	The server checks everything again (the Rebirth remote, StorePrompt).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Format = require(StudKit.Core.Format)
local Window = require(StudKit.Components.Window)
local ActionBar = require(StudKit.Components.ActionBar)
local ComparePills = require(StudKit.Components.ComparePills)
local Game = require(Shared.Config.Game)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local StoreMath = require(Shared.Core.StoreMath)
local RebirthMath = require(Shared.Features.rebirth.RebirthMath)

local e = React.createElement

local function multText(r: number): string
	return Loc.t("rebirth.mult", { mult = Format.short(RebirthMath.mult(r)), currency = Game.currency.name })
end

local function call(name: string, ...): any
	local ok, res = pcall(function(...)
		return Remotes.Function(name):InvokeServer(...)
	end, ...)
	return if ok and type(res) == "table" then res else { Ok = false, Reason = "Connection problem, try again" }
end

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local busy, setBusy = React.useState(false)
	local d = props.save or {}
	local rebirths = (d.Rebirth and d.Rebirth.Count) or 0
	local have = d[Game.currency.key] or 0
	local cost = RebirthMath.cost(rebirths)
	local maxed = not (RebirthMath.can(rebirths, 0, true))
	local ready = not maxed and have >= cost

	-- the body's width: the compare and the action row share one column grid (DigPower)
	local size = MenuLayout.windowSize(theme.layout.window or theme.layout, "M", sc.device, sc.design)
	local probe = { requirement = {}, premium = {}, actions = {} }
	local regions = MenuLayout.windowRegions(size, theme.preset.window, { line = true, footerHeight = MenuLayout.actionBarHeight(probe) })
	local width = math.min(regions.main.w, 960)
	local rows = {
		{ icon = Game.currency.icon, before = multText(rebirths), after = multText(if maxed then rebirths else rebirths + 1), variant = "gold" },
	}
	local pillHeight = math.max(56, math.min(100, regions.main.h - 52))
	local grid = MenuLayout.compare(width, #rows, { pillHeight = pillHeight })

	local function go()
		if busy then
			return
		end
		setBusy(true)
		task.spawn(function()
			local res = call("Rebirth")
			setBusy(false)
			if res.Ok then
				local done = { n = tostring(res.Rebirths), mult = Format.short(RebirthMath.mult(res.Rebirths)), currency = Game.currency.name }
				props.push({ kind = "levelUp", text = Loc.t("rebirth.done", done), icon = "rebirth" })
			else
				props.push({ kind = "error", text = res.Reason or "Can't rebirth yet" })
			end
		end)
	end

	local footer = nil
	if not maxed then
		local skip = StoreMath.get("SkipRebirth")
		local bar: any = {
			columns = grid.columns,
			busy = busy,
			requirement = {
				current = math.min(have, cost),
				max = cost,
				icon = Game.currency.icon,
				unit = Game.currency.name,
				variant = "currency",
				format = Format.short,
			},
			actions = {
				{
					text = "Rebirth",
					variant = "success",
					disabled = not ready,
					onActivated = go,
					-- short: offer the cheapest currency pack that covers the rest (never random)
					onDisabledActivated = function()
						if props.topUp and not busy then
							props.topUp(cost - have) -- (the window prop: the core's top-up)
						end
					end,
				},
			},
			premium = if skip
				then {
					text = "Skip Rebirth",
					price = skip.price,
					caption = "REBIRTH NOW",
					variant = "rainbow",
					onActivated = function()
						task.spawn(function()
							local res = call("StorePrompt", "SkipRebirth")
							if not res.Ok then
								props.push({ kind = "error", text = res.Reason or "Try again" })
							end
						end)
					end,
				}
				else nil,
		}
		if not bar.premium then
			-- (alone: centred, one column wide)
			bar.columns = { { x = grid.left.x + math.floor((width - grid.left.w) / 2), w = grid.left.w } }
		end
		bar.Size = UDim2.fromOffset(width, MenuLayout.actionBarHeight(bar))
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.fromScale(0.5, 0)
		footer = e(ActionBar, bar)
	end

	return e(Window, {
		title = "Rebirth",
		icon = "rebirth",
		headerVariant = "pink",
		size = "M",
		onClose = props.onClose,
		line = if maxed then { text = "Max rebirths reached!", style = "gold" } else `Rebirth resets your {Game.currency.name}!`,
		footer = footer,
	}, {
		Compare = e(ComparePills, {
			width = width,
			before = { title = if rebirths == 0 then "Now" else Loc.t("rebirth.title", { n = tostring(rebirths) }) },
			after = { title = Loc.t("rebirth.title", { n = tostring(rebirths + 1) }) },
			rows = rows,
			ready = ready and not busy,
			tierKey = rebirths,
			wave = true,
			maxed = maxed,
			maxTitle = Loc.t("rebirth.title", { n = tostring(rebirths) }),
			pillHeight = pillHeight,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
		}),
	})
end
