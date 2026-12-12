--!nocheck
--[[
	The Dev Gallery's contact sheet (catalog devgallery, CAPTURE.md), from the game folder:
		lune run tools/gallery/sheet -- --video <page 1 .mp4> --video <page 2 .mp4> ...

	The tour (DevHook "galleryTour", value = the page) films 12 items a page: red slate, item 1,
	red slate, item 2, ..., red slate; Studio's video_capture records each page (30 s at most).
	Give the recordings in page order. This finds the slates in each (8x8 frames at 30 fps),
	keeps one frame per item 70% into its hold, crops it to the game view (the slate's red
	rectangle, when the recording is a whole window), and tiles the frames into sheets:
	  <out>/frames/NNN.png    one per item, in GalleryItems.list() order (NNN = its number)
	  <out>/sheet-K.png       4 x 3 frames a sheet
	  <out>/index.md          number -> id, name, kind, icon; and what the reviewer looks for
	Options: --out DIR (.qa/gallery), --per-sheet 12.
	Needs ffmpeg and ffprobe on PATH. First line: "sheet: ...".
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local Checks = require("../lib/Checks")
local Loader = require("../lib/Loader")

local opts = { out = ".qa/gallery", perSheet = 12, videos = {} }
local i = 1
local args = process.args
while i <= #args do
	local a = args[i]
	if a == "--video" then
		table.insert(opts.videos, args[i + 1])
		i += 1
	elseif a == "--out" then
		opts.out = args[i + 1]
		i += 1
	elseif a == "--per-sheet" then
		opts.perSheet = math.max(1, tonumber(args[i + 1]) or 12)
		i += 1
	elseif a ~= "--" then
		print(`sheet: unknown option {a}`)
		process.exit(2)
	end
	i += 1
end

local shared = Checks.sharedTree()
local feature = shared.Features:FindFirstChild("devgallery")
if not feature then
	print("sheet: devgallery isn't installed (lune run add devgallery)")
	process.exit(2)
end
local GalleryItems = Loader.require(feature.GalleryItems)
local GallerySheet = Loader.require(feature.GallerySheet)
local items = GalleryItems.list()

local function mkdir(path: string)
	local acc = ""
	for part in string.gmatch(string.gsub(path, "\\", "/"), "[^/]+") do
		acc = if acc == "" then part else acc .. "/" .. part
		if not string.match(acc, "^%a:$") and not fs.isDir(acc) then
			fs.writeDir(acc)
		end
	end
end

local function ffmpeg(args: { string }): any
	local res = process.exec("ffmpeg", args)
	if not res.ok then
		print(`sheet: ffmpeg failed ({res.code}): {string.sub(res.stderr or "", -800)}`)
		process.exit(1)
	end
	return res
end

mkdir(opts.out)

---------------------------------------------------------------- the holds, page by page
if #opts.videos == 0 then
	print("sheet: give the tour's recordings, in page order: --video FILE [--video FILE ...]")
	process.exit(2)
end
local FPS = 30
-- { video, hold, crop? } per item, in order across the pages
local found = {}
local perVideo = {}
for _, video in opts.videos do
	if not fs.isFile(video) then
		print(`sheet: no file {video}`)
		process.exit(2)
	end
	local raw = ffmpeg({ "-v", "error", "-i", video, "-vf", `fps={FPS},scale=8:8:flags=area`, "-f", "rawvideo", "-pix_fmt", "rgb24", "-" })
	local mask = GallerySheet.slateMask(raw.stdout, 8, 8)
	local holds = GallerySheet.holds(mask, FPS)
	if #holds == 0 then
		print(`sheet: no slates found in {video} ({#mask} frames): was the tour in the recording?`)
		process.exit(1)
	end
	-- the game view: the red rectangle of a full-size slate frame (3 frames before the first hold)
	local probe = process.exec("ffprobe", { "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", video })
	local W, H = string.match(probe.stdout or "", "(%d+),(%d+)")
	W, H = tonumber(W), tonumber(H)
	local crop = nil
	if W and H then
		local t = math.max(0, (holds[1][1] - 4) / FPS)
		local frame = ffmpeg({ "-v", "error", "-ss", string.format("%.3f", t), "-i", video, "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-" })
		local x, y, w, h = GallerySheet.redBox(frame.stdout, W, H)
		if x and w > 100 and h > 100 and (w < W - 1 or h < H - 1) then
			crop = `crop={w}:{h}:{x}:{y}`
		end
	end
	table.insert(perVideo, `  {video}: {#holds} items{if crop then " (" .. crop .. ")" else ""}`)
	for _, hold in holds do
		table.insert(found, { video = video, hold = hold, crop = crop })
	end
end

---------------------------------------------------------------- the frames and the sheets
mkdir(opts.out .. "/frames")
for _, name in fs.readDir(opts.out .. "/frames") do
	fs.removeFile(opts.out .. "/frames/" .. name)
end
local files = {}
for k, f in found do
	if k > #items then
		break
	end
	local file = string.format("frames/%03d.png", k)
	local vf = if f.crop then f.crop .. ",scale=960:-2" else "scale=960:-2"
	ffmpeg({ "-y", "-v", "error", "-ss", string.format("%.3f", GallerySheet.pick(f.hold, FPS)), "-i", f.video, "-frames:v", "1", "-vf", vf, opts.out .. "/" .. file })
	files[k] = file
end
for _, name in fs.readDir(opts.out) do
	if string.match(name, "^sheet%-%d+%.png$") then
		fs.removeFile(opts.out .. "/" .. name)
	end
end
local made = math.min(#found, #items)
local sheets = 0
local per = opts.perSheet
local cols = math.min(4, per)
local rows = math.ceil(per / cols)
for first = 1, made, per do
	sheets += 1
	local count = math.min(per, made - first + 1)
	ffmpeg({
		"-y", "-v", "error", "-start_number", tostring(first), "-i", opts.out .. "/frames/%03d.png",
		"-vf", `trim=end_frame={count},scale=480:-2,tile={cols}x{rows}:padding=6:color=0x101317`,
		"-update", "1", "-frames:v", "1", opts.out .. `/sheet-{sheets}.png`,
	})
end
fs.writeFile(opts.out .. "/index.md", GallerySheet.index(items, files))

local ok = #found == #items
print(`sheet: {made} of {#items} items, {sheets} sheet(s) in {opts.out}{if ok then "" else ` (WARN: {#found} items in the recordings, {#items} registered: a page missing or a slate missed)`}`)
for _, line in perVideo do
	print(line)
end
print("TODO for the agent: hand the sheets (not index.md) to a fresh subagent with the review prompt in")
print("  src/features/devgallery/CAPTURE.md; then compare its names with index.md and fix every mismatch")
process.exit(if ok then 0 else 1)
