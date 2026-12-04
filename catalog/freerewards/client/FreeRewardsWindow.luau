--[[
	The "Free Rewards" window (manifest `windows.freerewards`; StudKit MENUS M11 "Free reward with
	tasks"). Ported from HarvestHex UI/CommunityWindow. It opens from the station's plate in the world
	(client/FreeRewardsClient; no HUD entry). Props: { onClose, open, push, save, settings, arg }.
	  left    the reward card (ItemCard on a sunburst, "FREE!"): what it pays, dark once claimed
	  right   "Complete:" and two task rows; the whole row is the tap target (the 36 px floor):
	            Like the Game!   only an ask: its button thanks you, NO reward, gates nothing
	            Join the Group!  GroupService:PromptJoinAsync (pcall); done when this client's
	                             Player:IsInGroupAsync says so, or Studio's simulation (GroupSim)
	  footer  Claim (an ActionBar under the task column), lit once the Join task is done; the
	          SERVER checks the membership again. A dark Claim still answers a click: it opens the
	          join prompt (the way out). Claimed: a disabled "Claimed" stays.
	No hotkeys, no paragraphs, StudKit only.
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ItemCard = require(StudKit.Components.ItemCard)
local ListRow = require(StudKit.Components.ListRow)
local ActionBar = require(StudKit.Components.ActionBar)
local SectionLabel = require(StudKit.Components.SectionLabel)
local Pressable = require(StudKit.Primitives.Pressable)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local RewardMath = require(Shared.Core.RewardMath)
local Game = require(Shared.Config.Game)
local Config = require(Shared.Features.freerewards.FreeRewardsConfig)
local FreeRewardsMath = require(Shared.Features.freerewards.FreeRewardsMath)
local FreeRewardsState = require(script.Parent.FreeRewardsState)

local e = React.createElement
local T = Config.text
local STUDIO = RunService:IsStudio()
local GAP = 16
local LABEL_H = 50
local liked = false -- (this client session: the Like row stays thanked; nothing is saved or paid)

local function hasGroup(): boolean
	return type(Config.groupId) == "number" and Config.groupId > 0
end

-- this client's view of the membership (the server checks again on claim)
local function memberNow(): boolean
	local player = Players.LocalPlayer
	local sim = player:GetAttribute("GroupSim")
	if STUDIO and type(sim) == "boolean" then
		return sim
	end
	if not hasGroup() then
		return false
	end
	local ok, member = pcall(function()
		return player:IsInGroupAsync(Config.groupId)
	end)
	return ok and member == true
end

local function TaskRow(props: any)
	local pressable = props.action ~= nil and not props.action.disabled
	return e(Pressable, {
		onActivated = if pressable then props.action.onActivated else nil,
		disabled = not pressable,
		sound = pressable,
		raiseOnHover = false,
		Size = UDim2.fromOffset(props.size.X, props.size.Y),
		Position = props.Position,
		ZIndex = 2,
		render = function()
			return e(ListRow, {
				tone = if props.done then "green" else "grey",
				icon = props.icon,
				title = props.title,
				sub = props.sub,
				status = props.status,
				statusStyle = props.statusStyle,
				action = props.action,
				Size = UDim2.fromOffset(props.size.X, props.size.Y),
			})
		end,
	})
end

return function(props: any)
	local save = props.save or {}
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local member, setMember = React.useState(false)
	local likedNow, setLiked = React.useState(liked)
	local busy, setBusy = React.useState(false)
	local claimedNow, setClaimed = React.useState(false)
	local claimed = claimedNow or (save.FreeRewards and save.FreeRewards.Claimed == true)

	-- the plate watcher (client/FreeRewardsClient) closes this window on stepping off only while
	-- it's this one
	React.useEffect(function()
		FreeRewardsState.open = true
		return function()
			FreeRewardsState.open = false
		end
	end, {})
	React.useEffect(function()
		local alive = true
		local function refresh()
			task.spawn(function()
				local m = memberNow()
				if alive then
					setMember(m)
				end
			end)
		end
		refresh()
		local conn = Players.LocalPlayer:GetAttributeChangedSignal("GroupSim"):Connect(refresh)
		return function()
			alive = false
			conn:Disconnect()
		end
	end, {})

	local can, why = FreeRewardsMath.canClaim(if claimed then { Claimed = true } else nil, member, Config.groupId, STUDIO)
	local soon = not hasGroup() and not STUDIO

	local function join()
		if busy or soon then
			return
		end
		setBusy(true)
		task.spawn(function()
			local ok, result = pcall(function()
				return GroupService:PromptJoinAsync(Config.groupId)
			end)
			setBusy(false)
			if not ok then
				props.push({ kind = "info", text = Loc.t("freerewards.joinGroup", { group = Config.groupName }) })
			elseif result == Enum.GroupMembershipStatus.Joined or result == Enum.GroupMembershipStatus.AlreadyMember then
				setMember(true)
				props.push({ kind = "success", text = "Welcome! Claim your reward", icon = "friends" })
			elseif result == Enum.GroupMembershipStatus.JoinRequestPending then
				props.push({ kind = "info", text = "Join request sent!" })
			else
				setMember(memberNow())
			end
		end)
	end

	local function claim()
		if busy or not can then
			return
		end
		setBusy(true)
		task.spawn(function()
			local ok, r = pcall(function()
				return Remotes.Function("FreeRewardsClaim"):InvokeServer()
			end)
			setBusy(false)
			if ok and type(r) == "table" and r.Ok then
				setClaimed(true)
				props.push({ kind = "success", text = table.concat(r.Lines or {}, ", "), icon = "gift" })
			else
				if ok and type(r) == "table" and (r.Code == "join" or r.Code == "soon") then
					setMember(false)
				elseif ok and type(r) == "table" and r.Code == "claimed" then
					setClaimed(true)
				end
				props.push({ kind = "error", text = if ok and type(r) == "table" and r.Reason then r.Reason else "Try again" })
			end
		end)
	end

	-- the reward card: the headline reward big, the rest under it
	local head = Config.reward[1]
	local rest = {}
	for i = 2, #Config.reward do
		table.insert(rest, RewardMath.text(Config.reward[i]))
	end

	local action = {
		text = if claimed then "Claimed" else "Claim",
		variant = "success",
		icon = if claimed then "check" else "gift",
		disabled = not can or busy,
		reason = if claimed then nil elseif why == "Coming soon" then "COMING SOON" elseif not can then "JOIN THE GROUP FIRST" else nil,
		onActivated = claim,
		onDisabledActivated = if not claimed and why == "Join the group first" then join else nil,
	}
	local barProps: any = { actions = { action } }
	local size = MenuLayout.windowRect(theme.layout, "S", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, { footerHeight = MenuLayout.actionBarHeight(barProps) }).main
	local heroW = math.floor(main.w * 0.39)
	local rightX = heroW + GAP
	local rightW = main.w - rightX
	local tap = if sc.touch then MenuLayout.minTap(sc.scale) else 0
	local rowH = math.clamp(math.floor((main.h - LABEL_H - 2 * 12) / 2), math.max(75, tap), 150)
	local heroH = math.min(main.h, LABEL_H + 12 + 2 * rowH + 12)
	barProps.columns = { { x = rightX, w = rightW } }
	local minText = if sc.touch then MenuLayout.minText(sc.scale) else 0
	local headSize = math.max(40, minText)

	local body = {
		Reward = e(ItemCard, {
			name = if head then RewardMath.text(head) else "",
			sub = if #rest > 0 then table.concat(rest, ", ") else nil,
			image = if head and head.kind == "currency" then Game.currency.icon else "gift",
			rarity = "Legendary",
			background = "sunburst",
			badge = if claimed then nil else { text = "FREE!" },
			state = if claimed then "claimed" else "normal",
			minText = if minText > 0 then minText else nil,
			size = Vector2.new(heroW, heroH),
			Position = UDim2.fromOffset(0, 0),
			ZIndex = 2,
		}),
		Headline = e(StrokedText, {
			Text = if claimed then "CLAIMED" else T.headline,
			TextSize = headSize,
			style = if claimed then "white" else "lime",
			fit = true,
			Size = UDim2.fromOffset(heroW - 24, headSize + 8),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(heroW / 2, 14),
			ZIndex = 6,
		}),
		Complete = e(SectionLabel, { text = T.complete, gap = 0, width = rightW, Position = UDim2.fromOffset(rightX, 0) }),
		Like = e(TaskRow, {
			icon = "heart",
			title = T.like.title,
			sub = if likedNow then nil else T.like.sub,
			status = if likedNow then T.like.done else nil,
			done = likedNow,
			action = if likedNow
				then { text = T.like.done, variant = "success", disabled = true }
				else { text = T.like.button, variant = "info", onActivated = function()
					liked = true
					setLiked(true)
					props.push({ kind = "success", text = "Thank you! Tap the thumbs up on the game page", icon = "heart" })
				end },
			size = Vector2.new(rightW, rowH),
			Position = UDim2.fromOffset(rightX, LABEL_H + 12),
		}),
		Join = e(TaskRow, {
			icon = "friends",
			title = T.join.title,
			sub = if soon or member then nil else Config.groupName,
			status = if soon then T.join.soon elseif member then T.join.done else nil,
			statusStyle = if soon then "pink" else nil,
			done = member,
			action = if soon then nil
				elseif member then { text = T.join.done, variant = "success", disabled = true }
				else { text = T.join.button, variant = "info", disabled = busy, onActivated = join },
			size = Vector2.new(rightW, rowH),
			Position = UDim2.fromOffset(rightX, LABEL_H + 12 + rowH + 12),
		}),
	}
	return e(Window, {
		title = T.title,
		icon = "gift",
		headerVariant = "cyan",
		size = "S",
		onClose = props.onClose,
		footer = e(ActionBar, barProps),
	}, body)
end
