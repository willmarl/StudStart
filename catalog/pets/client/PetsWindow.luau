--[[
	The Pets window (manifest `windows.pets`; the left nav's Pets). Ported from HarvestHex's Pets
	inventory (StudKit MENUS M3): header chips "2/3" out and "5/50" kept (each "+" prompts its
	pass), the pet cells (equipped first, then rarest; each its 3D model via Shared PetArt), the
	detail panel (Equip / Unequip, Delete with a confirm) and Equip Best / Unequip All under the
	grid. Props (docs/CONTRACT.md "Windows"): { onClose, open, push, save, settings, arg }.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local ScrollGrid = require(StudKit.Components.ScrollGrid)
local ItemCell = require(StudKit.Components.ItemCell)
local MasterDetail = require(StudKit.Components.MasterDetail)
local DetailPanel = require(StudKit.Components.DetailPanel)
local ActionBar = require(StudKit.Components.ActionBar)
local Provider = require(StudKit.Core.Provider)
local MenuLayout = require(StudKit.Core.MenuLayout)
local Remotes = require(Shared.Core.Remotes)
local Loc = require(Shared.Core.Loc)
local PetMath = require(Shared.Features.pets.PetMath)
local PetConfig = require(Shared.Features.pets.PetConfig)
local PetArt = require(Shared.Features.pets.PetArt)

local e = React.createElement

local COLUMNS, GAP = 4, 10

local NAMES = {}
for _, p in PetConfig.pets do
	table.insert(NAMES, p.name)
end

local EMPTY = { Pets = { NextId = 1, List = {}, Equipped = {} }, Passes = {} }

return function(props: any)
	local save = props.save or EMPTY
	if type(save.Pets) ~= "table" then
		save = EMPTY
	end
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local size = MenuLayout.windowRect(theme.layout, "M", sc).size
	local main = MenuLayout.windowRegions(size, theme.preset.window, {}).main
	local masterW = math.floor(main.w * (1 - 0.32) - theme.space.lg / 2)
	local _, cellW = MenuLayout.readableColumns(masterW, COLUMNS, GAP, GAP, theme.preset.scroll.thickness, sc.scale, NAMES)
	local cell = Vector2.new(cellW, math.floor(cellW * 1.04))
	local selected, setSelected = React.useState(nil :: number?)
	local busy, setBusy = React.useState(false)
	local slots = PetMath.slots(save)
	local out = #save.Pets.Equipped
	local full = out >= slots
	local storage = PetMath.storage(save)
	local kept = #save.Pets.List

	-- equipped first, then rarest, then newest
	local list = table.clone(save.Pets.List)
	table.sort(list, function(a, b)
		local ea, eb = table.find(save.Pets.Equipped, a.Id) ~= nil, table.find(save.Pets.Equipped, b.Id) ~= nil
		if ea ~= eb then
			return ea
		end
		local ra, rb = PetMath.rank(a.Kind), PetMath.rank(b.Kind)
		return if ra ~= rb then ra > rb else a.Id > b.Id
	end)
	local sel = nil
	for _, p in list do
		if p.Id == selected then
			sel = p
		end
	end
	sel = sel or list[1]

	-- a pass's "+" (or "you have it")
	local function pass(key: string, ownedText: string)
		return function()
			if save.Passes and save.Passes[key] then
				props.push({ kind = "info", text = ownedText })
				return
			end
			task.spawn(function()
				local res = Remotes.Function("StorePrompt"):InvokeServer(key)
				if type(res) == "table" and not res.Ok then
					props.push({ kind = "error", text = res.Reason or "Try again" })
				end
			end)
		end
	end

	local function act(remote: string, ...: any)
		local args = table.pack(...)
		if sel then
			setSelected(sel.Id) -- (keeps the selection on the same pet after the list re-sorts)
		end
		setBusy(true)
		task.spawn(function()
			local ok, res = pcall(function()
				return Remotes.Function(remote):InvokeServer(table.unpack(args, 1, args.n))
			end)
			setBusy(false)
			if not ok or type(res) ~= "table" then
				props.push({ kind = "error", text = "Try again" })
			elseif not res.Ok then
				props.push({ kind = "error", text = res.Reason or "Try again" })
			end
		end)
	end

	local cells = {}
	for _, p in list do
		local d = PetConfig.byId[p.Kind]
		table.insert(cells, e(ItemCell, {
			key = "P" .. p.Id,
			size = cell,
			name = d.name,
			image = PetArt.image(p.Kind),
			rarity = d.rarity,
			stat = { icon = "coin", text = PetMath.boostText(d.boost or 0) },
			checked = table.find(save.Pets.Equipped, p.Id) ~= nil,
			selected = sel ~= nil and p.Id == sel.Id,
			selectedVariant = "cyan",
			onActivated = function()
				setSelected(p.Id)
			end,
		}))
	end

	local detail = nil
	if sel then
		local d = PetConfig.byId[sel.Kind]
		local isOut = table.find(save.Pets.Equipped, sel.Id) ~= nil
		detail = e(DetailPanel, {
			title = d.name,
			card = e(ItemCell, { name = d.name, image = PetArt.image(sel.Kind), rarity = d.rarity, checked = isOut, hideName = true, size = Vector2.new(176, 182) }),
			cardHeight = 196,
			stats = { { icon = "coin", text = PetMath.boostText(d.boost or 0), variant = "gold" } },
			actions = {
				if isOut
					then { text = "Unequip", variant = "danger", keyCode = Enum.KeyCode.E, disabled = busy, onActivated = function()
						act("EquipPet", sel.Id)
					end }
					else { text = "Equip", keyCode = Enum.KeyCode.E, disabled = full or busy, reason = if full then Loc.t("pets.slotsFull", { out = tostring(out), slots = tostring(slots) }) else nil, onDisabledActivated = function()
						if full then
							pass("PetSlots", "Unequip one first")()
						end
					end, onActivated = function()
						act("EquipPet", sel.Id)
					end },
			},
			destructive = { text = "Delete", confirm = Loc.t("pets.deleteConfirm", { pet = d.name }), onActivated = function()
				setSelected(nil)
				act("DeletePets", { sel.Id })
			end },
		})
	end

	return e(Window, {
		title = "Pets",
		icon = "pets",
		headerVariant = "purple",
		size = "M",
		onClose = props.onClose,
		chips = {
			{ icon = "pets", text = `{out}/{slots}`, warn = full, tooltip = "Pets out", onPlus = pass("PetSlots", "You have +2 Pet Slots") },
			{ icon = "inventory", text = `{kept}/{storage}`, warn = kept >= storage, tooltip = "Pets kept", onPlus = pass("PetStorage", "You have +50 Pet Storage") },
		},
		empty = if #list == 0 then { icon = "pets", text = "No pets yet" } else nil,
	}, {
		Layout = e(MasterDetail, {
			master = e(ScrollGrid, { items = cells, cell = cell, gap = GAP, padding = GAP, align = Enum.HorizontalAlignment.Left }),
			detail = detail,
			footer = e(ActionBar, {
				size = "md",
				gap = 16,
				actions = {
					{ text = "Equip Best", keyCode = Enum.KeyCode.Q, disabled = busy, onActivated = function()
						act("EquipBestPets")
					end },
					{ text = "Unequip All", variant = "info", disabled = busy or out == 0, onActivated = function()
						act("UnequipPets")
					end },
				},
			}),
		}),
	})
end
