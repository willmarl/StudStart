--!nocheck
--[[
	The UI renders (tools/lib/UiRender: StudKit's React stand-in): the HUD (App's Root), every core
	window and every installed feature's windows, on a PC and on a phone, with a fresh save. A
	render error (a nil index, a bad prop, a missing module) fails here instead of in Studio.
	Features get this for free: their windows are found through the Registry.
]]

return function(ctx)
	local check = ctx.check
	local R = ctx.UiRender.new()
	local e = R.React.createElement
	local U = "ui: "

	local Save = R.shared("Core/Save")
	local Features = R.shared("Core/Features")
	local save = Save.template(Save.fragments())
	local noop = function() end
	local function props(id: string, settings: any)
		return { onClose = noop, open = noop, push = noop, save = save, settings = settings or {}, arg = nil, key = id }
	end

	local okApp, App = pcall(R.client, "Core/UI/App")
	check(U .. "App loads", okApp, App)

	-- the HUD still fits with every installed entry (StudKit HudShell.layout: nothing overlaps,
	-- all on screen, clear of the thumb zone), on a PC and a phone
	local HudShell = R.shared("UI/StudKit/Blocks/HudShell")
	local Theme = R.shared("UI/StudKit/Core/Theme")
	local HudConfig = R.shared("Config/Hud")
	local function dummies(list)
		local out = {}
		for i, h in list do
			out[i] = { id = h.id, label = h.label, icon = h.icon, variant = h.variant or "info", onActivated = noop }
		end
		return out
	end
	local nav = dummies(HudConfig.nav)
	for _, h in dummies(Features.hud("nav")) do
		table.insert(nav, h)
	end
	local live = dummies(HudConfig.liveops)
	for _, h in dummies(Features.hud("liveops")) do
		table.insert(live, h)
	end
	for _, device in { "desktop", "phone" } do
		local data = HudShell.resolve({
			counters = { { id = "currency", icon = "coin", value = 0, onPlus = noop } },
			nav = nav,
			liveOps = live,
			toggles = { { id = "dev", icon = "settings", on = true }, { id = "music", icon = "music", on = true } },
			gear = {},
		})
		local l = HudShell.layout(R.scaleFor(device), Theme.build("Toy"), data)
		check(U .. `HUD fits with {#nav} nav + {#live} live-ops ({device})`, l.fits)
	end

	for _, device in { "desktop", "phone" } do
		if okApp then
			local tree, err = R.render(e(App.Root), device)
			check(U .. `HUD renders ({device})`, tree ~= nil, err)
			if tree then
				check(U .. `HUD shows the Shop ({device})`, R.Stub.hasText(tree, "Shop"))
				for _, h in Features.hud("liveops") do
					check(U .. `HUD shows {h.feature}'s {h.label} ({device})`, R.Stub.hasText(tree, h.label))
				end
			end
		end
		for _, id in { "shop", "settings", "dev", "foo", "bar", "baz" } do
			local okW, Windows = pcall(R.client, "Core/UI/Windows")
			check(U .. "Windows loads", okW, Windows)
			if okW then
				local Comp = Windows.get(id)
				check(U .. `core window {id} exists`, Comp ~= nil)
				if Comp then
					local tree, err = R.render(e(Comp, props(id)), device)
					check(U .. `core window {id} renders ({device})`, tree ~= nil, err)
				end
			end
		end
		for windowId, w in Features.windows() do
			local okM, Comp = pcall(R.client, `Features/{w.feature}/{w.module}`)
			check(U .. `{w.feature} window {windowId} loads`, okM, Comp)
			if okM then
				local tree, err = R.render(e(Comp, props(windowId, Features.get(w.feature).settings)), device)
				check(U .. `{w.feature} window {windowId} renders ({device})`, tree ~= nil, err)
			end
		end
	end
end
