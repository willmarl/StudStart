--[[
	The gallery contact sheet's video maths, PURE (the game's tools/gallery/sheet.luau runs it in
	Lune over ffmpeg's raw frames; checks/devgallery tests it on made-up frames). The tour
	(GalleryLayout.tour) is: red slate, item 1, red slate, item 2, ..., red slate. So each item
	is the stretch between two red runs, found in the recording itself, with no clock to match.

	  GallerySheet.isRed(r, g, b) -> boolean    a slate pixel after video compression
	  GallerySheet.slateMask(bytes, w, h) -> { boolean }   per frame of a raw rgb24 stream: its
	                                            middle (the centre half each way) is red
	  GallerySheet.holds(mask, fps) -> { { from, to } }   the stretches between red runs (at
	                                            least 0.1 s of red, at least 0.5 s between), frames,
	                                            1-based, `to` exclusive
	  GallerySheet.pick(hold, fps) -> seconds   the frame to keep: 70% into the hold (the model and
	                                            its icon have drawn; the next slate is not up yet)
	  GallerySheet.redBox(bytes, w, h) -> (x, y, w, h)?   the red rectangle of one full-size slate
	                                            frame: the game view inside a Studio window capture
	                                            (rows and columns more than half red), even sizes
	  GallerySheet.index(items, files) -> string    the sheet's index (markdown) for the reviewer
]]

local GallerySheet = {}

function GallerySheet.isRed(r: number, g: number, b: number): boolean
	return r >= 190 and g <= 70 and b <= 70
end

local function frameIsSlate(bytes: string, at: number, w: number, h: number): boolean
	local x0, x1 = math.floor(w / 4), math.ceil(w * 3 / 4) - 1
	local y0, y1 = math.floor(h / 4), math.ceil(h * 3 / 4) - 1
	for y = y0, y1 do
		for x = x0, x1 do
			local i = at + (y * w + x) * 3
			local r, g, b = string.byte(bytes, i, i + 2)
			if not (r and g and b) or not GallerySheet.isRed(r, g, b) then
				return false
			end
		end
	end
	return true
end

function GallerySheet.slateMask(bytes: string, w: number, h: number): { boolean }
	local size = w * h * 3
	local out = {}
	local at = 1
	while at + size - 1 <= #bytes do
		table.insert(out, frameIsSlate(bytes, at, w, h))
		at += size
	end
	return out
end

function GallerySheet.holds(mask: { boolean }, fps: number): { { number } }
	local need = math.max(2, math.floor(fps * 0.1))
	local long = math.floor(fps * 0.5)
	local runs = {}
	local i, n = 1, #mask
	while i <= n do
		if mask[i] then
			local j = i
			while j + 1 <= n and mask[j + 1] do
				j += 1
			end
			if j - i + 1 >= need then
				table.insert(runs, { i, j })
			end
			i = j + 1
		else
			i += 1
		end
	end
	local out = {}
	for k = 1, #runs - 1 do
		local a, b = runs[k][2] + 1, runs[k + 1][1]
		if b - a >= long then
			table.insert(out, { a, b })
		end
	end
	return out
end

function GallerySheet.pick(hold: { number }, fps: number): number
	local f = hold[1] + (hold[2] - hold[1]) * 0.7
	return (f - 1) / fps
end

function GallerySheet.redBox(bytes: string, w: number, h: number): (number?, number?, number?, number?)
	local function red(x: number, y: number): boolean
		local i = 1 + (y * w + x) * 3
		local r, g, b = string.byte(bytes, i, i + 2)
		return r ~= nil and GallerySheet.isRed(r, g :: number, b :: number)
	end
	local rows, cols = {}, {}
	for y = 0, h - 1 do
		local c = 0
		for x = 0, w - 1 do
			if red(x, y) then
				c += 1
			end
		end
		rows[y] = c
	end
	for x = 0, w - 1 do
		local c = 0
		for y = 0, h - 1 do
			if red(x, y) then
				c += 1
			end
		end
		cols[x] = c
	end
	local maxR, maxC = 0, 0
	for _, c in rows do
		maxR = math.max(maxR, c)
	end
	for _, c in cols do
		maxC = math.max(maxC, c)
	end
	if maxR == 0 then
		return nil
	end
	local y0, y1, x0, x1 = nil, nil, nil, nil
	for y = 0, h - 1 do
		if rows[y] > maxR / 2 then
			y0 = y0 or y
			y1 = y
		end
	end
	for x = 0, w - 1 do
		if cols[x] > maxC / 2 then
			x0 = x0 or x
			x1 = x
		end
	end
	local bw, bh = (x1 :: number) - (x0 :: number) + 1, (y1 :: number) - (y0 :: number) + 1
	return x0, y0, bw - bw % 2, bh - bh % 2
end

function GallerySheet.index(items: { any }, files: { string }): string
	local lines = {
		"# Dev Gallery contact sheet",
		"",
		"One frame per item: its model on the left, on the right the icon the UI shows for it, its",
		"name, id and kind. Review (a fresh subagent, the sheets only, not this table first):",
		"name what each model is; flag a model whose icon shows something else, a primitive model",
		"(a bare block or ball where a real object should be), a model floating or sunk into its",
		"plinth, and a model that is cut off or too small to read.",
		"",
		"| # | id | name | kind | icon | frame |",
		"|---|---|---|---|---|---|",
	}
	for i, it in items do
		table.insert(lines, `| {i} | {it.id} | {it.name} | {it.kind or ""} | {it.icon or "(the model)"} | {files[i] or "MISSING"} |`)
	end
	return table.concat(lines, "\n") .. "\n"
end

return GallerySheet
