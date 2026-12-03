--[[
	The wheel window (manifest `windows.spin`; the core mounts it). Ported from HarvestHex
	UI/SpinWindow. Props: { onClose, open, push, save, settings, arg }. Rules: SpinMath (the same
	the server runs); layout: SpinLayout.

	StudKit only: a Window ("M"), side by side:
	  left   the StudKit SpinWheel. EVERY slice shows its REAL chance (paid random items show odds):
	         on a big screen the kit's default labels (name, art, %); where those fall under the
	         text floor (the phone) the slices show only their art and a floor-sized %, and the
	         names sit in the legend. The server rolls (SpinNow answers the slice); the wheel
	         eases onto it, then the prize toasts.
	  right  the legend (every prize: art, name, chance), the free spin's real countdown or "Free
	         spin ready!", the Spin (n) button (the free one plus your banked spins), and the packs
	         (1 / 3 / 10 Spins, cheaper per spin as they grow; the last BEST VALUE) shown only
	         where Roblox's policy allows paid random items (the PaidRandomOk attribute; the server
	         checks again). SOON live while a pack can't sell (no Roblox id, or the store
	         off sale: StoreMath.live); TEST in Studio.
	No hotkeys.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local SpinWheel = require(StudKit.Components.SpinWheel)
local Button = require(StudKit.Components.Button)
local Countdown = require(StudKit.Components.Countdown)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Panel = require(StudKit.Primitives.Panel)
local Icon = require(StudKit.Primitives.Icon)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local Format = require(StudKit.Core.Format)
local StoreMath = require(Shared.Core.StoreMath)
local SpinMath = require(Shared.Features.spin.SpinMath)
local SpinConfig = require(Shared.Features.spin.SpinConfig)
local SpinLayout = require(Shared.Features.spin.SpinLayout)

local e = React.createElement
local RESULT_SECONDS = 4

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.time()
end

-- the packs as the window shows them: { key, name, price, spins, soon, test, best }
local function packRows(): { any }
	local studio = RunService:IsStudio()
	local out = {}
	for _, p in SpinConfig.packs do
		local item = StoreMath.get(p.key)
		if item then
			table.insert(out, {
				key = p.key,
				name = item.name,
				price = item.price,
				spins = p.spins,
				soon = StoreMath.soon(item, studio),
				test = StoreMath.test(item, studio),
				best = p.best == true,
			})
		end
	end
	return out
end

local function Legend(props: any)
	local L = props.layout
	local cols = L.cols
	local cellW = math.floor((L.colW - 16 - 8 * (cols - 1)) / cols)
	local children: any = {}
	for i, o in props.odds do
		local seg = SpinConfig.segments[i]
		local col, row = (i - 1) % cols, (i - 1) // cols
		children["P" .. i] = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(8 + col * (cellW + 8), 8 + row * (L.rowH + 4)),
			Size = UDim2.fromOffset(cellW, L.rowH),
			ZIndex = 3,
		}, {
			Art = e(Icon, {
				image = seg.icon,
				size = L.iconSize,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				ZIndex = 3,
			}),
			Name = e(StrokedText, {
				Text = o.name,
				TextSize = L.textSize,
				style = if seg.rare then "gold" else "white",
				TextXAlignment = Enum.TextXAlignment.Left,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, L.iconSize + 6, 0.5, 0),
				Size = UDim2.fromOffset(cellW - L.iconSize - 6 - L.pctW - 4, L.rowH),
				fit = true,
				ZIndex = 3,
			}),
			Pct = e(StrokedText, {
				Text = o.pct,
				TextSize = L.textSize,
				style = "lime",
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(L.pctW, L.rowH),
				ZIndex = 3,
			}),
		})
	end
	return e(Panel, {
		color = Color3.fromRGB(13, 16, 50),
		transparency = 0.15,
		radius = 12,
		Position = props.Position,
		Size = UDim2.fromOffset(L.colW, L.legendH),
		ZIndex = 2,
	}, children)
end

-- re-renders when the policy attribute arrives
local function usePaidRandom(): boolean
	local player = Players.LocalPlayer
	local v, setV = React.useState(player:GetAttribute("PaidRandomOk") == true)
	React.useEffect(function()
		local conn = player:GetAttributeChangedSignal("PaidRandomOk"):Connect(function()
			setV(player:GetAttribute("PaidRandomOk") == true)
		end)
		return function()
			conn:Disconnect()
		end
	end, {})
	return v
end

return function(props: any)
	local save = props.save or {}
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local paidOk = usePaidRandom()
	local spinning, setSpinning = React.useState(false)
	local spin, setSpin = React.useState({ key = 0, target = nil :: number?, lines = {} :: { string }, name = nil :: string?, rare = false })
	local result, setResult = React.useState(nil :: string?)
	local tick, setTick = React.useState(0)
	local _ = tick

	local now = serverNow()
	local free, left, banked = SpinMath.status(save.Spin, now)
	local ready = banked + (if free then 1 else 0)
	local odds = SpinMath.odds()
	local floorText = MenuLayout.minText(sc.scale)
	local packs = packRows()
	local prices = {}
	for i, p in packs do
		prices[i] = p.price
	end

	local size = MenuLayout.windowRect(theme.layout, "M", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, {}).main
	local L = SpinLayout.layout(main.w, main.h, floorText, prices)
	local S0, labels, compact, textSize = L.size, L.labels, L.compact, L.textSize
	local segments = {}
	for i, seg in SpinConfig.segments do
		segments[i] = {
			name = if compact then "" else seg.name,
			percent = odds[i].odds * 100,
			image = seg.icon,
			variant = seg.variant,
		}
	end

	local function doSpin()
		if spinning then
			return
		end
		setSpinning(true)
		setResult(nil)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Function("SpinNow"):InvokeServer()
			end)
			if ok and type(res) == "table" and res.Ok and type(res.Index) == "number" and SpinConfig.segments[res.Index] then
				setSpin(function(old)
					return { key = old.key + 1, target = res.Index, lines = res.Lines or {}, name = res.Name, rare = res.Rare == true }
				end)
			else
				setSpinning(false)
				props.push({ kind = "error", text = if ok and type(res) == "table" and res.Reason then res.Reason else "Try again" })
			end
		end)
	end
	local function onDone()
		setSpinning(false)
		setResult(spin.name)
		for _, line in spin.lines do
			props.push({ kind = if spin.rare then "levelUp" else "success", text = line, icon = "spin" })
		end
		task.delay(RESULT_SECONDS, function()
			setResult(function(r)
				return if r == spin.name then nil else r
			end)
		end)
	end
	local function buy(key: string)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Function("StorePrompt"):InvokeServer(key)
			end)
			if ok and type(res) == "table" and not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end

	local GAP = SpinLayout.GAP
	local colX, colW, lineH, buttonH = L.colX, L.colW, L.lineH, L.buttonH
	local showPacks = paidOk and #packs > 0
	local colH = L.legendH + GAP + lineH + GAP + buttonH + (if showPacks then GAP + buttonH else 0)
	local y = math.max(0, math.floor((main.h - colH) / 2))

	local column: any = {}
	column.Legend = e(Legend, { odds = odds, layout = L, Position = UDim2.fromOffset(colX, y) })
	y += L.legendH + GAP
	if result then
		column.Status = e(StrokedText, {
			Text = Loc.t("spin.won", { result }),
			TextSize = textSize,
			style = "gold",
			Position = UDim2.fromOffset(colX, y),
			Size = UDim2.fromOffset(colW, lineH),
			fit = true,
		})
	elseif free then
		column.Status = e(StrokedText, {
			Text = "Free spin ready!",
			TextSize = textSize,
			style = "lime",
			Position = UDim2.fromOffset(colX, y),
			Size = UDim2.fromOffset(colW, lineH),
			fit = true,
		})
	else
		column.Status = e(Countdown, {
			endsAt = now + left,
			format = function(seconds: number): string
				return Loc.t("spin.freeIn", { Format.clock(seconds) }) -- (one sentence, not prefix .. time)
			end,
			style = "gold",
			TextSize = textSize,
			now = serverNow,
			Position = UDim2.fromOffset(colX, y),
			Size = UDim2.fromOffset(colW, lineH),
			onDone = function()
				setTick(function(n)
					return n + 1
				end)
			end,
		})
	end
	y += lineH + GAP
	column.Spin = e(Button, {
		text = if ready > 0 then Loc.t("spin.button", { tostring(ready) }) else "Spin",
		variant = "cta",
		size = "md",
		fitText = true,
		disabled = spinning or ready <= 0,
		onActivated = doSpin,
		onDisabledActivated = function()
			if not spinning then
				props.push({ kind = "info", text = `No spins yet: a free one comes every {SpinConfig.freeEvery // 60} minutes` })
			end
		end,
		Position = UDim2.fromOffset(colX, y),
		Size = UDim2.fromOffset(colW, buttonH),
	})
	y += buttonH + GAP
	if showPacks then
		local lad = L.ladder
		local n = #packs
		local bw = math.floor((colW - (n - 1) * lad.gap) / n)
		local climb = { "info", "premium", "rainbow" }
		for i, row in packs do
			local tag = nil
			if row.soon then
				tag = { text = "SOON", style = "hype", rotation = 12, TextSize = lad.captionTs }
			elseif row.best then
				tag = { text = "BEST VALUE", style = "best", rotation = -6, TextSize = lad.captionTs, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0) }
			elseif row.test then
				tag = { text = "TEST", style = "best", rotation = 12, TextSize = lad.captionTs }
			end
			column["Buy" .. i] = e(Button, {
				variant = if row.best then "rainbow" else climb[math.min(i, #climb)],
				size = "sm",
				textSize = lad.ts,
				price = { amount = row.price, currency = "robux" },
				caption = { text = row.name, style = "gold", TextSize = lad.captionTs },
				tag = tag,
				disabled = row.soon or spinning,
				onDisabledActivated = function()
					if row.soon then
						props.push({ kind = "info", text = "Coming soon" })
					end
				end,
				onActivated = function()
					buy(row.key)
				end,
				Position = UDim2.fromOffset(colX + (i - 1) * (bw + lad.gap), y),
				Size = UDim2.fromOffset(bw, lad.h),
				ZIndex = 2,
			})
		end
	end

	column.Wheel = e(SpinWheel, {
		segments = segments,
		target = spin.target,
		spinKey = if spin.key > 0 then spin.key else nil,
		duration = SpinConfig.spinSeconds,
		onDone = onDone,
		labels = labels,
		size = S0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, math.floor(S0 * 0.045) + 2, 0.5, math.floor(S0 * 0.02)),
	})

	return e(Window, {
		title = "Spin the Wheel",
		icon = "spin",
		headerVariant = "orange",
		size = "M",
		onClose = props.onClose,
		chips = { { icon = "spin", text = Loc.t("spin.banked", { tostring(banked) }), style = "gold" } },
	}, column)
end
