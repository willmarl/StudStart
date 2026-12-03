--[[
	The trailer's UI modes (the vault's Launch/Trailer.md): TrailerHud.apply(mode) -> restore().

	  full    the real HUD (and only the shot's own window: the App's hold, client/TrailerClient)
	  popups  only the numbers and banners the shot is about: the HUD's chrome goes (the core
	          HUD frame, plus the game's chrome ScreenGuis: TrailerShots.hud.chrome)
	  clean   no UI at all: every ScreenGui but the slate's, and every BillboardGui (name tags,
	          floating numbers, labels) in the world

	In every mode: no chat (window, input bar, bubbles), no cursor, no player list, backpack or
	emotes, no Dev button and no Robux UI (the Shop nav button, the "+" on the currency, Robux
	offers), plus the game's own never-in-a-shot guis (TrailerShots.hud.never / .hide /
	.npcFolder). Names are hidden each frame while a shot runs, so a HUD re-render can't bring
	them back. Toasts, "+N" pops and other windows: the App's hold; the music: the core's
	Sounds (both on the trailer flag, Shared/Core/Trailer).

	A gui this turns off stays off for the whole shot: a feature that turns its own gui back on
	(e.g. when a window closes) is turned off again before the next frame draws. At the end each
	gets back the state its feature last asked for.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TrailerShots = require(Shared.Features.trailer.TrailerShots)

local TrailerHud = {}

-- the slate's own ScreenGui (never hidden)
TrailerHud.OWN = "TrailerSlate"
-- the core App's ScreenGui and its HUD frame (popups mode drops the frame)
TrailerHud.CORE_GUI = "GameUI"
TrailerHud.CORE_HUD = "Hud"

local function merged(a: { [string]: any }, b: { [string]: any }?): { [string]: any }
	local out = table.clone(a)
	for k, v in b or {} do
		out[k] = v
	end
	return out
end

local hud = TrailerShots.hud or {}
-- popups mode: these ScreenGuis are the HUD's chrome
TrailerHud.CHROME = merged({}, hud.chrome)
-- every mode: these ScreenGuis are pop-ups no shot asks for
TrailerHud.NEVER = merged({}, hud.never)
-- every mode: GUI objects with these names are hidden (StudKit HudShell's names for the core
-- App's HUD: the DEV toggle, the Shop nav button, the currency counter's "+"). A string value =
-- only inside an ancestor of that name.
TrailerHud.HIDE = merged({
	Toggledev = true,
	Navshop = true,
	Plus = "Countercurrency", -- (the core App's currency counter has the id "currency")
}, hud.hide)
-- every mode: BillboardGuis inside this Workspace folder (NPC name labels, speech bubbles)
TrailerHud.NPC_FOLDER = hud.npcFolder
-- every mode: TextChatService configs switched off (the chat window, its input bar, bubbles)
TrailerHud.CHAT = { "ChatWindowConfiguration", "ChatInputBarConfiguration", "BubbleChatConfiguration" }

local CORE_TYPES = { Enum.CoreGuiType.Chat, Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu }

-- Does `mode` hide this LayerCollector? (pure on names and classes; the checks read the tables)
function TrailerHud.hides(mode: string, g: Instance): boolean
	if g:IsA("ScreenGui") then
		if g.Name == TrailerHud.OWN then
			return false
		end
		return mode == "clean" or TrailerHud.NEVER[g.Name] == true or (mode == "popups" and TrailerHud.CHROME[g.Name] == true)
	elseif g:IsA("BillboardGui") then
		return mode == "clean" or (TrailerHud.NPC_FOLDER ~= nil and g:FindFirstAncestor(TrailerHud.NPC_FOLDER) ~= nil)
	end
	return false
end

function TrailerHud.apply(mode: string): () -> ()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui")
	local undo: { () -> () } = {}

	-- the cursor, chat, the core lists
	local mouse = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false
	table.insert(undo, function()
		UserInputService.MouseIconEnabled = mouse
	end)
	for _, t in CORE_TYPES do
		local ok, was = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, t)
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, false)
		if ok then
			table.insert(undo, function()
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, t, was)
			end)
		end
	end
	for _, name in TrailerHud.CHAT do
		local cfg = TextChatService:FindFirstChild(name)
		if cfg then
			local was = (cfg :: any).Enabled
			pcall(function()
				(cfg :: any).Enabled = false
			end)
			table.insert(undo, function()
				pcall(function()
					(cfg :: any).Enabled = was
				end)
			end)
		end
	end

	-- guis held off for the whole shot: gui -> the Enabled its feature last asked for
	local held: { [LayerCollector]: boolean } = {}
	local conns: { RBXScriptConnection } = {}
	local function hold(g: Instance)
		if not g:IsA("LayerCollector") or held[g :: LayerCollector] ~= nil or not TrailerHud.hides(mode, g) then
			return
		end
		local lc = g :: LayerCollector
		held[lc] = lc.Enabled
		lc.Enabled = false
		-- (turned back on by its feature: that is what it wants after the shot; off again now)
		table.insert(conns, lc:GetPropertyChangedSignal("Enabled"):Connect(function()
			if lc.Enabled and held[lc] ~= nil then
				held[lc] = true
				lc.Enabled = false
			end
		end))
	end
	for _, g in pg:GetDescendants() do
		hold(g)
	end
	table.insert(conns, pg.DescendantAdded:Connect(hold))
	-- world billboards: every one in clean mode, the NPCs' in every mode (one scan under the slate)
	if mode == "clean" then
		for _, d in Workspace:GetDescendants() do
			if d:IsA("BillboardGui") then
				hold(d)
			end
		end
	elseif TrailerHud.NPC_FOLDER then
		local npc = Workspace:FindFirstChild(TrailerHud.NPC_FOLDER)
		if npc then
			for _, d in npc:GetDescendants() do
				hold(d)
			end
		end
	end
	table.insert(conns, Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("BillboardGui") then
			hold(d)
		end
	end))
	table.insert(undo, function()
		for _, c in conns do
			c:Disconnect()
		end
		for g, want in held do
			if g.Parent then
				g.Enabled = want
			end
		end
		table.clear(held)
	end)

	-- named elements, every frame (popups also drops the core HUD's own frame); the held guis
	-- too, in case a write slipped past the signal
	local hidden: { [GuiObject]: boolean } = {}
	local list: { GuiObject } = {}
	local nextScan = 0
	local function scan()
		table.clear(list)
		for _, d in pg:GetDescendants() do
			if d:IsA("GuiObject") then
				local rule = TrailerHud.HIDE[d.Name]
				if rule == true or (type(rule) == "string" and d:FindFirstAncestor(rule))
					or (mode == "popups" and d.Name == TrailerHud.CORE_HUD and d:FindFirstAncestor(TrailerHud.CORE_GUI)) then
					table.insert(list, d)
				end
			end
		end
	end
	local keeper = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + 0.5
			scan()
		end
		for _, d in list do
			if d.Parent then
				if hidden[d] == nil then
					hidden[d] = d.Visible
				end
				d.Visible = false
			end
		end
		for g in held do
			if g.Enabled then
				held[g] = true
				g.Enabled = false
			end
		end
	end)
	table.insert(undo, function()
		keeper:Disconnect()
		for d, was in hidden do
			if d.Parent then
				d.Visible = was
			end
		end
	end)

	local done = false
	return function()
		if done then
			return
		end
		done = true
		for i = #undo, 1, -1 do
			pcall(undo[i])
		end
	end
end

return TrailerHud
