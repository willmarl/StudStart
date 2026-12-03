--[[
	The Starter Pack's window (ported from HarvestHex's StarterOffer pop-up): opened once by the
	server's offer (client/StarterClient) and by anything that calls App.open("starterpack").
	Props (docs/CONTRACT.md): { onClose, open, push, save, settings, arg }.

	An M window, every number real:
	  left   the pack's art over a sunburst, "Nx VALUE" (only when the true worth is at least 3x
	         the price: StarterMath.times)
	  right  what's inside, one row each (the reward's icon and line), and "Worth separately" =
	         the currency lines at the Shop's best pack rate (StarterMath.worth), when there is one
	  footer "Not now" and Buy (premium, R$ price; while a live server can't sell it, StoreMath.live:
	         id 0 or the store off sale, TEST in Studio and SOON live)
	Bought already: Buy says "Owned" and stays off. No hotkeys, no emoji; text never under
	MenuLayout.minText on a phone.
]]

local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ActionBar = require(StudKit.Components.ActionBar)
local PriceChip = require(StudKit.Components.PriceChip)
local Badge = require(StudKit.Components.Badge)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Icon = require(StudKit.Primitives.Icon)
local Sunburst = require(StudKit.Primitives.Sunburst)
local Panel = require(StudKit.Primitives.Panel)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Remotes = require(Shared.Core.Remotes)
local RewardMath = require(Shared.Core.RewardMath)
local StoreMath = require(Shared.Core.StoreMath)
local Game = require(Shared.Config.Game)
local StarterMath = require(Shared.Features.starterpack.StarterMath)

local e = React.createElement
local Config = StarterMath.Config

local function art(r: any): string
	if r.kind == "currency" then
		return Game.currency.icon
	elseif r.kind == "boost" then
		return "x2"
	elseif type(r.icon) == "string" then
		return r.icon
	end
	return "gift"
end

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local busy, setBusy = React.useState(false)
	local save = props.save
	local bought = save and save.Starter and save.Starter.Bought == true
	local item = StoreMath.get(Config.key)
	local studio = RunService:IsStudio()
	local isSoon = StoreMath.soon(item, studio)
	local isTest = StoreMath.test(item, studio)
	local floorText = if sc.touch then MenuLayout.minText(sc.scale) else 0
	local ts = math.max(28, floorText)
	local worth = StarterMath.worth()
	local times = StarterMath.times()
	local lines = RewardMath.lines(Config.contents)

	local actions = {
		{ text = "Not now", variant = "neutral", onActivated = props.onClose },
		{
			text = if bought then "Owned" else "Buy",
			variant = "premium",
			price = if bought then nil else { amount = Config.price, currency = "robux" },
			tag = if bought then nil elseif isSoon then { text = "SOON", style = "hype", rotation = 12 } elseif isTest then { text = "TEST", style = "best", rotation = 12 } else nil,
			disabled = busy or isSoon or bought,
			onDisabledActivated = function()
				props.push({ kind = "info", text = if bought then "Already yours" elseif isSoon then "Coming soon" else "One moment" })
			end,
			onActivated = function()
				setBusy(true)
				task.spawn(function()
					local ok, res = pcall(function()
						return Remotes.Function("StorePrompt"):InvokeServer(Config.key)
					end)
					if not ok or type(res) ~= "table" then
						props.push({ kind = "error", text = "Try again" })
					elseif not res.Ok then
						props.push({ kind = "error", text = res.Reason or "Try again" })
					elseif res.Simulated then
						props.onClose() -- (a Studio test purchase: the toast says what it gave)
					end
					setBusy(false)
				end)
			end,
		},
	}
	local bar = { size = "md", gap = 16, actions = actions }
	local footerH = MenuLayout.actionBarHeight(bar)
	local size = MenuLayout.windowRect(theme.layout, "M", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, { footerHeight = footerH }).main

	local bodyH = main.h
	local leftW = math.floor(main.w * 0.38)
	local rightX = leftW + 16
	local rightW = main.w - rightX
	local rowsN = #lines + (if worth > 0 then 1 else 0)
	local rowH = math.min(math.floor(bodyH / (rowsN + 0.4)), ts + 24)
	local rowTs = math.max(floorText, math.min(ts, rowH - 10))
	local artSize = math.max(40, math.min(leftW - 20, bodyH - 40))

	local right: any = {}
	for i, line in lines do
		right["L" .. i] = e("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, (i - 1) * rowH), Size = UDim2.fromOffset(rightW, rowH) }, {
			Art = e(Icon, { image = art(Config.contents[i]), size = rowH - 6, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) }),
			Text = e(StrokedText, {
				Text = line,
				TextSize = rowTs,
				TextXAlignment = Enum.TextXAlignment.Left,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, rowH + 4, 0.5, 0),
				Size = UDim2.fromOffset(rightW - rowH - 4, rowH),
				fit = true,
			}),
		})
	end
	if worth > 0 then
		right.Worth = e(Panel, { color = Color3.fromRGB(13, 16, 50), transparency = 0.2, radius = 10, Position = UDim2.fromOffset(0, #lines * rowH + 6), Size = UDim2.fromOffset(rightW, rowH) }, {
			Text = e(StrokedText, { Text = "Worth separately", TextSize = rowTs, style = "gold", TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(1, -130, 1, 0), fit = true, ZIndex = 3 }),
			Price = e(PriceChip, { amount = worth, TextSize = rowTs, style = "gold", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), ZIndex = 3 }),
		})
	end

	return e(Window, {
		title = Config.name,
		icon = Config.icon,
		headerVariant = "gold",
		size = "M",
		onClose = props.onClose,
		footer = e(ActionBar, bar),
		footerHeight = footerH,
	}, {
		Left = e("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(leftW, bodyH) }, {
			Rays = e(Sunburst, { Size = UDim2.fromOffset(artSize * 1.6, artSize * 1.6), Position = UDim2.new(0.5, 0, 0.5, 0), transparency = 0.7, spin = true }),
			Art = e(Icon, { image = Config.icon, size = artSize, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 }),
			Times = if times >= 3
				then e(Badge, { text = `{times}x VALUE`, style = "best", rotation = -10, TextSize = math.max(40, floorText), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -40), ZIndex = 4 })
				else nil,
		}),
		Right = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(rightX, math.max(0, math.floor((bodyH - rowsN * rowH - 6) / 2))),
			Size = UDim2.fromOffset(rightW, rowsN * rowH + 6),
		}, right),
	})
end
