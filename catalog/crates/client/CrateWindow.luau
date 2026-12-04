--[[
	A crate tier's window (manifest `windows.crate`; opened by its pad: props.arg = the tier id).
	DigPower's crate window, as HarvestHex copied it for its egg stations (the owner: "should of
	just copy the code from DigPower ... colorful cards and the 3 buttons below it to open"):
	  - frameless (met in the world), the crate's name straddling the top
	  - its pets as rarity cards with their real odds (StudKit OddsRow: the rarest featured, OP!),
	    each card the pet's 3D model (Shared pets PetArt)
	  - the pity bar ("Legendary in 12 opens"), the one price huge with the currency icon (red when
	    you can't afford it), the pet storage chip (its "+" prompts +50 Pet Storage)
	  - three key tiles under the panel: E Open x1 (or "Open Free" with a free crate held),
	    R Open x10, T Auto. On touch the letters hide and the tiles are the tap targets.
	The flow (the owner, DigPower's crates): "the menu closes so you can watch the crate do its
	opening animation, then menu pops back up showing what you got":
	  - x1: OpenCrate(tier, 1), the window hides (the component stays mounted, so Auto survives),
	    the station plays (client/CrateStations), the reveal shows the pet (client/CrateReveal),
	    then the window comes back for the next open.
	  - x10: one call (all ten or none), the station plays once, then the results popup (StudKit
	    ClaimPopup, rarest first) with OK and Again x10.
	  - Auto: one at a time (open, station, the short reveal with Stop Auto) until Stop, the window
	    closes (stepping off the pad), the currency or the room runs out, or the server refuses
	    (CrateMath.autoStop); a toast says why and how many, and the window comes back.
	  - A dark tile (short of the currency) offers the cheapest currency pack that covers it (the
	    player presses Open after it lands: never a random roll straight after a Robux purchase);
	    a full storage offers +50 Pet Storage.
	Soft currency only: no crate is ever sold for Robux (no paid random items).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local KeyTile = require(StudKit.Components.KeyTile)
local OddsRow = require(StudKit.Components.OddsRow)
local ProgressBar = require(StudKit.Components.ProgressBar)
local StatChip = require(StudKit.Components.StatChip)
local ClaimPopup = require(StudKit.Components.ClaimPopup)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Icon = require(StudKit.Primitives.Icon)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Format = require(StudKit.Core.Format)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local Game = require(Shared.Config.Game)
local CrateConfig = require(Shared.Features.crates.CrateConfig)
local CrateMath = require(Shared.Features.crates.CrateMath)
local PetConfig = require(Shared.Features.pets.PetConfig)
local PetMath = require(Shared.Features.pets.PetMath)
local PetArt = require(Shared.Features.pets.PetArt)
local CrateStations = require(script.Parent.CrateStations)
local CrateReveal = require(script.Parent.CrateReveal)
local CrateState = require(script.Parent.CrateState)

local e = React.createElement

local TILE, TILE_GAP = 119, 70 -- the key tiles (DigPower's crate window)
local EMPTY = { Pets = { NextId = 1, List = {}, Equipped = {} }, Crates = { Pity = {}, Free = {}, Opened = 0 }, Passes = {} }

-- The station's opening for this answer; yields until it has played. False = it couldn't
-- (too far, not loaded): the reveal shows straight away.
local function playStation(tierId: string): boolean
	local done = false
	local played = CrateStations.Play(tierId, nil, function()
		done = true
	end)
	if not played then
		return false
	end
	local t0 = os.clock()
	while not done and os.clock() - t0 < CrateMath.WORLD_WAIT do
		task.wait()
	end
	return true
end

local function promptPass(props: any, key: string, ownedText: string, save: any)
	return function()
		if save.Passes and save.Passes[key] then
			props.push({ kind = "info", text = ownedText })
			return
		end
		task.spawn(function()
			local res = Remotes.Function("StorePrompt"):InvokeServer(key)
			if type(res) == "table" and not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end
end

local function CrateWindow(props: any)
	local save = props.save or EMPTY
	if type(save.Pets) ~= "table" or type(save.Crates) ~= "table" then
		save = EMPTY
	end
	local tier = CrateMath.tier(props.arg)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local busy, setBusy = React.useState(false)
	local auto, setAuto = React.useState(false)
	local hidden, setHidden = React.useState(false) -- the station's opening has the stage
	local reveal, setReveal = React.useState(nil :: any) -- the x1 / Auto reveal on screen
	local results, setResults = React.useState(nil :: any) -- the last x10 (its popup)
	local autoCount, setAutoCount = React.useState(0)
	local saveRef = React.useRef(save)
	saveRef.current = save
	local autoRef = React.useRef(nil :: any) -- the running Auto: { on, count, closed }
	local openRef = React.useRef(true)
	local revealDone = React.useRef(nil :: any)

	React.useEffect(function()
		openRef.current = true
		CrateState.open = true
		CrateState.tier = tier.id
		return function()
			-- closing the window (stepping off the pad) stops Auto
			openRef.current = false
			CrateState.open = false
			CrateState.tier = nil
			if autoRef.current then
				autoRef.current.on = false
				autoRef.current.closed = true
			end
			if revealDone.current then
				revealDone.current()
			end
		end
	end, {})

	local function setShown(on: boolean)
		if openRef.current then
			setHidden(not on)
		end
	end

	-- Shows the reveal and yields until it closes (a tap, its timer, or the window closing).
	local function showReveal(entry: any, isAuto: boolean, onStop: (() -> ())?)
		if not openRef.current then
			return
		end
		local closed = false
		revealDone.current = function()
			closed = true
		end
		setReveal({ pet = entry.Kind, pity = entry.Pity, auto = isAuto, onStop = onStop, id = os.clock() })
		local t0 = os.clock()
		while not closed and openRef.current and os.clock() - t0 < 10 do
			task.wait()
		end
		revealDone.current = nil
		if openRef.current then
			setReveal(nil)
		end
	end

	local function call(n: number, free: boolean): any
		local ok, res = pcall(function()
			return Remotes.Function("OpenCrate"):InvokeServer(tier.id, n, free)
		end)
		if not ok or type(res) ~= "table" then
			return { Ok = false, Reason = "Try again" }
		end
		return res
	end

	-- One open: the remote, then the station and the reveal. Returns the answer.
	local function openOnce(isAuto: boolean, free: boolean, onStop: (() -> ())?): any
		local res = call(1, free)
		if not res.Ok then
			return res
		end
		setShown(false)
		playStation(tier.id)
		showReveal(res.List[1], isAuto, onStop)
		return res
	end

	local function openOne()
		if busy or autoRef.current then
			return
		end
		local free = CrateMath.freeCount(save, tier) > 0
		setBusy(true)
		task.spawn(function()
			local res = openOnce(false, free)
			if not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
			if openRef.current then
				setBusy(false)
				setShown(true) -- (the window pops back up for the next open)
			end
		end)
	end

	local function stopAuto()
		local run = autoRef.current
		if run then
			run.on = false
		end
	end
	local function startAuto()
		local why = CrateMath.blocked(saveRef.current, tier, 1, false)
		if why then
			props.push({ kind = "error", text = why })
			return
		end
		if busy or autoRef.current then
			return
		end
		local run = { on = true, count = 0, closed = false }
		autoRef.current = run
		setAutoCount(0)
		setAuto(true)
		task.spawn(function()
			local reason = nil
			while run.on do
				local t0 = os.clock()
				local res = openOnce(true, false, stopAuto)
				if res.Ok then
					run.count += 1
					if openRef.current then
						setAutoCount(run.count)
					end
				end
				if not run.on then
					break -- (Stop, or the window closed)
				end
				task.wait() -- (the save push that came with the answer)
				reason = CrateMath.autoStop(res, saveRef.current, tier)
				if reason then
					break
				end
				local rest = CrateMath.AUTO_GAP - (os.clock() - t0)
				if rest > 0 then
					task.wait(rest)
				end
			end
			run.on = false
			if autoRef.current == run then
				autoRef.current = nil
			end
			if not run.closed and openRef.current then
				setAuto(false)
				setShown(true) -- (Auto ended: the window is back)
			end
			-- (the reason is its own toast: never wrapped inside the keyed "Auto stopped" sentence)
			props.push({ kind = if reason then "error" else "info", text = CrateMath.autoStopText(run.count) })
			if reason then
				props.push({ kind = "error", text = reason })
			end
		end)
	end

	-- Open x10 (DigPower's): one call, all ten or none; the station plays once, then the results.
	local function openTen()
		if busy or autoRef.current then
			return
		end
		setBusy(true)
		task.spawn(function()
			local res = call(CrateConfig.many, false)
			if not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
				if openRef.current then
					setBusy(false)
				end
				return
			end
			setShown(false)
			playStation(tier.id)
			if openRef.current then
				setResults({ list = res.List, id = os.clock() })
				setBusy(false)
				setShown(true)
			else
				local best = PetConfig.byId[res.Best and res.Best.Kind or ""]
				props.push({ kind = "levelUp", text = Loc.t("crates.gotPets", { n = tostring(#res.List), pet = if best then best.name else "?" }) })
			end
		end)
	end

	-- the x1 / Auto reveal (the window hidden behind it)
	if reveal then
		return e(CrateReveal, {
			key = "Reveal" .. string.format("%.3f", reveal.id),
			pet = reveal.pet,
			pity = reveal.pity,
			auto = reveal.auto,
			onStop = reveal.onStop,
			onDone = function()
				if revealDone.current then
					revealDone.current()
				end
			end,
		})
	end

	-- the x10 results: a StudKit ClaimPopup in place of the window (rarest first)
	if results then
		local rows = CrateMath.sorted(results.list)
		local maxRows = if sc.design.Y < 700 then 2 elseif sc.design.Y < 1000 then 3 else 5
		local rewards = {}
		for i, row in rows do
			local d = PetConfig.byId[row.kind]
			if i < maxRows or #rows == maxRows then
				table.insert(rewards, {
					icon = PetArt.image(row.kind),
					text = if row.count > 1 then `{d.name} x{row.count}` else d.name,
					style = CrateMath.RARITY_STYLE[d.rarity] or "white",
				})
			elseif i == maxRows then
				local rest = 0
				for j = i, #rows do
					rest += rows[j].count
				end
				table.insert(rewards, { icon = PetArt.image(row.kind), text = Loc.t("crates.more", { n = tostring(rest) }), style = CrateMath.RARITY_STYLE[d.rarity] or "white" })
			end
		end
		local again = tier.cost * CrateConfig.many
		local function done()
			setResults(nil) -- (the crate window is back)
		end
		return e(ClaimPopup, {
			key = "Results" .. string.format("%d", math.floor(results.id * 1000)),
			title = `{tier.name} x{#results.list}`,
			icon = "chest",
			headerVariant = tier.hue,
			rewards = rewards,
			width = 760,
			primary = { text = "OK", onActivated = done },
			premium = {
				text = `Again x{CrateConfig.many}`,
				price = { amount = again, currency = Game.currency.icon },
				variant = "currency", -- (gold: a soft-currency buy, not the purple Robux premium)
				disabled = CrateMath.blocked(save, tier, CrateConfig.many, false) ~= nil,
				onActivated = function()
					setResults(nil)
					openTen()
				end,
			},
			onClose = done,
		})
	end

	-- the window goes while its station plays; it stays mounted (Auto and the flow live on)
	if hidden then
		return nil
	end

	local storage = PetMath.storage(save)
	local owned = #save.Pets.List
	local room = math.max(0, storage - owned)
	local storageFull = room <= 0
	local cur = tonumber(save[Game.currency.key]) or 0
	local free = CrateMath.freeCount(save, tier)
	local afford1 = free > 0 or cur >= tier.cost
	local afford10 = cur >= tier.cost * CrateConfig.many
	local line = if auto
		then { text = Loc.t("crates.autoOpened", { n = tostring(autoCount) }), style = "lime" }
		elseif storageFull then { text = "Pet storage full!", style = "error" }
		elseif free == 1 then { text = "1 free crate to open!", style = "lime" }
		elseif free > 1 then { text = Loc.t("crates.freeMany", { n = tostring(free) }), style = "lime" }
		else nil

	local tilesH = TILE + 34
	local want = Vector2.new(if sc.touch then 880 else 1000, 520)
	local fit = MenuLayout.windowSize(theme.layout.window or theme.layout, want, sc.device, sc.design)
	local size = Vector2.new(fit.X, math.min(fit.Y, sc.design.Y - tilesH - 110))
	local regions = MenuLayout.windowRegions(size, theme.preset.window, { frame = "panel", line = line ~= nil })
	local main = regions.main
	local costH = if sc.touch then 64 else 74
	local barH = 52
	local gap = 12
	local oddsH = math.max(120, main.h - costH - barH - 2 * gap)
	local cardH = math.floor(oddsH / 1.34)
	local cardW = math.min(math.floor(cardH * 0.82), math.floor((main.w - 4 * 14) / 5.4))

	local entries = {}
	for _, o in CrateMath.odds(tier) do
		table.insert(entries, { name = o.name, rarity = o.rarity, chance = o.chance, image = PetArt.image(o.pet) })
	end
	local left = CrateMath.pityLeft(save, tier)
	local top = CrateMath.topRarity(tier)

	local function blockedTap(n: number)
		if auto then
			props.push({ kind = "info", text = "Stop Auto first" })
		elseif busy then
			return
		elseif room < n then
			promptPass(props, "PetStorage", PetMath.roomText(save, n), save)()
		elseif cur < tier.cost * n then
			props.topUp(tier.cost * n - cur) -- (window prop) the cheapest pack that covers it; the player opens after
		end
	end
	local function tile(letter: string, label: string, n: number, variant: string, x: number, can: boolean, run: () -> ())
		local fits = n <= room
		return e(KeyTile, {
			letter = letter,
			label = label,
			keyCode = Enum.KeyCode[letter],
			icon = "chest",
			variant = variant,
			disabled = auto or busy or not can or not fits,
			size = TILE,
			Position = UDim2.fromOffset(x, 0),
			onActivated = function()
				if auto or busy then
					return
				elseif not fits or not can then
					blockedTap(n)
				else
					run()
				end
			end,
			onDisabledActivated = function()
				blockedTap(n)
			end,
		})
	end
	local autoTile = e(KeyTile, {
		letter = "T",
		label = if auto then "Auto: ON" else "Auto",
		keyCode = Enum.KeyCode.T,
		icon = "boost",
		variant = "purple",
		selected = auto,
		disabled = not auto and (busy or cur < tier.cost or storageFull),
		size = TILE,
		Position = UDim2.fromOffset(2 * (TILE + TILE_GAP), 0),
		onActivated = function()
			if auto then
				stopAuto()
			else
				startAuto()
			end
		end,
		onDisabledActivated = function()
			blockedTap(1)
		end,
	})

	local chipH = math.floor(costH * 0.8)
	local tilesW = 3 * TILE + 2 * TILE_GAP
	local centreY = math.floor(sc.design.Y * ((theme.layout.window or {}).centerY or 0.48))
	return e(Window, {
		title = tier.name,
		icon = "chest",
		headerVariant = tier.hue,
		size = size,
		frame = "panel", -- (met in the world: no window frame)
		line = line,
		Position = UDim2.fromOffset(math.floor(sc.design.X / 2), centreY - math.floor(tilesH / 2)),
		onClose = props.onClose,
		chips = {
			{ icon = Game.currency.icon, text = Format.short(cur), style = "gold", onPlus = function()
				props.open("shop", "packs")
			end },
		},
		overlay = {
			Keys = e("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 1, 22),
				Size = UDim2.fromOffset(tilesW, tilesH),
				BackgroundTransparency = 1,
			}, {
				One = tile("E", if free > 0 then "Open Free" else "Open x1", 1, "info", 0, afford1, openOne),
				Ten = tile("R", `Open x{CrateConfig.many}`, CrateConfig.many, "orange", TILE + TILE_GAP, afford10, openTen),
				Auto = autoTile,
			}),
		},
	}, {
		Storage = e(StatChip, {
			icon = "pets",
			text = `{owned}/{storage}`,
			warn = storageFull,
			size = chipH,
			tooltip = "Pet storage",
			onPlus = promptPass(props, "PetStorage", "You have +50 Pet Storage", save),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 1, -math.floor(costH / 2)),
			ZIndex = 5,
		}),
		Odds = e(OddsRow, {
			entries = entries,
			cardSize = Vector2.new(cardW, cardH),
			gap = 14,
			Size = UDim2.new(1, 0, 0, oddsH),
		}),
		Pity = e(ProgressBar, {
			current = math.max(0, tier.pity - left),
			max = tier.pity,
			label = CrateMath.pityText(save, tier),
			icon = "star",
			variant = if top == "Mythic" then "pink" elseif top == "Legendary" then "currency" else "purple",
			height = barH,
			Size = UDim2.new(0.8, 0, 0, barH),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, oddsH + gap),
		}),
		Cost = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, costH),
			BackgroundTransparency = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 16),
			}),
			Icon = e(Icon, { image = Game.currency.icon, size = costH, LayoutOrder = 1 }),
			Amount = e(StrokedText, {
				Text = Format.commas(tier.cost),
				TextSize = if sc.touch then 56 else 64,
				style = if cur >= tier.cost then "gold" else "error",
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
			}),
		}),
	})
end

-- A new tier (walking from one pad straight onto the next) is a fresh window.
return function(props: any)
	local merged = table.clone(props)
	merged.key = "Crate" .. tostring(props.arg or "")
	return e(CrateWindow, merged)
end
