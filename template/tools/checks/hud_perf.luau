--!nocheck
--[[
	HUD render cost (frame hitches): the HUD re-renders only when what it draws changes.
	A whole-HUD re-render costs ~20 ms in a real game, and HP regen writes an attribute ~5x a
	second, so a root listening to EVERY attribute or EVERY save push hitches the frame.
	  - App's Root: only its entries' badge / hide / countdown attributes (StudKit Hooks.useAttributes),
	    the currency and Settings save slices (State.useSaveSelector); countdowns tick in the pill
	  - State.useSaveSelector on a live mini React: a push that leaves the slice equal = no render
	  - Hooks.useAttributes on a live mini React: another attribute = no render
	  - App.Start sets React's scheduler slice to 5 ms (App.tuneScheduler)
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")

-- a one-component React with real state, refs, effects and re-renders on a real state change
local function liveReact()
	local R = {}
	local cells, effects, idx = {}, {}, 0
	local dirty = false
	local pending = {}
	local function depsChanged(a, b)
		if a == nil or b == nil or #a ~= #b then
			return true
		end
		for i = 1, #a do
			if a[i] ~= b[i] then
				return true
			end
		end
		return false
	end
	function R.useState(init)
		idx += 1
		local i = idx
		if cells[i] == nil then
			cells[i] = { v = if type(init) == "function" then init() else init }
		end
		local cell = cells[i]
		return cell.v, function(u)
			local nv = if type(u) == "function" then u(cell.v) else u
			if nv ~= cell.v then
				cell.v = nv
				dirty = true
			end
		end
	end
	function R.useRef(v)
		idx += 1
		if cells[idx] == nil then
			cells[idx] = { current = v }
		end
		return cells[idx]
	end
	function R.useEffect(fn, deps)
		idx += 1
		local slot = effects[idx]
		if slot == nil or depsChanged(slot.deps, deps) then
			table.insert(pending, { i = idx, fn = fn, deps = deps })
		end
	end
	function R.useMemo(fn)
		return fn()
	end
	function R.useCallback(fn)
		return fn
	end
	local h = { React = R, renders = 0 }
	function h.flush(force)
		local guard = 0
		while force or dirty do
			force, dirty = false, false
			guard += 1
			assert(guard < 50, "render loop")
			idx, pending = 0, {}
			h.renders += 1
			h.result = h.component()
			for _, p in pending do
				local old = effects[p.i]
				if old and old.cleanup then
					old.cleanup()
				end
				effects[p.i] = { deps = p.deps, cleanup = p.fn() }
			end
		end
	end
	function h.mount(component)
		h.component = component
		h.flush(true)
	end
	function h.unmount()
		for _, s in effects do
			if s.cleanup then
				s.cleanup()
			end
		end
		effects = {}
	end
	return h
end

local function newSignal()
	local list = {}
	local sig = { count = 0 }
	function sig.Connect(_, fn)
		local c = { fn = fn, on = true }
		table.insert(list, c)
		sig.count += 1
		return {
			Disconnect = function()
				if c.on then
					c.on = false
					sig.count -= 1
				end
			end,
		}
	end
	function sig.fire(...)
		for _, c in table.clone(list) do
			if c.on then
				c.fn(...)
			end
		end
	end
	return sig
end

local function anyProxy()
	local p
	p = setmetatable({}, {
		__index = function()
			return p
		end,
		__call = function()
			return p
		end,
	})
	return p
end

local function load(path, env)
	return luau.load(luau.compile(fs.readFile(path)), { debugName = path, environment = env })()
end

return function(ctx)
	local check = ctx.check
	local P = "hud perf: "
	local APP = "src/client/Core/UI/App.luau"
	local STATE = "src/client/Core/State.luau"
	local HOOKS = "src/shared/UI/StudKit/Core/Hooks.luau"
	local app = fs.readFile(APP)

	-- source: the root never listens to everything
	check(P .. "App listens to no unfiltered AttributeChanged", not string.find(app, "AttributeChanged:Connect(function()", 1, true))
	local root = string.match(app, "local function Root%(%)(.-)\nend\n") or ""
	check(P .. "App's Root found", root ~= "")
	check(P .. "Root reads save slices, not the whole save", not string.find(root, "State.useSave()", 1, true) and string.find(root, "State.useSaveSelector(", 1, true) ~= nil)
	check(P .. "Root subscribes to its entries' attributes only", string.find(root, "Hooks.useAttributes(player, static.names)", 1, true) ~= nil)
	check(P .. "App.Start sets the scheduler slice (tuneScheduler)", string.find(app, "function App.Start()\n\tApp.tuneScheduler()", 1, true) ~= nil or string.find(app, "function App.Start()\r\n\tApp.tuneScheduler()", 1, true) ~= nil)

	-- App's helpers
	local R = ctx.UiRender.new()
	local okApp, App = pcall(R.client, "Core/UI/App")
	check(P .. "App loads", okApp, App)
	if okApp then
		local names = App.attrNames({
			{ { badgeAttr = "B1", hideAttr = "H1" }, { countdownAttr = "C1", badgeAttr = "B1" } },
			{ { id = "plain" }, { hideAttr = "A0" } },
		})
		check(P .. "attrNames: badge / hide / countdown names, deduped and sorted", table.concat(names, ",") == "A0,B1,C1,H1", table.concat(names, ","))
		local item = { badgeAttr = "B", countdownAttr = "At" }
		local b = App.badgeOf(item, { At = 1000 + 107 }, 1000)
		check(P .. "badgeOf: a future countdownAttr = a self-ticking pill", type(b) == "table" and b.kind == "pill" and b.countdownTo == 1107 and b.text == nil)
		check(P .. "badgeOf: badgeAttr wins over the countdown", App.badgeOf(item, { B = 3, At = 1107 }, 1000) == 3)
		check(P .. "badgeOf: a past countdown = no badge", App.badgeOf(item, { At = 900 }, 1000) == nil)
		-- progressAttr (DigPower's Rebirth button): "57%" in red, then a green READY
		local prog = { progressAttr = "Pr", badgeAttr = "B" }
		local half = App.badgeOf(prog, { Pr = 0.574, B = true }, 1000)
		check(P .. "badgeOf: a progress fraction = a red percent (wins over badgeAttr)", type(half) == "table" and half.text == "57%" and half.variant == "danger" and half.notifyKey == false and half.attention == false)
		local done = App.badgeOf(prog, { Pr = 1 }, 1000)
		check(P .. "badgeOf: progress 1 = a green READY", type(done) == "table" and done.text == "READY" and done.variant == "success" and done.notifyKey == true and done.attention == true)
		check(P .. "badgeOf: 0.57 reads 57% (not 56: 0.57 * 100 = 56.99...)", App.badgeOf(prog, { Pr = 0.57 }, 1000).text == "57%" and App.badgeOf(prog, { Pr = 0.29 }, 1000).text == "29%")
		check(P .. "badgeOf: 0.999 still reads 99%, never 100%", App.badgeOf(prog, { Pr = 0.999 }, 1000).text == "99%")
		check(P .. "badgeOf: no progress (maxed) falls back to badgeAttr", App.badgeOf(prog, { B = 2 }, 1000) == 2 and App.badgeOf(prog, {}, 1000) == nil)
		check(P .. "attrNames: includes progressAttr", table.concat(App.attrNames({ { prog } }), ",") == "B,Pr")
	end

	-- State.useSaveSelector on a live React
	do
		local h = liveReact()
		local Hooks = load(HOOKS, { script = anyProxy(), require = function()
			return { React = h.React }
		end })
		local saveEvent = newSignal()
		local bindable = newSignal()
		local remotes = {
			Event = function()
				return { OnClientEvent = saveEvent }
			end,
			Function = function()
				return { InvokeServer = function()
					return nil
				end }
			end,
		}
		local env = {
			game = { GetService = function()
				return { WaitForChild = function()
					return anyProxy()
				end }
			end },
			Instance = { new = function()
				return { Event = bindable, Fire = function(_, ...)
					bindable.fire(...)
				end }
			end },
			task = { spawn = function() end, wait = function() end },
			require = function(p)
				return nil
			end,
		}
		local n = 0
		env.require = function()
			n += 1
			if n == 1 then
				return remotes
			elseif n == 2 then
				return { React = h.React }
			end
			return Hooks
		end
		local okS, State = pcall(load, STATE, env)
		check(P .. "State loads (live)", okS, State)
		if okS then
			State.Start()
			local push = function(d)
				saveEvent.fire(d)
				h.flush()
			end
			push({ Coins = 5, Settings = { Music = true }, Stats = { Kills = 1 } })
			local seen
			h.mount(function()
				seen = State.useSaveSelector(function(d)
					return if d then d.Coins else 0
				end)
				return nil
			end)
			check(P .. "useSaveSelector: first render has the slice", seen == 5, tostring(seen))
			local base = h.renders
			for i = 2, 21 do
				push({ Coins = 5, Settings = { Music = true }, Stats = { Kills = i } })
			end
			check(P .. "useSaveSelector: 20 pushes with the slice unchanged = no render", h.renders == base, `{h.renders - base} renders`)
			push({ Coins = 9, Settings = { Music = true }, Stats = { Kills = 22 } })
			check(P .. "useSaveSelector: a changed slice renders once", h.renders == base + 1 and seen == 9, `{h.renders - base} renders, {seen}`)
			h.unmount()
			check(P .. "useSaveSelector: unmount disconnects", bindable.count == 0, tostring(bindable.count))
		end

		-- the same save, whole: what useSave would cost (every push renders)
		local h2 = liveReact()
		local n2 = 0
		env.require = function()
			n2 += 1
			if n2 == 1 then
				return remotes
			elseif n2 == 2 then
				return { React = h2.React }
			end
			return Hooks
		end
		local okS2, State2 = pcall(load, STATE, env)
		if okS2 then
			State2.Start()
			h2.mount(function()
				State2.useSave()
				return nil
			end)
			local base = h2.renders
			for i = 1, 5 do
				saveEvent.fire({ Coins = 5, Stats = { Kills = i } })
				h2.flush()
			end
			check(P .. "(control) useSave renders on every push", h2.renders == base + 5, `{h2.renders - base} renders`)
		end
	end

	-- Hooks.useAttributes on a live React: another attribute never re-renders
	do
		local h = liveReact()
		local Hooks = load(HOOKS, { script = anyProxy(), require = function()
			return { React = h.React }
		end })
		local changed = newSignal()
		local attrs = { Gifts = 2, Hp = 100 }
		local inst = {
			AttributeChanged = changed,
			GetAttribute = function(_, k)
				return attrs[k]
			end,
		}
		local function set(k, v)
			attrs[k] = v
			changed.fire(k)
			h.flush()
		end
		local seen
		h.mount(function()
			seen = Hooks.useAttributes(inst, { "Gifts" })
			return nil
		end)
		local base = h.renders
		for i = 1, 25 do
			set("Hp", 100 - i)
		end
		check(P .. "useAttributes: 25 writes of another attribute = no render", h.renders == base, `{h.renders - base} renders`)
		set("Gifts", 3)
		check(P .. "useAttributes: its own attribute renders once", h.renders == base + 1 and seen.Gifts == 3)
	end
end
