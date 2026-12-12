--[[
	What the Dev Gallery shows: every item the game has, its 3D model and its icon side by side, so
	a dev (and the contact sheet's reviewer) can see every model next to the picture the UI shows
	for it. PURE apart from the builders it calls (the Lune checks build every model).

	A game registers its items here, two ways (both may be used):
	  GalleryItems.own        the game's own list, one entry per item (below)
	  GalleryItems.sources    whole lists from installed features: pets (their models; their card
	                          art is the model itself) and inventory (icons only) are already
	                          here when installed. A source: { id, list = fn() -> { Item },
	                          give = fn(player, ctx) -> number? } (server only; ctx = the
	                          feature's server ctx)

	  Item = {
	    id = "crate_gold",          unique across the gallery (the sheet's file names)
	    name = "Gold Crate",        what the UI calls it
	    kind = "Crate",             a group (the label, the sheet's index)
	    icon = "chest",             the picture the UI shows for it: a StudKit icon key
	                                (Shared.UI.StudKit.Core.Icons) or an "rbxassetid://" id; nil =
	                                the UI draws the 3D model itself (no picture to compare)
	    build = function(): Model,  a fresh model of it (any position: the gallery seats it on its
	                                plinth). nil = no model (an icon-only item)
	    give = function(player, ctx),   (server) give one; else GalleryItems.give is used
	  }
	  GalleryItems.give(player, item, ctx)   (server) the fallback giver for `own` items; nil =
	                                         "Give one of every item" skips them and says so

	  GalleryItems.list() -> { Item }   every item: own first, then each source in order
	  GalleryItems.iconImage(icon) -> (image?, why?)   an icon field as an image id

	-- TODO(agent): register this game's items in GalleryItems.own (and give them) once it has
	-- items with models or icons: every placed model, every buyable, every reward with art.
	-- The three below are placeholders built from parts, so a fresh game's gallery works.
]]

local GalleryItems = {}

local features = script.Parent.Parent

local function sharedOf(id: string): any?
	local f = features:FindFirstChild(id)
	return f
end

-- A placeholder model from parts (the three samples below).
local function block(name: string, size: Vector3, colour: string, y: number?): Model
	local m = Instance.new("Model")
	m.Name = name
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Size = size
	p.CFrame = CFrame.new(0, (y or 0) + size.Y / 2, 0)
	p.Color = Color3.fromHex(colour)
	p.Anchored = true
	p.Parent = m
	return m
end

GalleryItems.own = {
	{
		id = "sample_chest",
		name = "Sample Chest",
		kind = "Sample",
		icon = "chest",
		build = function(): Model
			local m = block("SampleChest", Vector3.new(4, 2.5, 3), "#3E6FD8")
			local lid = Instance.new("Part")
			lid.Name = "Lid"
			lid.Size = Vector3.new(4.2, 0.8, 3.2)
			lid.CFrame = CFrame.new(0, 2.9, 0)
			lid.Color = Color3.fromHex("#F2C230")
			lid.Anchored = true
			lid.Parent = m
			return m
		end,
	},
	{
		id = "sample_gem",
		name = "Sample Gem",
		kind = "Sample",
		icon = "gem",
		build = function(): Model
			local m = block("SampleGem", Vector3.new(1.6, 1.6, 1.6), "#B45DFF")
			local body = m:FindFirstChild("Body") :: BasePart
			body.Material = Enum.Material.Glass
			-- (turned onto a corner, raised so its lowest corner is at y 0)
			body.CFrame = CFrame.new(0, 1.6 * math.sqrt(3) / 2, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.264))
			return m
		end,
	},
	{
		id = "sample_coin",
		name = "Sample Coin",
		kind = "Sample",
		icon = "coin",
		build = function(): Model
			local m = Instance.new("Model")
			m.Name = "SampleCoin"
			local p = Instance.new("Part")
			p.Name = "Disc"
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.4, 2.4, 2.4)
			-- (standing on its rim, its face to the front)
			p.CFrame = CFrame.new(0, 1.2, 0) * CFrame.Angles(0, math.rad(90), 0)
			p.Color = Color3.fromHex("#F2C230")
			p.Material = Enum.Material.Metal
			p.Anchored = true
			p.Parent = m
			return m
		end,
	},
}

-- (server) the fallback giver for own items: nil = none
GalleryItems.give = nil :: ((Player, any, any) -> ())?

GalleryItems.sources = {
	{
		id = "pets",
		list = function(): { any }
			local pets = sharedOf("pets")
			if not pets then
				return {}
			end
			local PetConfig = require(pets:WaitForChild("PetConfig")) :: any
			local PetBuilder = require(pets:WaitForChild("PetBuilder")) :: any
			local out = {}
			for _, p in PetConfig.pets do
				table.insert(out, {
					id = "pet_" .. p.id,
					name = p.name,
					kind = `Pet ({p.rarity})`,
					icon = nil, -- (the pet cards draw the model itself: StudKit ModelView)
					build = function(): Model
						return PetBuilder.build(p.id)
					end,
				})
			end
			return out
		end,
		give = function(player: Player, ctx: any): number?
			local res = ctx.Dev.run(player, "petsAll")
			return if type(res) == "table" and res.Ok then res.Count else nil
		end,
	},
	{
		id = "inventory",
		list = function(): { any }
			local inv = sharedOf("inventory")
			if not inv then
				return {}
			end
			local InventoryConfig = require(inv:WaitForChild("InventoryConfig")) :: any
			local out = {}
			for _, it in InventoryConfig.items do
				table.insert(out, { id = "item_" .. it.id, name = it.name, kind = `Item ({it.rarity})`, icon = it.icon })
			end
			return out
		end,
		give = function(player: Player, ctx: any): number?
			local inv = sharedOf("inventory")
			local InventoryConfig = require(inv:WaitForChild("InventoryConfig")) :: any
			local InventoryMath = require(inv:WaitForChild("InventoryMath")) :: any
			ctx.Data.Update(player, function(d)
				for _, it in InventoryConfig.items do
					InventoryMath.add(d, it.id)
				end
			end)
			return #InventoryConfig.items
		end,
	},
}

function GalleryItems.list(): { any }
	local out = {}
	for _, it in GalleryItems.own do
		table.insert(out, it)
	end
	for _, s in GalleryItems.sources do
		for _, it in s.list() do
			it.source = s.id
			table.insert(out, it)
		end
	end
	return out
end

-- An item's icon field as an image: an "rbxassetid://" id as is, a StudKit key looked up.
function GalleryItems.iconImage(icon: string?): (string?, string?)
	if icon == nil then
		return nil, "no picture (the UI draws the model)"
	end
	if string.match(icon, "^rbxasset") then
		return icon, nil
	end
	local ui = features.Parent and features.Parent:FindFirstChild("UI")
	local kit = ui and ui:FindFirstChild("StudKit")
	local core = kit and kit:FindFirstChild("Core")
	local mod = core and core:FindFirstChild("Icons")
	if not mod then
		return nil, "no StudKit Icons"
	end
	local Icons = require(mod) :: any
	local id = Icons[icon]
	if type(id) ~= "string" then
		return nil, `unknown icon key "{icon}"`
	end
	return id, nil
end

return GalleryItems
