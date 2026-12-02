--[[
	The leaderboard posts' faces, built on this client (ported from DigPower's
	BoardRankController). Roblox only sends the mouse wheel and touch to a SurfaceGui that lives
	in PlayerGui, so each post's face (StudKit WorldBoard: a scrolling top 50, 10 bars at a time)
	is built here with Adornee = the post, filled from the post's BoardRows attribute
	(server/BoardService, BoardMath.decode). "Your rank" (the footer) is this player's own line:
	the LocalPlayer attribute BoardYou<board id>.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local WorldBoard = require(Shared.UI.StudKit.Components.WorldBoard)
local Icons = require(Shared.UI.StudKit.Core.Icons)
local World = require(Shared.UI.StudKit.Core.World)
local BoardConfig = require(Shared.Features.leaderboards.BoardConfig)
local BoardMath = require(Shared.Features.leaderboards.BoardMath)

local BoardClient = {}

local player = Players.LocalPlayer

local function iconOf(board: any): string?
	if board.Icon == "robux" then
		return World.robux
	end
	return Icons[board.Icon] or Icons.trophy
end

function BoardClient.Start(_ctx: any)
	local faces: { [BasePart]: SurfaceGui } = {}

	local function footer(part: BasePart)
		local gui = faces[part]
		local line = player:GetAttribute("BoardYou" .. tostring(part:GetAttribute("GlobalBoard")))
		if gui and type(line) == "string" then
			WorldBoard.setFooter(gui, line)
		end
	end

	local function rows(part: BasePart)
		local gui = faces[part]
		if not gui then
			return
		end
		local list = {}
		for _, row in BoardMath.decode(part:GetAttribute("BoardRows")) do
			table.insert(list, { name = row.name, value = row.value, avatar = if row.userId > 0 then WorldBoard.headshot(row.userId) else nil })
		end
		WorldBoard.fill(gui, list)
	end

	local function add(part: Instance)
		if not part:IsA("BasePart") or faces[part] then
			return
		end
		local id = part:GetAttribute("GlobalBoard")
		local board = type(id) == "string" and BoardConfig.byId[id]
		if not board then
			return
		end
		local gui = WorldBoard.build(part, {
			name = "Board_" .. id,
			title = board.Name,
			color = board.Color,
			icon = iconOf(board),
			valueStyle = board.ValueStyle,
			rows = BoardConfig.Top,
			visible = BoardConfig.Shown,
			footer = "Your rank: -",
			maxDistance = 400,
			into = player:WaitForChild("PlayerGui"),
		})
		faces[part] = gui
		rows(part)
		footer(part)
		part:GetAttributeChangedSignal("BoardRows"):Connect(function()
			rows(part)
		end)
		part.Destroying:Connect(function()
			gui:Destroy()
			faces[part] = nil
		end)
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("Leaderboards", 60)
		if not folder then
			return
		end
		folder.DescendantAdded:Connect(add)
		for _, d in folder:GetDescendants() do
			task.spawn(add, d)
		end
	end)
	player.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 8) == "BoardYou" then
			for part in faces do
				footer(part)
			end
		end
	end)
end

return BoardClient
