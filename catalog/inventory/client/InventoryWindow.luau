--[[
	The Inventory window (manifest `windows.inventory`; the left nav's Items). Everything the
	player owns in one grid (Shared InventoryMath.all: the inventory's items and, with `pets`
	installed, every pet), tabs by kind in the header (All / Items / Pets), and a detail panel
	for the selected one (its card, rarity, level; a pet's "Open Pets" goes to the Pets window).
	StudKit MENUS M3 (master + detail), the shape of DigPower's inventory windows.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ScrollGrid = require(StudKit.Components.ScrollGrid)
local ItemCell = require(StudKit.Components.ItemCell)
local MasterDetail = require(StudKit.Components.MasterDetail)
local DetailPanel = require(StudKit.Components.DetailPanel)
local Tabs = require(StudKit.Components.Tabs)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local InventoryMath = require(Shared.Features.inventory.InventoryMath)
local InventoryConfig = require(Shared.Features.inventory.InventoryConfig)
local Features = require(Shared.Core.Features)
local Loc = require(Shared.Core.Loc)

local e = React.createElement

local COLUMNS, GAP = 4, 10
local EMPTY = { Inventory = { NextId = 1, Items = {} }, Passes = {} }

-- a pet's 3D art when `pets` is installed (else its icon)
local PetArt = nil
do
	local pets = Shared:FindFirstChild("Features") and Shared.Features:FindFirstChild("pets")
	local mod = pets and pets:FindFirstChild("PetArt")
	if mod then
		PetArt = require(mod)
	end
end

local NAMES = {}
for _, it in InventoryConfig.items do
	table.insert(NAMES, it.name)
end

local function art(it: any): any
	if it.pet and PetArt then
		return PetArt.image(it.pet)
	end
	return it.icon or "inventory"
end

return function(props: any)
	local save = props.save or EMPTY
	if type(save.Inventory) ~= "table" then
		save = EMPTY
	end
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local size = MenuLayout.windowRect(theme.layout, "M", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, {}).main
	local masterW = math.floor(main.w * (1 - 0.32) - theme.space.lg / 2)
	local _, cellW = MenuLayout.readableColumns(masterW, COLUMNS, GAP, GAP, theme.preset.scroll.thickness, sc.scale, NAMES)
	local cell = Vector2.new(cellW, math.floor(cellW * 1.04))
	local kind, setKind = React.useState("All")
	local selected, setSelected = React.useState(nil :: string?)

	local all = InventoryMath.all(save)
	local kinds = InventoryMath.kinds(all)
	if kind ~= "All" and not table.find(kinds, kind) then
		kind = "All"
	end
	local list = InventoryMath.filter(all, kind)
	local sel = nil
	for _, it in list do
		if it.id == selected then
			sel = it
		end
	end
	sel = sel or list[1]

	local cells = {}
	for _, it in list do
		table.insert(cells, e(ItemCell, {
			key = it.id,
			size = cell,
			name = it.name,
			image = art(it),
			rarity = it.rarity,
			stat = if it.stat then { icon = "coin", text = it.stat } elseif (it.level or 1) > 1 then { icon = "star", text = Loc.t("inventory.lv", { n = tostring(it.level) }) } else nil,
			checked = it.equipped == true,
			selected = sel ~= nil and it.id == sel.id,
			selectedVariant = "cyan",
			onActivated = function()
				setSelected(it.id)
			end,
		}))
	end

	local detail = nil
	if sel then
		local stats = { { icon = "star", text = sel.rarity or "Common", variant = "purple" } }
		if (sel.level or 1) > 1 then
			table.insert(stats, { icon = "rebirth", text = Loc.t("inventory.level", { n = tostring(sel.level) }), variant = "cyan" })
		end
		if sel.stat then
			table.insert(stats, { icon = "coin", text = sel.stat, variant = "gold" })
		end
		detail = e(DetailPanel, {
			title = sel.name,
			card = e(ItemCell, { name = sel.name, image = art(sel), rarity = sel.rarity, checked = sel.equipped == true, hideName = true, size = Vector2.new(176, 182) }),
			cardHeight = 196,
			stats = stats,
			actions = if sel.kind == "Pets" and Features.has("pets")
				then { { text = "Open Pets", variant = "info", onActivated = function()
					props.open("pets")
				end } }
				else {},
		})
	end

	local tabItems = { { id = "All", label = "All" } }
	for _, k in kinds do
		table.insert(tabItems, { id = k, label = k })
	end

	return e(Window, {
		title = "Inventory",
		icon = "inventory",
		headerVariant = "orange",
		size = "M",
		onClose = props.onClose,
		headerContent = if #kinds > 1
			then e(Tabs, { items = tabItems, selected = kind, placement = "header", onSelect = function(id)
				setKind(id)
				setSelected(nil)
			end })
			else nil,
		empty = if #all == 0 then { icon = "inventory", text = "Nothing here yet" } else nil,
	}, {
		Layout = e(MasterDetail, {
			master = e(ScrollGrid, { items = cells, cell = cell, gap = GAP, padding = GAP, align = Enum.HorizontalAlignment.Left }),
			detail = detail,
		}),
	})
end
