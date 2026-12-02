-- StudKit/Components/WorldText
-- Floating text over something in the world (a station, a pad, a chest, a Robux item): a
-- BillboardGui of stacked lines, each white heavy text with a dark tinted stroke and a drop,
-- or a fill from the tier ladder (top tiers hot, Robux items rainbow), on an optional dark strip,
-- with a price line (icon + number) and optional flourish icons either side of the headline.
-- The rules (when floating text, when a sign; sizes, MaxDistance, colour per tier, performance)
-- are docs/STYLE.md 10, "World text".
--
-- A plain builder (no React): call it on the server for what everyone sees, on a client for
-- what is only yours. Rainbow scrolling and distance-aware strokes come from Core/World's ONE
-- client driver: call `WorldText.drive()` once on each client.
--
--   local gui = WorldText.new({
--       parent = chestPart, offset = Vector3.new(0, 7, 0), size = "feature",
--       title = "FREE REWARDS", style = "gold", sub = "04:58", subStyle = "lime",
--   })
--   WorldText.set(gui, "sub", "03:12")                      -- a line's text
--   WorldText.set(gui, "title", { style = "rainbowAnimated" }) -- or its style / visibility

local World = require(script.Parent.Parent.Core.World)
local Color = require(script.Parent.Parent.Core.Color)
local Format = require(script.Parent.Parent.Core.Format)
local Icons = require(script.Parent.Parent.Core.Icons)

local WorldText = {}

export type Line = {
	key: string?, -- the line's name (WorldText.set finds it by this)
	text: string?,
	style: any?, -- World.fill: "white" (default), a text style, a hue / rarity / Color3, { hot = c }, "rainbowAnimated"
	size: number?, -- height relative to the unit (title 1, sub 0.5, top 0.55, price 0.62)
	strip: boolean?, -- a dark see-through band behind it (busy floors, Robux items)
	icon: string?, -- an Icons key / image id left of the text (a price's currency)
	flourish: string?, -- an Icons key / image id on BOTH sides (a zone or feature name)
	visible: boolean?,
}

local function iconId(icon: string?): string?
	if icon == nil or icon == "" then
		return nil
	end
	return (Icons :: any)[icon] or icon
end

-- A price as a line: Robux as Roblox's own glyph inline (never "R$"), anything else as an icon.
function WorldText.priceLine(price: any): Line
	if price.currency == false then
		return { key = "price", text = price.text or "", style = price.style, size = price.size } -- ("FREE")
	end
	local currency = price.currency or "robux"
	if currency == "robux" then
		return { key = "price", text = price.text or (World.robux .. " " .. Format.commas(price.amount or 0)), style = price.style, size = price.size }
	end
	return {
		key = "price",
		text = price.text or Format.short(price.amount or 0),
		icon = currency,
		style = price.style or (if currency == "coin" or currency == "trophy" then "gold" else nil),
		size = price.size,
	}
end

-- props -> the ordered lines (shorthand: priceAbove, top, title, sub, price, note; or `lines`).
local function linesOf(props: any): { Line }
	if props.lines then
		return props.lines
	end
	local out: { Line } = {}
	local price = if props.price then WorldText.priceLine(props.price) else nil
	if price and props.priceAbove then
		table.insert(out, price)
	end
	if props.top then
		table.insert(out, { key = "top", text = props.top, style = props.topStyle, size = World.lineSizes.top })
	end
	if props.title then
		table.insert(out, {
			key = "title",
			text = props.title,
			style = props.style,
			size = 1,
			strip = props.strip,
			flourish = props.flourish,
		})
	end
	if props.sub then
		table.insert(out, { key = "sub", text = props.sub, style = props.subStyle, size = World.lineSizes.sub })
	end
	if price and not props.priceAbove then
		table.insert(out, price)
	end
	if props.note then
		table.insert(out, { key = "note", text = props.note, style = props.noteStyle, size = World.lineSizes.note })
	end
	return out
end

local function sizeOf(line: Line): number
	return line.size or World.lineSizes[line.key or ""] or 1
end

-- The width a line needs (studs): its text, an icon, flourishes, a strip.
local function needs(line: Line, unit: number): number
	local h = sizeOf(line) * unit
	local w = World.textWidth(line.text or "", h)
	if line.icon then
		w += h * 1.2
	end
	if line.flourish then
		w += 2 * h * 1.45
	end
	if line.strip then
		w += 2 * unit
	end
	return w
end

local function paint(label: TextLabel, fill: World.Fill)
	local gradient = label:FindFirstChildOfClass("UIGradient")
	if #fill.stops <= 1 then
		label.TextColor3 = fill.stops[1] or Color3.new(1, 1, 1)
		if gradient then
			gradient:Destroy()
		end
		return
	end
	label.TextColor3 = Color3.new(1, 1, 1)
	if not gradient then
		gradient = Instance.new("UIGradient")
		gradient.Parent = label
	end
	local g = gradient :: UIGradient
	g.Rotation = fill.rotation
	if fill.animate then
		g.Color = Color.cycleSequence(fill.stops, 0)
		g:SetAttribute("WorldAnimate", fill.animate)
	else
		g.Color = Color.sequenceOf(fill.stops)
		g:SetAttribute("WorldAnimate", nil)
	end
end

local function stroke(label: TextLabel, color: Color3, share: number)
	local s = label:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	s.Color = color
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Thickness = 2.5
	s:SetAttribute("WorldShare", share) -- (the driver: thickness = World.strokeRatio x share x the label's px)
	s.Parent = label
end

-- Lay a line's pieces out across the label's width W (studs): text centred, its icon left of
-- it, flourishes either side, the strip behind.
local function layout(row: Frame, line: Line, W: number, unit: number)
	local h = sizeOf(line) * unit
	local textW = World.textWidth(line.text or "", h)
	local iconW = if line.icon then h * 1.2 else 0
	local group = textW + iconW
	local left = (W - group) / 2 -- (studs from the label's left edge)
	local text = row:FindFirstChild("Text") :: TextLabel
	local drop = row:FindFirstChild("Drop") :: TextLabel
	for _, label in { text, drop } do
		if line.icon then
			label.Size = UDim2.fromScale(math.min(1, textW * 1.08 / W), 1)
			label.Position = UDim2.fromScale((left + iconW) / W, if label == drop then World.dropRatio else 0)
			label.TextXAlignment = Enum.TextXAlignment.Left
		else
			label.Size = UDim2.fromScale(1, 1)
			label.Position = UDim2.fromScale(0, if label == drop then World.dropRatio else 0)
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	local icon = row:FindFirstChild("Icon") :: ImageLabel?
	if icon then
		icon.Size = UDim2.fromScale(h * 1.05 / W, 1.05)
		icon.Position = UDim2.fromScale((left + h * 0.525) / W, 0.5)
	end
	for side, name in { [-1] = "FlourishL", [1] = "FlourishR" } do
		local f = row:FindFirstChild(name) :: ImageLabel?
		if f then
			local d = textW / 2 + h * 0.75
			f.Size = UDim2.fromScale(h * 1.25 / W, 1.25)
			f.Position = UDim2.fromScale(0.5 + side * d / W, 0.5)
		end
	end
	local strip = row:FindFirstChild("Strip") :: Frame?
	if strip then
		strip.Size = UDim2.fromScale(math.min(1, (textW + 2 * unit) / W), 1.12)
	end
end

local function image(row: Frame, name: string, id: string): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.BackgroundTransparency = 1
	i.Image = id
	i.ScaleType = Enum.ScaleType.Fit
	i.ZIndex = 4
	i.Parent = row
	return i
end

local function buildRow(gui: BillboardGui, line: Line, index: number, y: number, H: number, W: number, unit: number, theme: any)
	local h = sizeOf(line) * unit
	local fill = World.fill(line.style, theme)
	local row = Instance.new("Frame")
	row.Name = line.key or ("Line" .. index)
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromScale(0, y / H)
	row.Size = UDim2.fromScale(1, h / H)
	row.LayoutOrder = index
	row.Visible = line.visible ~= false
	row:SetAttribute("WorldLineSize", sizeOf(line))
	if line.strip then
		local strip = Instance.new("Frame")
		strip.Name = "Strip"
		strip.AnchorPoint = Vector2.new(0.5, 0.5)
		strip.Position = UDim2.fromScale(0.5, 0.5)
		strip.BackgroundColor3 = Color3.new(0, 0, 0)
		strip.BorderSizePixel = 0
		strip.ZIndex = 1
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.16, 0.42),
			NumberSequenceKeypoint.new(0.84, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = strip
		strip.Parent = row
	end
	for _, name in { "Drop", "Text" } do
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Text = line.text or ""
		label.TextScaled = true
		label.FontFace = World.font(theme)
		label.ZIndex = if name == "Drop" then 2 else 3
		if name == "Drop" then
			label.TextColor3 = fill.stroke
		else
			paint(label, fill)
		end
		stroke(label, fill.stroke, h / H)
		label.Parent = row
	end
	if line.icon then
		image(row, "Icon", iconId(line.icon) :: string)
	end
	if line.flourish then
		local id = iconId(line.flourish) :: string
		image(row, "FlourishL", id)
		image(row, "FlourishR", id)
	end
	layout(row, line, W, unit)
	row.Parent = gui
	return row
end

--[[
	WorldText.new(props) -> BillboardGui (tagged World.TAG). props:
	  parent        where the gui goes (a BasePart / Attachment is also its Adornee)
	  adornee       another Adornee
	  name          default "WorldText"
	  offset        Vector3 studs (StudsOffsetWorldSpace)
	  size          "station" (default) | "feature" | "zone" (World.sizes) or the unit in studs
	  lines         { Line } in order, or the shorthand:
	    top, topStyle         a small line over the headline ("Return", a name)
	    title, style          the headline (strip = true, flourish = icon)
	    sub, subStyle         a smaller line under it ("Train while not moving!")
	    price                 { amount, currency = "robux" | "trophy" | "coin" | icon, text?, style? }
	                          (currency = false: just its text, e.g. "FREE")
	                          (priceAbove = true puts it on top)
	    note, noteStyle       a last small line
	  width         studs (a minimum; default: the widest line); maxWidth: a cap for rows of
	                stations (a longer line shrinks, never under the row's spacing)
	  maxDistance   studs (default: by size); alwaysOnTop (default false; only things that
	                must read through walls); minPx: a pixel floor for the headline (lone
	                features only; rows of stations scale with the world)
	  theme         a resolved theme (default: the game's GameTheme)
]]
function WorldText.new(props: any): BillboardGui
	local theme = World.theme(props.theme)
	local preset = World.sizes[props.size or "station"] or World.sizes.station
	local unit = if type(props.size) == "number" then props.size else preset.unit
	local lines = linesOf(props)
	local H, W = 0, props.width or 0
	for _, line in lines do
		H += sizeOf(line) * unit
		W = math.max(W, needs(line, unit) * 1.08 + 0.4 * unit)
	end
	if props.maxWidth and not props.width then
		W = math.min(W, props.maxWidth) -- (a long line shrinks to fit: neighbours in a row never overlap)
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = props.name or "WorldText"
	local minPx = props.minPx or 0
	gui.Size = UDim2.new(W, minPx * W / unit, H, minPx * H / unit)
	gui.StudsOffsetWorldSpace = props.offset or Vector3.zero
	gui.LightInfluence = 0
	gui.AlwaysOnTop = props.alwaysOnTop == true
	gui.MaxDistance = props.maxDistance or (if type(props.size) == "number" then unit * 42 else preset.maxDistance)
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	if props.adornee then
		gui.Adornee = props.adornee
	end
	gui:SetAttribute("WorldUnit", unit)
	gui:SetAttribute("WorldW", W)
	gui:SetAttribute("WorldRev", 0)
	local y = 0
	for i, line in lines do
		buildRow(gui, line, i, y, H, W, unit, theme)
		y += sizeOf(line) * unit
	end
	gui:AddTag(World.TAG)
	gui.Parent = props.parent
	return gui
end

--[[
	WorldText.set(gui, key, patch) changes one line in place (no rebuild; the label keeps its
	size, so give it a `width` up front if its text grows a lot). patch: a string (the text)
	or { text?, style?, visible?, icon? }. A price line takes { price = {...} } too.
]]
function WorldText.set(gui: BillboardGui, key: string, patch: any)
	local row = gui:FindFirstChild(key) :: Frame?
	if not row then
		return
	end
	if type(patch) == "string" then
		patch = { text = patch }
	end
	if patch.price then
		local p = WorldText.priceLine(patch.price)
		patch = table.clone(patch)
		patch.text, patch.icon = p.text, p.icon
		patch.style = if patch.style ~= nil then patch.style else p.style
	end
	local text = row:FindFirstChild("Text") :: TextLabel
	local drop = row:FindFirstChild("Drop") :: TextLabel
	if patch.visible ~= nil then
		row.Visible = patch.visible
	end
	if patch.text ~= nil then
		text.Text = patch.text
		drop.Text = patch.text
	end
	if patch.style ~= nil then
		local fill = World.fill(patch.style)
		paint(text, fill)
		drop.TextColor3 = fill.stroke
		for _, label in { text, drop } do
			local s = label:FindFirstChildOfClass("UIStroke")
			if s then
				s.Color = fill.stroke
			end
		end
		gui:SetAttribute("WorldRev", (gui:GetAttribute("WorldRev") or 0) + 1)
	end
	local icon = row:FindFirstChild("Icon") :: ImageLabel?
	if patch.icon ~= nil and icon then
		icon.Image = iconId(patch.icon) or ""
	end
	if patch.text ~= nil or patch.icon ~= nil then
		local unit = gui:GetAttribute("WorldUnit") or 2.6
		local line: Line = {
			text = text.Text,
			size = row:GetAttribute("WorldLineSize"),
			icon = if icon then icon.Image else nil,
			flourish = if row:FindFirstChild("FlourishL") then "x" else nil,
			strip = row:FindFirstChild("Strip") ~= nil,
		}
		layout(row, line, gui:GetAttribute("WorldW") or 10, unit)
	end
end

-- Start the client driver (rainbow scrolling, distance-aware strokes). Once per client.
WorldText.drive = World.drive

return WorldText
