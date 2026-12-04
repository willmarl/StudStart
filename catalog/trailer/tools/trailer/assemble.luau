--!nocheck
--[[
	The trailer assembler (the vault's Launch/Trailer.md "Assembling"), brought by the catalog
	feature `trailer`. It reads the game's shot list (src/features/trailer/shared/TrailerShots)
	and cuts the recordings at their red slates. Run it from the game folder, after the final
	name (Gate D): the title and end cards are drawn from Config/Game.luau's name (or --name).

	  lune run tools/trailer/assemble -- --clips DIR --music track.ogg --music-drop 2.024
	  lune run tools/trailer/assemble -- --reel build/trailer/reel.mkv --contact      (one recording of
	        every shot, the director's TrailerReel: split at its slates, a contact sheet per shot)
	  lune run tools/trailer/assemble -- --clips DIR --trim-only          (trimmed shots only)
	  lune run tools/trailer/assemble -- --placeholders --cut Short       (an animatic, no clips)
	  lune run tools/trailer/assemble -- --clips DIR --cut Full --no-vertical --brand-only
	        --music bgm.ogg --music-start 12 --game-volume 1 --music-volume 0.7   (the video slot)

	Options:
	  --clips DIR        the recordings: files named by shot code first (S01_Start.mkv,
	                     "S01 take2.mkv"); the newest file per code wins
	  --reel FILE        one recording of several shots back to back (TrailerReel); its shots in
	                     order are --reel-shots (default: every shot of the list). Several --reel
	                     FILE --reel-shots ... pairs may be given; --clips files win over a reel's
	  --reel-shots IDS   S01,S02,... (the ids the reel filmed, in order)
	  --out DIR          default build/trailer (git-ignored)
	  --cut Full|Short|All   default All (the 40 s and the 15 s cuts)
	  --no-vertical      skip the 9:16 versions
	  --music FILE --music-drop S   the track and where its drop is (s): it lands at DROP_AT (1.5 s)
	  --music-start S    instead of --music-drop: start the track at S (the video-slot cut)
	  --game-volume V    the recordings' own sound (default 0.35; 1 = the in-game balance)
	  --music-volume V   default 1
	  --brand-only       the cards show only the name (no "PLAY NOW ON ROBLOX"), CRF 21
	  --placeholders     a dark card with the shot's code and caption for every missing clip
	  --trim-only        write out/trim/Sxx.mp4 per found shot and stop
	  --contact          write out/contact/Sxx.png per found shot (8 frames from the slate drop:
	                     the lead-in ran? the beat landed inside the cut?) and stop
	  --name TEXT        the card's name (default: Config/Game.luau's, CamelCase spaced)
	  --font FILE        a bold TTF (default Arial Bold on Windows, DejaVu Sans Bold elsewhere).
	                     drawtext always gets this explicit fontfile: ffmpeg's fontconfig default
	                     has no font on Windows
	  --dry-run          print the ffmpeg commands, run nothing (slates still read from clips)

	Each shot: TrailerMath.slateMask over 8x8 RGB frames at 60 fps finds the red slates,
	TrailerMath.findShot (findShots for a reel) the shot between them; the cut takes the shot's
	`dur` from its first frame, scales / crops to 1920x1080 (or 9:16 at the shot's `focus`),
	60 fps, a white flash at a section change, the caption rising into the top band (under the
	HUD's top buttons in a shot that shows the HUD). TrailerMath.timeline orders the cut; the
	music's drop lands at TrailerShots.DROP_AT; the mix is normalised to -14 LUFS, the last second
	fades. Needs ffmpeg and ffprobe on PATH.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Shots = require("../../src/features/trailer/shared/TrailerShots")
local TrailerMath = require("../../src/features/trailer/shared/TrailerMath")

local FPS = 60
local W, H = 1920, 1080
local CARD_BG = "0x14161c"

---------------------------------------------------------------- arguments
local opts = { cut = "All", out = "build/trailer", gameVolume = 0.35, musicVolume = 1, reels = {} }
do
	local args = process.args
	local i = 1
	local function take()
		i += 1
		return args[i]
	end
	while i <= #args do
		local a = args[i]
		if a == "--" then
			-- (`lune run tools/trailer/assemble -- ...`: the separator is not an option)
		elseif a == "--clips" then
			opts.clips = take()
		elseif a == "--reel" then
			table.insert(opts.reels, { file = take() })
		elseif a == "--reel-shots" then
			local r = opts.reels[#opts.reels]
			if not r then
				print("--reel-shots follows its --reel FILE")
				process.exit(2)
			end
			r.ids = {}
			for id in string.gmatch(take() or "", "[^,%s]+") do
				table.insert(r.ids, id)
			end
		elseif a == "--out" then
			opts.out = take()
		elseif a == "--cut" then
			opts.cut = take()
		elseif a == "--no-vertical" then
			opts.noVertical = true
		elseif a == "--music" then
			opts.music = take()
		elseif a == "--music-drop" then
			opts.musicDrop = tonumber(take())
		elseif a == "--music-start" then
			opts.musicStart = tonumber(take())
		elseif a == "--game-volume" then
			opts.gameVolume = tonumber(take()) or opts.gameVolume
		elseif a == "--music-volume" then
			opts.musicVolume = tonumber(take()) or opts.musicVolume
		elseif a == "--brand-only" then
			opts.brandOnly = true
		elseif a == "--placeholders" then
			opts.placeholders = true
		elseif a == "--trim-only" or a == "--trim" then
			opts.trimOnly = true
		elseif a == "--contact" then
			opts.contact = true
		elseif a == "--name" then
			opts.name = take()
		elseif a == "--font" then
			opts.font = take()
		elseif a == "--dry-run" then
			opts.dryRun = true
		elseif a == "--help" or a == "-h" then
			print("see the header of tools/trailer/assemble.luau")
			process.exit(0)
		else
			print(`unknown option {a}`)
			process.exit(2)
		end
		i += 1
	end
end
if not opts.clips and #opts.reels == 0 and not opts.placeholders then
	print("give --clips DIR or --reel FILE (or --placeholders for an animatic)")
	process.exit(2)
end

---------------------------------------------------------------- the name, from Config/Game.luau
local function gameName(): string
	if opts.name then
		return opts.name
	end
	local src = if fs.isFile("src/shared/Config/Game.luau") then fs.readFile("src/shared/Config/Game.luau") else ""
	local n = string.match(src, 'Game%.name%s*=%s*"(.-)"')
	if not n or n == "" then
		-- (the folder's name: the game's)
		n = string.match(string.gsub(process.cwd, "[/\\]+$", ""), "([^/\\]+)$") or "Game"
	end
	-- "MyGame" -> "My Game"
	return (string.gsub(n, "(%l)(%u)", "%1 %2"))
end
local NAME = string.upper(gameName())

local function fontFile(): string
	if opts.font then
		return opts.font
	end
	if process.os == "windows" then
		return "C:/Windows/Fonts/arialbd.ttf"
	elseif process.os == "macos" then
		return "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
	end
	return "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
end
-- a path inside an ffmpeg filter string: forward slashes (a backslash is an escape there) and a
-- drive colon escaped
local function filterPath(path: string): string
	return (string.gsub(string.gsub(path, "\\", "/"), ":", "\\:"))
end
if not opts.dryRun and not fs.isFile(fontFile()) then
	print(`no font at {fontFile()}: give --font <a bold .ttf>`)
	process.exit(2)
end
local FONT = filterPath(fontFile())

---------------------------------------------------------------- running ffmpeg
local function run(program: string, args: { string }): any
	if opts.dryRun and program == "ffmpeg" then
		local shown = {}
		for _, a in args do
			table.insert(shown, if string.find(a, "[%s;%[%]]") then `"{a}"` else a)
		end
		print(program .. " " .. table.concat(shown, " "))
		return { ok = true, stdout = "", stderr = "" }
	end
	local res = process.exec(program, args)
	if not res.ok then
		print(`{program} failed ({res.code}): {string.sub(res.stderr or "", -1500)}`)
		process.exit(1)
	end
	return res
end

local function mkdir(path: string)
	local acc = ""
	for part in string.gmatch(string.gsub(path, "\\", "/"), "[^/]+") do
		acc = if acc == "" then part else acc .. "/" .. part
		if not string.match(acc, "^%a:$") and not fs.isDir(acc) then
			fs.writeDir(acc)
		end
	end
end

local function hasAudio(file: string): boolean
	local res = process.exec("ffprobe", { "-v", "error", "-select_streams", "a", "-show_entries", "stream=index", "-of", "csv=p=0", file })
	return res.ok and string.match(res.stdout or "", "%d") ~= nil
end

---------------------------------------------------------------- the clips and their slates
local function newestPerCode(dir: string): { [string]: string }
	local best, bestT = {}, {}
	for _, n in fs.readDir(dir) do
		local code = string.match(n, "^(S%d%d)")
		local ext = string.lower(string.match(n, "%.(%w+)$") or "")
		if code and (ext == "mkv" or ext == "mp4" or ext == "mov") then
			local path = dir .. "/" .. n
			local meta = fs.metadata(path)
			local t = if meta.modifiedAt then meta.modifiedAt.unixTimestampMillis else 0
			if not bestT[code] or t > bestT[code] then
				best[code], bestT[code] = path, t
			end
		end
	end
	return best
end

-- the slate mask of a recording (8x8 RGB frames at FPS)
local function maskOf(file: string): ({ boolean }?, string?)
	local res = process.exec("ffmpeg", {
		"-v", "error", "-i", file,
		"-vf", `fps={FPS},scale=8:8:flags=area`,
		"-f", "rawvideo", "-pix_fmt", "rgb24", "-",
	})
	if not res.ok then
		return nil, "ffmpeg couldn't read it"
	end
	return TrailerMath.slateMask(res.stdout, 8, 8), nil
end

-- the shot's first frame (s) inside its recording, and how long the shot runs before the end slate
local function findIn(file: string): (number?, number?, string?)
	local mask, err = maskOf(file)
	if not mask then
		return nil, nil, err
	end
	local s0, s1 = TrailerMath.findShot(mask, FPS)
	if not s0 then
		return nil, nil, s1
	end
	return (s0 - 1) / FPS, (s1 - s0) / FPS, nil
end

---------------------------------------------------------------- one segment of the cut
local work = opts.out .. "/work"
mkdir(opts.out)
mkdir(work)

local function vf(vertical: boolean, focus: number): string
	if vertical then
		-- 9:16 at the shot's focus (its subject stays in frame)
		local cw = "trunc(ih*9/16/2)*2"
		return `fps={FPS},crop={cw}:ih:(iw-{cw})*{focus}:0,scale=1080:1920:flags=lanczos,setsar=1`
	end
	return `fps={FPS},scale={W}:{H}:force_original_aspect_ratio=increase:flags=lanczos,crop={W}:{H},setsar=1`
end

-- one line of text in a file (no filter escaping of the words)
local function textFile(text: string, key: string): string
	local path = `{work}/{key}.txt`
	fs.writeFile(path, text)
	return filterPath(path)
end

-- 9:16 wraps a long caption onto two lines at the space nearest the middle (one drawtext per
-- line: ffmpeg's drawtext draws a newline in a text file as a box)
local function captionLines(text: string, vertical: boolean): { string }
	if not vertical or #text <= 14 then
		return { text }
	end
	local mid = math.floor(#text / 2)
	local best = nil
	for i = 1, #text do
		if string.sub(text, i, i) == " " and (best == nil or math.abs(i - mid) < math.abs(best - mid)) then
			best = i
		end
	end
	if not best then
		return { text }
	end
	return { string.sub(text, 1, best - 1), string.sub(text, best + 1) }
end

local function caption(text: string?, key: string, vertical: boolean, ui: string?): string
	if not text or text == "" then
		return ""
	end
	local size = if vertical then 84 else 72
	-- (16:9 with the HUD on screen: its top-right buttons fill the top ~125 px, so the caption
	-- sits under them; a clean shot puts it higher; the 9:16 crop already starts below them)
	local top = if vertical then 260 elseif ui and ui ~= "clean" then 160 else 70
	-- white, uppercase, rising 40 px into the top band over 0.25 s
	local out = ""
	for i, line in captionLines(text, vertical) do
		local y = top + (i - 1) * (size + 14)
		out ..= `,drawtext=fontfile='{FONT}':textfile='{textFile(line, key .. "_" .. i)}':fontcolor=white:fontsize={size}`
			.. `:borderw=4:bordercolor=black@0.55:x=(w-text_w)/2:y={y}+40*max(0\\,1-t/0.25)`
			.. `:alpha='min(1\\,t/0.25)'`
	end
	return out
end

local function flash(on: boolean): string
	return if on then ",fade=t=in:st=0:d=0.14:color=white" else ""
end

local function encodeArgs(): { string }
	return { "-c:v", "libx264", "-preset", "medium", "-crf", if opts.brandOnly then "21" else "17", "-pix_fmt", "yuv420p",
		"-r", tostring(FPS), "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2" }
end

local function shotSegment(item: any, clip: string, at: number, vertical: boolean, out: string)
	local shot = Shots.byId[item.id]
	local args = { "-y", "-v", "error", "-ss", string.format("%.3f", at), "-t", string.format("%.3f", item.dur), "-i", clip }
	local audio = hasAudio(clip)
	if not audio then
		table.insert(args, "-f")
		table.insert(args, "lavfi")
		table.insert(args, "-t")
		table.insert(args, string.format("%.3f", item.dur))
		table.insert(args, "-i")
		table.insert(args, "anullsrc=r=48000:cl=stereo")
	end
	table.insert(args, "-filter_complex")
	table.insert(args, `[0:v]{vf(vertical, shot.focus or 0.5)}{flash(item.flash)}{caption(item.caption, item.id .. (if vertical then "v" else "h"), vertical, shot.ui)}[v];`
		.. (if audio then "[0:a]" else "[1:a]") .. `volume={opts.gameVolume},aresample=48000[a]`)
	for _, a in { "-map", "[v]", "-map", "[a]", "-t", string.format("%.3f", item.dur) } do
		table.insert(args, a)
	end
	for _, a in encodeArgs() do
		table.insert(args, a)
	end
	table.insert(args, out)
	run("ffmpeg", args)
end

local function cardSegment(lines: { string }, dur: number, isFlash: boolean, vertical: boolean, out: string, key: string)
	local w, h = if vertical then 1080 else W, if vertical then 1920 else H
	local draw = ""
	local y0 = h / 2 - (#lines - 1) * 70
	for i, text in lines do
		local size = if i == 1 then (if vertical then 120 else 150) else (if vertical then 60 else 64)
		draw ..= `,drawtext=fontfile='{FONT}':textfile='{textFile(text, key .. "_" .. i)}':fontcolor=white:fontsize={size}`
			.. `:x=(w-text_w)/2:y={math.floor(y0 + (i - 1) * 150)}-text_h/2`
	end
	local args = {
		"-y", "-v", "error",
		"-f", "lavfi", "-t", string.format("%.3f", dur), "-i", `color=c={CARD_BG}:s={w}x{h}:r={FPS}`,
		"-f", "lavfi", "-t", string.format("%.3f", dur), "-i", "anullsrc=r=48000:cl=stereo",
		"-filter_complex", `[0:v]format=yuv420p{flash(isFlash)}{draw}[v]`,
		"-map", "[v]", "-map", "1:a", "-t", string.format("%.3f", dur),
	}
	for _, a in encodeArgs() do
		table.insert(args, a)
	end
	table.insert(args, out)
	run("ffmpeg", args)
end

---------------------------------------------------------------- find every shot
local found = {}
-- the reels first (a --clips file of the same code wins over a reel's take)
for _, r in opts.reels do
	if not fs.isFile(r.file or "") then
		print(`MISS reel {tostring(r.file)}: no such file`)
		process.exit(1)
	end
	local ids = r.ids
	if not ids then
		ids = {}
		for _, s in Shots.list do
			table.insert(ids, s.id)
		end
	end
	local mask, err = maskOf(r.file)
	if not mask then
		print(`MISS reel {r.file}: {err}`)
		process.exit(1)
	end
	local segs = TrailerMath.findShots(mask, FPS)
	if #segs ~= #ids then
		print(`reel {r.file}: {#segs} shots between slates, --reel-shots names {#ids} ({table.concat(ids, ",")}): a shot failed or was stopped (TrailerReelLast says which)`)
		process.exit(1)
	end
	for k, id in ids do
		local s0, s1 = segs[k][1], segs[k][2]
		found[id] = { clip = r.file, at = (s0 - 1) / FPS, len = (s1 - s0) / FPS }
	end
end
local clips = if opts.clips and fs.isDir(opts.clips) then newestPerCode(opts.clips) else {}
for _, s in Shots.list do
	local clip = clips[s.id]
	if clip then
		local at, len, why = findIn(clip)
		if at then
			found[s.id] = { clip = clip, at = at, len = len }
		else
			print(`MISS {s.id}: {clip}: {why}`)
		end
	end
	local f = found[s.id]
	if f then
		if f.len < s.dur then
			print(`WARN {s.id}: the shot runs {string.format("%.2f", f.len)} s between its slates, the cut wants {s.dur} s`)
		end
		print(string.format("%s  %s  in %.2f s, %.2f s long", s.id, f.clip, f.at, f.len))
	elseif not clip and not opts.placeholders then
		print(`MISS {s.id}: no recording ({s.id}_*.mkv in --clips, or a --reel)`)
	end
end

if opts.trimOnly then
	mkdir(opts.out .. "/trim")
	for _, s in Shots.list do
		local f = found[s.id]
		if f then
			shotSegment({ id = s.id, dur = math.min(s.dur + Shots.TAIL, f.len), flash = false }, f.clip, f.at, false, `{opts.out}/trim/{s.id}.mp4`)
		end
	end
	print(`trimmed into {opts.out}/trim`)
	process.exit(0)
end

if opts.contact then
	-- 8 frames from the slate drop, 0.25 s apart, 4 x 2 (frame 1 = the move's first frame)
	mkdir(opts.out .. "/contact")
	for _, s in Shots.list do
		local f = found[s.id]
		if f then
			local span = math.min(2, f.len)
			run("ffmpeg", {
				"-y", "-v", "error", "-ss", string.format("%.3f", f.at), "-t", string.format("%.3f", span), "-i", f.clip,
				"-vf", `fps={8 / span},scale=480:-2,tile=4x2`, "-frames:v", "1", `{opts.out}/contact/{s.id}.png`,
			})
		end
	end
	print(`contact sheets in {opts.out}/contact (one per shot: the first 2 s after the slate drop)`)
	process.exit(0)
end

---------------------------------------------------------------- the cuts
local cuts = if opts.cut == "All" then { "Full", "Short" } else { opts.cut }
local made = {}
for _, cut in cuts do
	local items, total = TrailerMath.timeline(Shots, cut)
	for _, vertical in (if opts.noVertical then { false } else { false, true }) do
		local tag = `{cut}_{if vertical then "9x16" else "16x9"}`
		for k, item in items do
			local seg = string.format("%s/%s_%02d.mp4", work, tag, k)
			if item.kind == "shot" then
				local f = found[item.id]
				if f then
					shotSegment(item, f.clip, f.at, vertical, seg)
				elseif opts.placeholders then
					cardSegment({ item.id, item.caption or "" }, item.dur, item.flash, vertical, seg, `{tag}_{k}`)
				else
					print(`can't cut {tag}: {item.id} has no recording (add it, or --placeholders)`)
					process.exit(1)
				end
			elseif item.kind == "title" then
				-- (the 15 s cut drops the title card: timeline() has none there)
				cardSegment({ NAME }, item.dur, item.flash, vertical, seg, `{tag}_{k}`)
			else
				local lines = if opts.brandOnly then { NAME } else { NAME, "PLAY NOW ON ROBLOX" }
				cardSegment(lines, item.dur, item.flash, vertical, seg, `{tag}_{k}`)
			end
		end
		local listFile = `{work}/{tag}.txt`
		-- (concat lists resolve relative paths against the list's folder: give file names only)
		local rel = {}
		for k in items do
			table.insert(rel, string.format("file '%s_%02d.mp4'", tag, k))
		end
		fs.writeFile(listFile, table.concat(rel, "\n") .. "\n")
		local joined = `{work}/{tag}_joined.mp4`
		run("ffmpeg", { "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", listFile, "-c", "copy", joined })

		-- the mix: the recordings' own sound + the music (its drop on the S01 -> S02 cut)
		local out = `{opts.out}/{string.gsub(gameName(), "%s", "")}_{tag}{if opts.brandOnly then "_brand" else ""}.mp4`
		local args = { "-y", "-v", "error", "-i", joined }
		local filter
		if opts.music then
			local start = opts.musicStart
			local delay = 0
			if not start then
				local drop = opts.musicDrop or Shots.DROP_AT
				start = drop - Shots.DROP_AT
				if start < 0 then
					delay, start = -start, 0
				end
			end
			for _, a in { "-ss", string.format("%.3f", start), "-i", opts.music } do
				table.insert(args, a)
			end
			filter = `[1:a]adelay={math.floor(delay * 1000)}:all=1,volume={opts.musicVolume}[m];`
				.. `[0:a][m]amix=inputs=2:duration=first:normalize=0,`
		else
			filter = "[0:a]"
		end
		filter ..= `loudnorm=I=-14:TP=-1:LRA=11,afade=t=out:st={total - 1}:d=1[a]`
		for _, a in { "-filter_complex", filter, "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-t", tostring(total), out } do
			table.insert(args, a)
		end
		run("ffmpeg", args)
		table.insert(made, out)
	end
end
for _, m in made do
	print("wrote " .. m)
end
print("check the size before handing a cut over: the page video must be under 100 MB")
