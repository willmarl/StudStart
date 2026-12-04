--[[
	The Mini Games window (manifest `windows.minigames`; ported from DigPower's UI/Minigames). The
	core mounts it while it's open (one window at a time); the arcade pad in the AFK Pit opens it
	(client/MinigamesClient), and its red X closes it. Every name, line and colour it shows that
	belongs to the theme comes from shared/MinigameSkin (the title, the subtitle, each game's
	name, blurb, card colour and controls line, the header's icon and variant, the dark body);
	the generic words (Play, Top 10, Game Over, Score, Best) are the window's own.

	  cards    the skin's header and title (today's rewarded runs as a chip), the skin's
	           subtitle, then the three games side by side (a sideways
	           scroll when they don't fit, on small phones): each a still of its own scene
	           (Art.preview), its name, one line, "Best: 290" (MinigameBest<Id>), a yellow Top 10
	           and a green Play
	  play     the game's name in the header (a "Games" button beside it goes back to the cards),
	           a dark body and the play field in a framed panel. On the field: the score and best
	           boxes top-left, hearts top-right (Spike Dash, Gem Catch), the controls line small at
	           the bottom.
	             ready      the scene dimmed, "Tap to start!" and the controls in yellow; the run
	                        starts on the first input (a key, a tap, a drag), which calls
	                        StartMinigame (the server's clock starts with the run's: no
	                        countdown); a Start the server refuses ends the run with its reason
	             playing    the game (client/SpikeDash, DroneFlight, GemCatch: GUI frames moved
	                        every RenderStepped)
	             over       "Game Over", the score and the best, the reward line, Play Again and
	                        Top 10; Space / Enter plays again (after a moment)
	           Touch: a tap jumps / flies up; Spike Dash's Roll and Drone Flight's Dive buttons sit
	           bottom-left; Gem Catch is a drag (a mouse drag works too).
	  Top 10   three tabs (one per game), rows #1 gold, #2 silver, #3 bronze, then white, each
	           with a round headshot, the name and the score, and a pinned "You" row. Its X goes
	           back to where it was opened.

	While a game is on screen client/Input owns Space, WASD, Ctrl, the arrows and the gamepad
	(sunk at a high ContextActionService priority, the PlayerModule's controls off), so your
	character stays in the pit. Released when the game screen goes. Leaving the pit between runs
	closes the window. props.arg = { kind = "play" | "top", id } opens straight on a game (the
	Studio API, client/MinigamesClient).

	Words with a number in them are keyed sentences (shared/Text, Loc.t: "Best: 290", the reward
	line); the reward line's rewards come as a list and are made here (RewardMath.lines).
]]

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Minigames = require(Shared.Features.minigames.MinigameConfig)
local MinigameMath = require(Shared.Features.minigames.MinigameMath)
local Skin = require(Shared.Features.minigames.MinigameSkin)
local Loc = require(Shared.Core.Loc)
local RewardMath = require(Shared.Core.RewardMath)

local Kit = require(script.Parent.Kit)
local Art = require(script.Parent.Art)
local Avatar = require(script.Parent.Avatar)
local Input = require(script.Parent.Input)

local GAMES = {
	SpikeDash = require(script.Parent.SpikeDash),
	DroneFlight = require(script.Parent.DroneFlight),
	GemCatch = require(script.Parent.GemCatch),
}

local e = Kit.e
local React = Kit.React
local player = Players.LocalPlayer

local MinigamesUI = {}
MinigamesUI.Size = Vector2.new(1180, 700)
MinigamesUI.TopSize = Vector2.new(860, 860)

local CARD_MIN = 300 -- a card's narrowest; three narrower than this scroll sideways
local AGAIN_LOCK = 0.8 -- seconds after a game over before Space / Enter plays again

-- the HUD's dark boxes and the Top 10's rows (the skin's look)
local BOX = Skin.color(Skin.look.box)
local INK = Skin.color(Skin.look.ink)
local BODY_PAD = 8 -- their window padding (the dark backdrop reaches out over it)
local BRONZE = { stops = { Color3.fromHex("#FFB27A"), Color3.fromHex("#C8692E") }, stroke = Color3.fromHex("#2A1200") }

-- Are you in the AFK Pit? (the arcade, the window and the server all ask the same area)
local function atPit(): boolean
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and MinigameMath.atPit(root.Position) ~= nil
end
MinigamesUI.atPit = atPit
-- "1,234"
local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function label(props: any)
	return e(Kit.StrokedText, props)
end

-- A game's skin entry (its name, blurb, colour, controls); a stand-in for an id it lacks.
local function skinOf(id: string): any
	return Skin.of(id) or { name = id, blurb = "", color = "#9B9A9B", controls = { keys = "", touch = "" } }
end

local function headshot(userId: number): string
	return if userId > 0 then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150` else ""
end

--------------------------------------------------------------------------------
-- The cards
--------------------------------------------------------------------------------

local function Preview(props: any)
	local ref = React.useRef(nil :: Frame?)
	React.useEffect(function()
		if ref.current then
			Art.preview(props.id, ref.current, Avatar.thumbnail(), props.w, props.h, MinigameMath.game(props.id))
		end
		return nil
	end, { props.id, props.w, props.h } :: { any })
	return e("Frame", {
		ref = ref,
		Size = props.Size,
		Position = props.Position,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
		ZIndex = 2,
	}, {})
end

local function Card(props: any)
	local g = props.game
	local look = skinOf(g.Id)
	local w, h = props.w, props.h
	local pad = 14
	local picH = math.floor(h * 0.4)
	local btnH = 62
	local btnW = math.floor((w - 3 * pad) / 2)
	local y = pad + picH + 8
	return e(Kit.Surface, {
		variant = Skin.color(look.color),
		flat = true,
		size = "md",
		Size = UDim2.fromOffset(w, h),
		LayoutOrder = props.order,
	}, {
		Picture = e("Frame", {
			Position = UDim2.fromOffset(pad, pad),
			Size = UDim2.fromOffset(w - 2 * pad, picH),
			BackgroundTransparency = 1,
		}, {
			Art = e(Preview, { id = g.Id, Size = UDim2.fromScale(1, 1), w = w - 2 * pad, h = picH }),
			Stroke = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8 }, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
				Line = e("UIStroke", { Thickness = 4, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			}),
		}),
		Name = label({
			Text = look.name,
			TextSize = 40,
			fit = true,
			Position = UDim2.fromOffset(pad, y),
			Size = UDim2.fromOffset(w - 2 * pad, 46),
		}),
		Description = label({
			Text = look.blurb,
			TextSize = 24,
			wrap = true,
			fit = true,
			Position = UDim2.fromOffset(pad, y + 48),
			Size = UDim2.fromOffset(w - 2 * pad, 60),
		}),
		Best = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, y + 110),
			Size = UDim2.fromOffset(w - 2 * pad, 40),
			BackgroundTransparency = 1,
		}, {
			Layout = e("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			Icon = e(Kit.Icon, { image = Kit.icon("trophy"), size = 38, LayoutOrder = 1 }),
			Text = label({ Text = Loc.t("minigames.bestColon", { commas(props.best or 0) }), TextSize = 32, style = "gold", AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2 }),
		}),
		Top = e(Kit.Button, {
			text = "Top 10",
			variant = "currency",
			size = "sm",
			textSize = 30,
			Size = UDim2.fromOffset(btnW, btnH),
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, pad, 1, -pad),
			onActivated = props.onTop,
		}),
		Play = e(Kit.Button, {
			text = "Play",
			variant = "success",
			size = "sm",
			textSize = 34,
			Size = UDim2.fromOffset(btnW, btnH),
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -pad, 1, -pad),
			onActivated = props.onPlay,
		}),
	})
end

local function Cards(props: any)
	local names = {}
	for _, g in Minigames.Games do
		table.insert(names, MinigameMath.Attribute(g.Id))
	end
	local a = Kit.useAttributes(names)
	local w, h = props.w, props.h
	local gap = 18
	local subtitleH = 50
	local n = #Minigames.Games
	local cardW = math.floor((w - (n - 1) * gap) / n)
	local scroll = cardW < CARD_MIN
	if scroll then
		cardW = CARD_MIN
	end
	local cardH = h - subtitleH - 10 - (if scroll then 14 else 0)
	local children: any = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = if scroll then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}),
	}
	for i, g in Minigames.Games do
		children[g.Id] = e(Card, {
			game = g,
			order = i,
			w = cardW,
			h = cardH,
			best = a[MinigameMath.Attribute(g.Id)],
			onPlay = function()
				props.onPlay(g.Id)
			end,
			onTop = function()
				props.onTop(g.Id)
			end,
		})
	end
	return e(React.Fragment, nil, {
		Subtitle = label({
			Text = Skin.text.subtitle,
			TextSize = 36,
			style = "gold",
			fit = true,
			Size = UDim2.fromOffset(w, subtitleH - 6),
		}),
		Row = e("ScrollingFrame", {
			Position = UDim2.fromOffset(0, subtitleH),
			Size = UDim2.fromOffset(w, h - subtitleH),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollingDirection = Enum.ScrollingDirection.X,
			CanvasSize = UDim2.fromOffset(if scroll then n * cardW + (n - 1) * gap else w, 0),
			ScrollBarThickness = if scroll then 8 else 0,
			ScrollBarImageColor3 = Color3.fromHex("#9B9A9B"),
			ScrollingEnabled = scroll,
			ClipsDescendants = true,
		}, children),
	})
end

--------------------------------------------------------------------------------
-- Top 10 (its own window)
--------------------------------------------------------------------------------

local RANK_STYLE = { "gold", "silver", BRONZE }

-- The dark body behind the game screen and the Top 10 (over the window's white studded body).
local function Backdrop(w: number, h: number)
	return e("Frame", {
		Position = UDim2.fromOffset(-BODY_PAD, -BODY_PAD),
		Size = UDim2.fromOffset(w + 2 * BODY_PAD, h + 2 * BODY_PAD),
		BackgroundColor3 = Color3.new(1, 1, 1), -- (the gradient is the colour)
		ZIndex = 0,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 12) }),
		Gradient = e("UIGradient", { Color = ColorSequence.new(Skin.color(Skin.look.backdrop[1]), Skin.color(Skin.look.backdrop[2])), Rotation = 90 }),
	})
end

-- A dark rounded box with a black border (the HUD's, the Top 10's rows).
local function DarkBox(props: any, children: any)
	local kids = children or {}
	kids.Corner = e("UICorner", { CornerRadius = UDim.new(0, props.radius or 6) })
	kids.Stroke = e("UIStroke", { Thickness = props.stroke or 3, Color = props.strokeColor or INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	return e("Frame", {
		Position = props.Position,
		Size = props.Size,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = props.color or BOX,
		BackgroundTransparency = props.transparency or 0.2,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex or 20,
	}, kids)
end

local function TopRow(props: any)
	local row, h, w = props.row, props.h, props.w
	local you = props.you
	local rankText = if row.Rank then `#{row.Rank}` else "-"
	local style = (row.Rank and RANK_STYLE[row.Rank]) or "white"
	local face = h - 14
	return DarkBox({
		Size = UDim2.fromOffset(w, h),
		Position = props.Position,
		LayoutOrder = row.Rank or 99,
		color = if you then Color3.fromHex("#12301E") else Color3.fromHex("#121521"),
		transparency = if you then 0.15 else 0.2,
		strokeColor = if you then Color3.fromHex("#3BE04A") else INK,
		stroke = if you then 4 else 3,
		ZIndex = 3,
	}, {
		Rank = label({ Text = rankText, TextSize = 36, style = style, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(96, h), ZIndex = 4 }),
		Face = e("ImageLabel", {
			BackgroundColor3 = Color3.fromHex("#F2D3B3"),
			Image = headshot(tonumber(row.UserId) or 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 108, 0.5, 0),
			Size = UDim2.fromOffset(face, face),
			ZIndex = 4,
		}, { Corner = e("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		Name = label({
			Text = if you then "You" else (row.Name or "Player"),
			TextSize = 32,
			style = if you then "lime" else "white",
			fit = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(108 + face + 16, 0),
			Size = UDim2.new(1, -(108 + face + 16) - 190, 0, h),
			ZIndex = 4,
		}),
		Score = label({ Text = commas(row.Score or 0), TextSize = 34, style = "gold", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(180, h), ZIndex = 4 }),
	})
end

local function Tab(props: any)
	local active = props.active
	return e("TextButton", {
		Text = "",
		AutoButtonColor = not active,
		BackgroundColor3 = if active then Color3.new(1, 1, 1) else Color3.fromHex("#151824"),
		Size = UDim2.fromOffset(props.w, props.h),
		LayoutOrder = props.order,
		[React.Event.Activated] = props.onActivated,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
		Stroke = e("UIStroke", { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		Gradient = if active then e("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#FFE55C"), Color3.fromHex("#FFB300")), Rotation = 90 }) else nil,
		Text = label({ Text = props.text, TextSize = 32, fit = true, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0) }),
	})
end

local function TopView(props: any)
	local id = props.id
	local data, setData = React.useState(nil :: any)
	local a = Kit.useAttributes({ MinigameMath.Attribute(id) })
	React.useEffect(function()
		local alive = true
		setData(nil)
		task.spawn(function()
			local r = Kit.call("GetMinigameTop", id)
			if alive then
				setData(r)
			end
		end)
		return function()
			alive = false
		end
	end, { id })
	local w, h = props.w, props.h
	local tabH, youH, rowH, gap = 72, 84, 78, 8
	local tabs: any = {
		Layout = e("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }),
	}
	local tabW = math.min(250, math.floor((w - 20) / #Minigames.Games) - 10)
	for i, g in Minigames.Games do
		tabs[g.Id] = e(Tab, { text = skinOf(g.Id).name, active = g.Id == id, order = i, w = tabW, h = tabH - 8, onActivated = function()
			props.onTab(g.Id)
		end })
	end
	local listW = w - 16
	local rows: any = {
		Layout = e("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, gap), HorizontalAlignment = Enum.HorizontalAlignment.Left }),
		Pad = e("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	}
	local note = nil
	if not data then
		note = "Loading..."
	elseif not data.Ok then
		note = data.Reason or "Couldn't load the board"
	elseif #(data.Rows or {}) == 0 then
		note = if data.Source == "none" then "The board is loading, try again in a moment" else "No scores yet: be the first!"
	end
	local myRank = nil
	for _, row in (data and data.Rows) or {} do
		rows["R" .. row.Rank] = e(TopRow, { row = row, h = rowH, w = listW - 22 })
		if tonumber(row.UserId) == player.UserId then
			myRank = row.Rank
		end
	end
	local myBest = math.max(tonumber(a[MinigameMath.Attribute(id)]) or 0, (data and tonumber(data.You)) or 0)
	local listTop = tabH + 6
	local listH = h - listTop - youH - 14
	return e(React.Fragment, nil, {
		Backdrop = Backdrop(w, h),
		Tabs = e("Frame", { Size = UDim2.fromOffset(w, tabH), BackgroundTransparency = 1 }, tabs),
		List = e("ScrollingFrame", {
			Position = UDim2.fromOffset(8, listTop),
			Size = UDim2.fromOffset(listW, listH),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 8,
			ScrollBarImageColor3 = Color3.fromHex("#C9A23A"),
		}, rows),
		Note = if note then label({ Text = note, TextSize = 30, wrap = true, Position = UDim2.fromOffset(20, listTop + listH / 2 - 30), Size = UDim2.fromOffset(w - 40, 60) }) else nil,
		Studio = if data and data.Source == "studio" then label({ Text = "Studio: this server's scores", TextSize = 20, style = "grey", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 0, listTop + listH + 2), Size = UDim2.fromOffset(320, 24), TextXAlignment = Enum.TextXAlignment.Right }) else nil,
		You = e(TopRow, {
			you = true,
			row = { Rank = myRank, UserId = player.UserId, Score = myBest },
			h = youH - 8,
			w = listW - 22 + 4,
			Position = UDim2.fromOffset(12, h - youH + 2),
		}),
		Hidden = if data and data.Hidden then label({ Text = "(the owner stays off the board)", TextSize = 20, style = "grey", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, h - youH), Size = UDim2.fromOffset(400, 22) }) else nil,
	})
end

--------------------------------------------------------------------------------
-- The game screen
--------------------------------------------------------------------------------

-- the controls line and the touch button's word per game (MinigameSkin <game>.controls)
local HOW = {}
for _, g in Minigames.Games do
	HOW[g.Id] = skinOf(g.Id).controls
end
MinigamesUI.How = HOW

-- The game-over panel's reward line (one compact line: the reward or why none, and the runs left).
-- Each variant is one keyed sentence (shared/Text): with the runs left, or without.
local function rewardText(id: string, r: any): (string, string)
	if not r then
		return "Saving your score...", "white"
	end
	if not r.Ok then
		return r.Reason or "Couldn't save that run", "error"
	end
	local hasLeft = r.Left ~= nil and r.Cap ~= nil
	local left, cap = tostring(r.Left), tostring(r.Cap)
	-- the rewards as data (made in this player's language here); the server's lines as a fallback
	local lines = if type(r.Rewards) == "table" and #r.Rewards > 0 then RewardMath.lines(r.Rewards) else r.Lines
	if r.Rewarded and lines and #lines > 0 then
		local list = table.concat(lines, "  ")
		if hasLeft then
			return Loc.t("minigames.rewardLeft", { list, left, cap }), "gold"
		end
		return Loc.t("minigames.reward", { list }), "gold"
	end
	if r.Capped then
		return Loc.t("minigames.capped", { cap }), "warning"
	end
	local tier = MinigameMath.tier(id, r.Score or 0)
	if tier then
		if hasLeft then
			return Loc.t("minigames.higherLeft", { left, cap }), "white"
		end
		return "Score higher for a bigger reward", "white"
	end
	local first = commas(MinigameMath.game(id).Tiers[1].Score)
	if hasLeft then
		return Loc.t("minigames.scoreForLeft", { first, left, cap }), "white"
	end
	return Loc.t("minigames.scoreFor", { first }), "white"
end

local function PlayScreen(props: any)
	local g = MinigameMath.game(props.id)
	local Module = GAMES[props.id]
	local touch = props.touch
	local canvasRef = React.useRef(nil :: GuiObject?)
	local touchBtnRef = React.useRef(nil :: GuiObject?)
	local gameRef = React.useRef(nil :: any)
	local handleRef = React.useRef(nil :: any)
	local phaseRef = React.useRef("ready")
	local phase, setPhase = React.useState("ready")
	local result, setResult = React.useState(nil :: any)
	local failure, setFailure = React.useState(nil :: string?)
	local runId, setRunId = React.useState(0)
	local lives, setLives = React.useState(g.Lives or 0)
	local score, setScore = React.useBinding(0)

	local function go(p: string)
		phaseRef.current = p
		setPhase(p)
	end
	local function restart()
		setResult(nil)
		setFailure(nil)
		setRunId(function(n)
			return n + 1
		end)
	end

	React.useEffect(function()
		local canvas = canvasRef.current
		if not canvas then
			return nil
		end
		local alive = true
		local call: any = nil -- this run's StartMinigame { done, r }
		local overAt = 0
		local shownLives = g.Lives or 0
		local game = Module.new(canvas, g, Random.new())
		gameRef.current = game
		setScore(0)
		setLives(g.Lives or 0)
		go("ready")

		-- the run's first input: the run starts now, and so does the server's clock
		local function begin(kind: string, value: any)
			if not atPit() then
				setFailure(Skin.text.notAtPit)
				go("failed")
				return
			end
			go("playing")
			local mine = { done = false, r = nil :: any }
			call = mine
			task.spawn(function()
				local r = Kit.call("StartMinigame", g.Id)
				mine.r, mine.done = r, true
				if alive and not r.Ok and call == mine and phaseRef.current == "playing" then
					setFailure(r.Reason or "Couldn't start")
					go("failed")
				end
			end)
			game:Begin(kind, value)
		end

		local function finish()
			go("over")
			overAt = os.clock()
			local final = game.score
			local mine = call
			task.spawn(function()
				-- (a run can end before Start answers: wait for its token)
				local waited = 0
				while mine and not mine.done and waited < 15 do
					waited += task.wait(0.05)
				end
				local token = mine and mine.done and mine.r and mine.r.Ok and mine.r.Token
				local r = if token then Kit.call("FinishMinigame", token, final) else { Ok = false, Reason = (mine and mine.r and mine.r.Reason) or "No game running" }
				if alive then
					setResult(r)
					if r.Ok and r.NewBest then
						Kit.Sound.play(Skin.sounds.newBest)
					end
				end
			end)
		end

		-- every input: keys (Input), taps and drags on the field, the touch button
		local function handle(kind: string, value: any)
			local p = phaseRef.current
			if p == "ready" then
				local starts = kind == "press" or kind == "dash" or (kind == "axis" and value ~= 0) or (kind == "drag" and value ~= nil)
				if starts then
					begin(kind, value)
				elseif kind == "axis" or kind == "drag" then
					game:Input(kind, value)
				end
			elseif p == "playing" then
				game:Input(kind, value)
			elseif p == "over" then
				if kind == "press" and os.clock() - overAt > AGAIN_LOCK then
					restart()
				elseif kind == "axis" or kind == "drag" then
					game:Input(kind, value)
				end
			end
		end
		handleRef.current = handle
		local release = Input.capture(handle)

		-- drags (Gem Catch): a finger or the mouse held on the field
		local drag: any = { input = nil, mouse = false }
		local function units(input: InputObject): number
			return game.field:toUnits(input.Position.X)
		end
		local conns = {
			canvas.InputBegan:Connect(function(input: InputObject)
				local t = input.UserInputType
				if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
					return
				end
				local btn = touchBtnRef.current
				if btn and btn.Visible then
					local p, s = btn.AbsolutePosition, btn.AbsoluteSize
					local x, y = input.Position.X, input.Position.Y + GuiService:GetGuiInset().Y
					if x >= p.X and x <= p.X + s.X and y >= p.Y and y <= p.Y + s.Y then
						return -- (the Roll / Dive button's own tap)
					end
				end
				if props.id == "GemCatch" then
					drag.input, drag.mouse = input, t == Enum.UserInputType.MouseButton1
					handle("drag", units(input))
				else
					handle("press", true)
				end
			end),
			UserInputService.InputChanged:Connect(function(input: InputObject)
				if drag.input and ((drag.mouse and input.UserInputType == Enum.UserInputType.MouseMovement) or input == drag.input) then
					handle("drag", units(input))
				end
			end),
			UserInputService.InputEnded:Connect(function(input: InputObject)
				if drag.input and (input == drag.input or (drag.mouse and input.UserInputType == Enum.UserInputType.MouseButton1)) then
					drag.input = nil
					handle("drag", nil)
				end
			end),
		}

		local conn = RunService.RenderStepped:Connect(function(dt: number)
			dt = math.min(dt, 1 / 20) -- (a hitch never jumps the game: its clock only lags the server's)
			if phaseRef.current == "playing" then
				game:Step(dt)
				setScore(game.score)
				if game.lives and game.lives ~= shownLives then
					shownLives = game.lives
					setLives(game.lives)
				end
				if game.dead then
					finish()
				end
			else
				game:Render(dt) -- (ready / over: the scene idles, the clouds drift)
			end
		end)
		return function()
			alive = false
			conn:Disconnect()
			for _, c in conns do
				c:Disconnect()
			end
			release()
			handleRef.current = nil
			game:Destroy()
			gameRef.current = nil
		end
	end, { runId, props.id } :: { any })

	-- the field's geometry (design px): everything scales with its height
	local pad = 16
	local fw, fh = props.w - 2 * pad, props.h - 2 * pad
	local k = math.clamp(fh / 560, 0.62, 1.25)
	local function px(n: number): number
		return math.floor(n * k + 0.5)
	end
	local boxH = px(66)
	local how = HOW[props.id]
	local best = math.max(tonumber(player:GetAttribute(MinigameMath.Attribute(props.id))) or 0, result and result.Best or 0)
	local dim = phase ~= "playing"

	local overlay: any = nil
	if phase == "ready" then
		overlay = e(React.Fragment, nil, {
			Tap = label({ Text = "Tap to start!", TextSize = px(100), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(fw - 40, px(120)), ZIndex = 31 }),
			How = label({ Text = if touch then how.touch else how.keys, TextSize = px(34), style = "gold", fit = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, px(64)), Size = UDim2.fromOffset(fw - 40, px(44)), ZIndex = 31 }),
		})
	elseif phase == "over" then
		local text, style = rewardText(props.id, result)
		local shown = if result and result.Ok then result.Score else nil
		local scoreW, bestW = px(250), px(300)
		local row = px(208)
		overlay = e(React.Fragment, nil, {
			Title = label({ Text = "Game Over", TextSize = px(108), style = "hype", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, px(64)), Size = UDim2.fromOffset(fw - 40, px(124)), ZIndex = 31 }),
			Score = DarkBox({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -px(6), 0, row), Size = UDim2.fromOffset(scoreW, boxH), ZIndex = 31 }, {
				Layout = e("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, px(10)) }),
				Word = label({ Text = "Score", TextSize = px(36), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 1, ZIndex = 32 }),
				Value = label({ Text = commas(shown or score:getValue()), TextSize = px(40), style = "gold", AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2, ZIndex = 32 }),
			}),
			Best = DarkBox({ AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, px(6), 0, row), Size = UDim2.fromOffset(bestW, boxH), ZIndex = 31 }, {
				Layout = e("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, px(8)) }),
				Icon = e(Kit.Icon, { image = Kit.icon("trophy"), size = px(40), LayoutOrder = 1, ZIndex = 32 }),
				Value = label({ Text = Loc.t("minigames.best", { commas(best) }), TextSize = px(40), rainbow = true, AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = 2, ZIndex = 32 }),
			}),
			New = if result and result.NewBest
				then label({ Text = "NEW BEST!", TextSize = px(28), style = "lime", Rotation = 8, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, px(6) + bestW - px(30), 0, row - px(4)), Size = UDim2.fromOffset(px(180), px(34)), ZIndex = 33 })
				else nil,
			Reward = label({ Text = text, TextSize = px(24), style = style, wrap = true, fit = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, row + boxH + px(8)), Size = UDim2.fromOffset(math.min(fw - 40, px(720)), px(56)), ZIndex = 31 }),
			Again = e(Kit.Button, {
				text = "Play Again",
				variant = "success",
				size = "lg",
				textSize = px(46),
				Size = UDim2.fromOffset(px(290), px(96)),
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(0.5, -px(8), 0, row + boxH + px(72)),
				ZIndex = 31,
				onActivated = restart,
			}),
			Top = e(Kit.Button, {
				text = "Top 10",
				variant = "currency",
				size = "lg",
				textSize = px(46),
				Size = UDim2.fromOffset(px(290), px(96)),
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.new(0.5, px(8), 0, row + boxH + px(72)),
				ZIndex = 31,
				onActivated = props.onTop,
			}),
		})
	elseif phase == "failed" then
		overlay = e(React.Fragment, nil, {
			Text = label({ Text = failure or "Couldn't start", TextSize = px(44), wrap = true, fit = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(fw - 80, px(110)), ZIndex = 31 }),
			Again = e(Kit.Button, { text = "Try Again", variant = "success", size = "md", Size = UDim2.fromOffset(px(260), px(84)), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.58), ZIndex = 31, onActivated = restart }),
		})
	end

	-- the HUD: score, best, hearts
	local hearts: any = nil
	if g.Lives then
		local list: any = { Layout = e("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, px(8)), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }) }
		for i = 1, g.Lives do
			list["H" .. i] = e(Kit.Icon, { image = Kit.icon("heart"), size = px(50), LayoutOrder = i, color = if i <= lives then nil else Color3.fromRGB(14, 14, 20), ZIndex = 21 })
		end
		hearts = e("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -px(16), 0, px(14)), Size = UDim2.fromOffset(px(200), boxH), BackgroundTransparency = 1, ZIndex = 21 }, list)
	end
	local scoreW, bestW = px(178), px(262)
	local hud = {
		ScoreBox = DarkBox({ Position = UDim2.fromOffset(px(14), px(14)), Size = UDim2.fromOffset(scoreW, boxH), ZIndex = 21 }, {
			Icon = e(Kit.Icon, { image = Kit.icon("star"), size = px(42), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px(14), 0.5, 0), ZIndex = 22 }),
			Value = label({
				Text = score:map(function(v)
					return commas(v)
				end),
				TextSize = px(40),
				style = "gold",
				fit = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(px(66), 0),
				Size = UDim2.new(1, -px(72), 1, 0),
				ZIndex = 22,
			}),
		}),
		BestBox = DarkBox({ Position = UDim2.fromOffset(px(14) + scoreW + px(10), px(14)), Size = UDim2.fromOffset(bestW, boxH), ZIndex = 21 }, {
			Icon = e(Kit.Icon, { image = Kit.icon("trophy"), size = px(42), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px(14), 0.5, 0), ZIndex = 22 }),
			Value = label({ Text = Loc.t("minigames.best", { commas(best) }), TextSize = px(38), fit = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(px(66), 0), Size = UDim2.new(1, -px(72), 1, 0), ZIndex = 22 }),
		}),
		Hearts = hearts,
		How = if phase == "playing"
			then label({ Text = if touch then how.touch else how.keys, TextSize = px(28), fit = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -px(12)), Size = UDim2.fromOffset(fw - 60, px(36)), ZIndex = 21 })
			else nil,
	}

	-- touch: Spike Dash's Roll / Drone Flight's Dive (bottom-left; a tap anywhere else jumps / flies up)
	local touchButton: any = nil
	if touch and how.button and (phase == "ready" or phase == "playing") then
		touchButton = e("TextButton", {
			ref = touchBtnRef,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = BOX,
			BackgroundTransparency = 0.35,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, px(16), 1, -px(60)),
			Size = UDim2.fromOffset(px(170), px(110)),
			ZIndex = 34,
			[React.Event.InputBegan] = function(_, input: InputObject)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					local handle = handleRef.current
					if handle then
						handle("dash", true)
					end
				end
			end,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 16) }),
			Stroke = e("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			Text = label({ Text = how.button, TextSize = px(40), Size = UDim2.fromScale(1, 1), ZIndex = 35 }),
		})
	end

	return e("Frame", { Size = UDim2.fromOffset(props.w, props.h), BackgroundTransparency = 1 }, {
		Backdrop = Backdrop(props.w, props.h),
		Field = e("Frame", {
			Position = UDim2.fromOffset(pad, pad),
			Size = UDim2.fromOffset(fw, fh),
			BackgroundTransparency = 1,
		}, {
			-- the play field (a button: a tap or click jumps / flies up; Gem Catch drags)
			Canvas = e("TextButton", {
				ref = canvasRef,
				Text = "",
				AutoButtonColor = false,
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = INK,
				ClipsDescendants = true,
				ZIndex = 2,
			}),
			Dim = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = if dim then 0.5 else 1, ZIndex = 30 }),
			Border = e("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 36 }, {
				Corner = e("UICorner", { CornerRadius = UDim.new(0, 6) }),
				Stroke = e("UIStroke", { Thickness = px(7), Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
			}),
			Hud = e(React.Fragment, nil, hud),
			Over = overlay,
			Touch = touchButton,
		}),
	})
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------


-- the first mode: props.arg = { kind = "play" | "top", id } (the Studio API), else the cards
local function firstMode(arg: any): any
	if type(arg) == "table" and MinigameMath.game(arg.id) then
		return if arg.kind == "top" then { kind = "top", id = arg.id, from = "cards" } else { kind = "play", id = arg.id }
	end
	return { kind = "cards" }
end

-- props (docs/CONTRACT.md "Windows"): { onClose, open, push, save, settings, arg }
local function View(props: any)
	local sc = Kit.Provider.useScale()
	local mode, setMode = React.useState(function()
		return firstMode(props.arg)
	end)
	local a = Kit.useAttributes({ MinigameMath.LeftAttribute, MinigameMath.CapAttribute })
	React.useEffect(function()
		if RunService:IsRunning() and player then
			Avatar.Preload()
			task.spawn(Kit.call, "GetMinigames") -- (refreshes the attributes: a new UTC day)
		end
		-- left the pit with the window open between runs: close it (the server would refuse a run)
		local alive = true
		if RunService:IsRunning() and player then
			task.spawn(function()
				while alive do
					task.wait(1)
					if alive and not atPit() and not Input.holding() then
						props.onClose()
						return
					end
				end
			end)
		end
		return function()
			alive = false
			Input.releaseAll() -- (the window going always gives the keys back)
		end
	end, {})
	local top = mode.kind == "top"
	local size, regions = Kit.useRegions(if top then MinigamesUI.TopSize else MinigamesUI.Size, if mode.kind == "cards" then nil else { padding = BODY_PAD })
	local main = regions.main
	local w, h = main.w, main.h
	local body: any
	if mode.kind == "play" then
		body = e(PlayScreen, {
			key = mode.id,
			id = mode.id,
			w = w,
			h = h,
			touch = sc.touch,
			onTop = function()
				setMode({ kind = "top", id = mode.id, from = "play" })
			end,
		})
	elseif top then
		body = e(TopView, {
			id = mode.id,
			w = w,
			h = h,
			onTab = function(id: string)
				setMode({ kind = "top", id = id, from = mode.from, back = mode.back or mode.id })
			end,
		})
	else
		body = e(Cards, {
			w = w,
			h = h,
			onPlay = function(id: string)
				setMode({ kind = "play", id = id })
			end,
			onTop = function(id: string)
				setMode({ kind = "top", id = id, from = "cards" })
			end,
		})
	end
	local left, cap = a[MinigameMath.LeftAttribute], a[MinigameMath.CapAttribute] or Minigames.DailyRewards
	local close = props.onClose
	if top then
		-- the Top 10's X goes back to where it was opened (the game it came from, or the cards)
		close = function()
			if mode.from == "play" then
				setMode({ kind = "play", id = mode.back or mode.id })
			else
				setMode({ kind = "cards" })
			end
		end
	end
	return e(Kit.Window, {
		title = if mode.kind == "play" then skinOf(mode.id).name elseif top then "Top 10" else Skin.text.title,
		-- (a detailed StudKit icon: no flat images; the skin's look.icon)
		icon = if top then Kit.icon("trophy") else Kit.icon(Skin.look.icon),
		headerVariant = Skin.look.header,
		size = size,
		chips = if left ~= nil and not top
			then {
				{
					icon = Kit.icon("trophy"),
					text = `{left}/{cap}`,
					tooltip = "Rewarded runs left today",
					tooltipText = Loc.t("minigames.capTip", { tostring(cap) }),
				},
			}
			else nil,
		headerContent = if mode.kind == "play"
			then {
				Games = e(Kit.Button, {
					text = "Games",
					variant = "neutral",
					size = "sm",
					textSize = 28,
					Size = UDim2.fromOffset(170, 56),
					onActivated = function()
						setMode({ kind = "cards" })
					end,
				}),
			}
			else nil,
		onClose = close,
		padding = if mode.kind == "cards" then nil else BODY_PAD,
	}, {
		Body = body,
	})
end

MinigamesUI.rewardText = rewardText -- (the game-over panel's reward line)
MinigamesUI.View = View

return View