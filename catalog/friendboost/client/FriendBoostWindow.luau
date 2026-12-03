--[[
	The friend boost's window (manifest `windows.friendboost`): what playing with friends gives and
	a way to bring them. Props: { onClose, open, push, save, settings, arg }.
	  the bonus now ("+20%" on a big card, how many friends are here), the rule in one line
	  ("+10% {currency} per friend here, up to 5"), and Invite Friends (SocialService's invite
	  prompt; pcall: a player who can't send invites gets a toast).
	A Window ("S"), StudKit only, no hotkeys.
]]

local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ItemCard = require(StudKit.Components.ItemCard)
local ActionBar = require(StudKit.Components.ActionBar)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Game = require(Shared.Config.Game)
local Loc = require(Shared.Core.Loc)
local FriendMath = require(Shared.Features.friendboost.FriendMath)

local e = React.createElement

local function useFriends(): number
	local player = Players.LocalPlayer
	local n, setN = React.useState(FriendMath.count(player:GetAttribute(FriendMath.ATTR)))
	React.useEffect(function()
		local conn = player:GetAttributeChangedSignal(FriendMath.ATTR):Connect(function()
			setN(FriendMath.count(player:GetAttribute(FriendMath.ATTR)))
		end)
		return function()
			conn:Disconnect()
		end
	end, {})
	return n
end

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local friends = useFriends()
	local busy, setBusy = React.useState(false)

	local function invite()
		if busy then
			return
		end
		setBusy(true)
		task.spawn(function()
			local player = Players.LocalPlayer
			local okCan, can = pcall(function()
				return SocialService:CanSendGameInviteAsync(player)
			end)
			if okCan and can then
				pcall(function()
					SocialService:PromptGameInvite(player)
				end)
			else
				props.push({ kind = "info", text = "Invites aren't available right now" })
			end
			setBusy(false)
		end)
	end

	local barProps: any = {
		actions = { { text = "Invite Friends", variant = "success", icon = "friends", disabled = busy, onActivated = invite } },
	}
	local size = MenuLayout.windowRect(theme.layout, "S", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, { footerHeight = MenuLayout.actionBarHeight(barProps) }).main
	local minText = if sc.touch then MenuLayout.minText(sc.scale) else 0
	local textSize = math.max(30, minText)
	local cardW = math.floor(main.w * 0.42)
	local rightX = cardW + 16
	local rightW = main.w - rightX
	local maxPct = FriendMath.percent(FriendMath.MAX)

	return e(Window, {
		title = "Friend Boost",
		icon = "friends",
		headerVariant = "green",
		size = "S",
		onClose = props.onClose,
		footer = e(ActionBar, barProps),
	}, {
		Card = e(ItemCard, {
			name = FriendMath.percent(friends),
			sub = Loc.t("friendboost.bonus", { currency = Game.currency.name }),
			image = "friends",
			rarity = if friends > 0 then "Legendary" else "Common",
			background = "sunburst",
			minText = if minText > 0 then minText else nil,
			size = Vector2.new(cardW, main.h),
			Position = UDim2.fromOffset(0, 0),
			ZIndex = 2,
		}),
		Here = e(StrokedText, {
			Text = if friends == 1 then "1 friend here" else Loc.t("friendboost.here", { tostring(friends) }),
			TextSize = textSize + 6,
			style = if friends > 0 then "lime" else "white",
			fit = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(rightX, math.floor(main.h * 0.12)),
			Size = UDim2.fromOffset(rightW, textSize + 14),
		}),
		Rule = e(StrokedText, {
			Text = `{FriendMath.percent(1)} per friend, up to {maxPct}`,
			TextSize = textSize,
			style = "gold",
			fit = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(rightX, math.floor(main.h * 0.12) + textSize + 24),
			Size = UDim2.fromOffset(rightW, textSize + 10),
		}),
		Play = e(StrokedText, {
			Text = "Play together for more!",
			TextSize = textSize,
			style = "white",
			fit = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(rightX, math.floor(main.h * 0.12) + 2 * textSize + 44),
			Size = UDim2.fromOffset(rightW, textSize + 10),
		}),
	})
end
