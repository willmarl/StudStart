--[[
	The leaderboard posts in the world (server, built once): per enabled board a Model with two
	studded legs, a dark backing and the face part "Board" (attribute GlobalBoard = the board's
	id), its Front looking along BoardConfig.Facing. The face itself (StudKit WorldBoard) is built
	by each client in its own PlayerGui (client/BoardClient): only a SurfaceGui in PlayerGui can
	be scrolled. CanQuery stays on so the wheel and touch reach it.

	  BoardPosts.build(parent) -> { [boardId] = BasePart }   the "Board" parts
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BoardConfig = require(Shared.Features.leaderboards.BoardConfig)

local BoardPosts = {}

local NAVY = Color3.fromHex("#141B3C")
local LEG = Color3.fromHex("#2A3A7A")

local function part(props: any): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Material = Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function BoardPosts.build(parent: Instance): { [string]: BasePart }
	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	local faces = {}
	local size = BoardConfig.Size
	for i, board in BoardConfig.enabled() do
		local centre = BoardConfig.Origin + BoardConfig.Step * (i - 1)
		local look = CFrame.lookAt(centre, centre + BoardConfig.Facing)
		local model = Instance.new("Model")
		model.Name = "Board_" .. board.Id
		local face = part({
			Name = "Board",
			Size = Vector3.new(size.X, size.Y, 0.6),
			CFrame = look,
			Color = NAVY,
			CanCollide = true,
			CanQuery = true,
			Parent = model,
		})
		face:SetAttribute("GlobalBoard", board.Id)
		part({
			Name = "Back",
			Size = Vector3.new(size.X + 1, size.Y + 1, 0.4),
			CFrame = look * CFrame.new(0, 0, 0.55),
			Color = LEG,
			CanQuery = false,
			Parent = model,
		})
		-- the legs: from the ground (y = 0) to the face's top edge, just behind the backing
		-- (the face looks along a level Facing, so the look frame's Y is the world's)
		local legH = centre.Y + size.Y / 2
		for _, side in { -1, 1 } do
			part({
				Name = "Leg",
				Size = Vector3.new(1.2, legH, 1.2),
				CFrame = look * CFrame.new(side * (size.X / 2 + 0.2), legH / 2 - centre.Y, 0.9),
				Color = LEG,
				CanQuery = false,
				Parent = model,
			})
		end
		model.PrimaryPart = face
		model.Parent = folder
		faces[board.Id] = face
	end
	folder.Parent = parent
	return faces
end

return BoardPosts
