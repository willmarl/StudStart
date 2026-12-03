--!nocheck
--[[
	Repo hygiene for the doctor (tools/lib/Doctor): three scans over the game's tracked files
	(`git ls-files`; outside git, every file under the game folder but Packages, build, .tmp,
	node_modules and .git).
	  conflict        a merge left `<<<<<<<` / `=======` / `>>>>>>>` lines (any text file)
	  control-char    a byte below 0x20 other than tab, LF, CR, or DEL (0x7F), in source and docs;
	                  usually a heredoc turned "\a" or "\e" into a real byte
	  private-address a private or CGNAT IPv4 (10/8, 172.16/12, 192.168/16, 100.64/10, which
	                  includes Tailscale) or a `.local` host name, in any text file. Only the file
	                  and line are printed, never the value. The doc examples in ALLOWED pass.
	Each finding goes to add(level, rule, where, fix), like the doctor's own.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Hygiene = {}

-- Never read: assets and binaries, by extension.
local BINARY = {}
for _, e in { "png", "jpg", "jpeg", "gif", "webp", "bmp", "ico", "tga", "psd", "ogg", "mp3", "wav", "flac", "m4a",
	"mp4", "webm", "mov", "avi", "rbxl", "rbxm", "fbx", "glb", "blend", "zip", "gz", "7z", "tar", "rar", "ttf", "otf",
	"woff", "woff2", "pdf", "exe", "dll", "so", "dylib", "bin", "npy", "pt", "safetensors", "ckpt" } do
	BINARY[e] = true
end

-- Source and docs: the files the control-character scan reads (other text files may hold
-- escape bytes on purpose).
local SOURCE = {}
for _, e in { "luau", "lua", "md", "txt", "json", "jsonl", "toml", "yml", "yaml", "csv", "js", "mjs", "cjs", "ts",
	"tsx", "jsx", "py", "ps1", "psm1", "sh", "bat", "cmd", "html", "htm", "css", "svg", "xml", "ini", "cfg",
	"gitignore", "gitattributes", "editorconfig" } do
	SOURCE[e] = true
end

-- Doc examples that may appear anywhere (README snippets, CIDR blocks named by their base).
local ALLOWED = {
	["10.0.0.0"] = true,
	["10.0.0.1"] = true,
	["172.16.0.0"] = true,
	["172.16.0.1"] = true,
	["192.168.0.0"] = true,
	["192.168.0.1"] = true,
	["192.168.1.1"] = true,
	["100.64.0.0"] = true,
	["example.local"] = true,
	["host.local"] = true,
	["name.local"] = true,
}

local SKIP_DIRS = { [".git"] = true, Packages = true, DevPackages = true, ServerPackages = true, node_modules = true, build = true, [".tmp"] = true, [".claude"] = true }
local PER_FILE = 5 -- findings per rule per file before "(+N more lines)"
local MAX_BYTES = 8 * 1024 * 1024

local function ext(path: string): string
	local base = string.match(path, "([^/]+)$") or path
	return string.lower(string.match(base, "%.([^.]+)$") or base)
end

-- The tracked files (git), else every file under the folder; paths relative, with "/".
function Hygiene.files(): ({ string }, string)
	local ok, res = pcall(process.exec, "git", { "ls-files", "-z" })
	if ok and res.ok and res.stdout ~= "" then
		local out = {}
		for path in string.gmatch(res.stdout, "([^%z]+)") do
			if fs.isFile(path) then
				table.insert(out, path)
			end
		end
		return out, "tracked"
	end
	local out = {}
	local function walk(dir: string)
		for _, name in fs.readDir(dir) do
			local full = if dir == "." then name else dir .. "/" .. name
			if fs.isDir(full) then
				if not SKIP_DIRS[name] then
					walk(full)
				end
			else
				table.insert(out, full)
			end
		end
	end
	walk(".")
	table.sort(out)
	return out, "walked"
end

local function lines(text: string): () -> (number?, string?)
	local n, pos = 0, 1
	return function()
		if pos > #text then
			return nil, nil
		end
		local stop = string.find(text, "\n", pos, true)
		local line = string.sub(text, pos, if stop then stop - 1 else #text)
		pos = if stop then stop + 1 else #text + 1
		n += 1
		return n, (string.gsub(line, "\r$", ""))
	end
end

-- Line numbers of conflict blocks (their `<<<<<<<` line) and of stray marker lines.
local function conflicts(text: string): { number }
	if not (string.find(text, "<<<<<<<", 1, true) or string.find(text, ">>>>>>>", 1, true)) then
		return {}
	end
	local found, open, sep = {}, nil, nil
	local function marker(line: string, ch: string): boolean
		local seven = string.rep(ch, 7)
		return string.sub(line, 1, 7) == seven and (#line == 7 or string.sub(line, 8, 8) == " ")
	end
	for n, line in lines(text) do
		if marker(line, "<") then
			if open then
				table.insert(found, open)
			end
			open, sep = n, nil
		elseif line == "=======" then
			if open then
				sep = n
			end
		elseif marker(line, ">") then
			table.insert(found, if open and sep then open else n)
			open, sep = nil, nil
		end
	end
	if open then
		table.insert(found, open)
	end
	return found
end

local CONTROL = "[%z\1-\8\11\12\14-\31\127]"

-- { line, byte } of each line holding a control character (its first one).
local function controls(text: string): { { number } }
	if not string.find(text, CONTROL) then
		return {}
	end
	local found = {}
	for n, line in lines(text) do
		local at = string.find(line, CONTROL)
		if at then
			table.insert(found, { n, string.byte(line, at) })
		end
	end
	return found
end

local function privateIp(a: number, b: number): string?
	if a == 10 then
		return "10/8"
	elseif a == 172 and b >= 16 and b <= 31 then
		return "172.16/12"
	elseif a == 192 and b == 168 then
		return "192.168/16"
	elseif a == 100 and b >= 64 and b <= 127 then
		return "100.64/10 (CGNAT, Tailscale)"
	end
	return nil
end

-- { line, kind } of each line naming a private address (kind says which range, never the value).
local function addresses(text: string): { { any } }
	local hasIp = string.find(text, "%d+%.%d+%.%d+%.%d+")
	local hasLocal = string.find(string.lower(text), "%.local", 1)
	if not hasIp and not hasLocal then
		return {}
	end
	local found = {}
	for n, line in lines(text) do
		local kind
		if hasIp then
			for s, a, b, c, d, e in string.gmatch(line, "()(%d+)%.(%d+)%.(%d+)%.(%d+)()") do
				local before = if s > 1 then string.sub(line, s - 1, s - 1) else ""
				local after, after2 = string.sub(line, e, e), string.sub(line, e + 1, e + 1)
				local bounded = not string.match(before, "[%d%.]") and not string.match(after, "%d") and not (after == "." and string.match(after2, "%d"))
				local na, nb, nc, nd = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
				if bounded and #a <= 3 and #b <= 3 and #c <= 3 and #d <= 3 and nb <= 255 and nc <= 255 and nd <= 255 then
					local range = privateIp(na, nb)
					if range and not ALLOWED[`{na}.{nb}.{nc}.{nd}`] then
						kind = range
						break
					end
				end
			end
		end
		if not kind and hasLocal then
			local low = string.lower(line)
			for host, e in string.gmatch(low, "([%w][%w%-%.]*%.local)()") do
				local after, after2 = string.sub(low, e, e), string.sub(low, e + 1, e + 1)
				local ends = not string.match(after, "[%w_%-]") and not (after == "." and string.match(after2, "[%w_]"))
				local label = string.match(host, "([%w%-]+%.local)$")
				if ends and not ALLOWED[label] then
					kind = ".local host name"
					break
				end
			end
		end
		if kind then
			table.insert(found, { n, kind })
		end
	end
	return found
end

local FIX = {
	conflict = "finish the merge: keep the right side, delete the marker lines (7 '<', '=' and '>'), then lune run check",
	["control-char"] = "delete the stray byte (a heredoc's \\a or \\e turned real); write files with the Write/Edit tools, not echo -e",
	["private-address"] = "no machine details in shared files: read it from an env var or a ~/.<tool>/ file; doc examples use 192.168.0.1 or example.local",
}

-- Runs the three scans; add(level, rule, where, fix) per finding.
function Hygiene.run(add: (string, string, string, string) -> ())
	local files = Hygiene.files()
	for _, path in files do
		local e = ext(path)
		if BINARY[e] then
			continue
		end
		local okRead, text = pcall(fs.readFile, path)
		if not okRead or #text > MAX_BYTES then
			continue
		end
		local source = SOURCE[e]
		-- A NUL in the first 8 KB means binary (git's test), unless it's a source file.
		if not source and string.find(string.sub(text, 1, 8192), "%z") then
			continue
		end
		local function report(rule: string, hits: { any }, where: (any) -> string)
			for i, h in hits do
				if i > PER_FILE then
					add("fail", rule, `{path}: +{#hits - PER_FILE} more lines`, FIX[rule])
					break
				end
				add("fail", rule, where(h), FIX[rule])
			end
		end
		report("conflict", conflicts(text), function(n)
			return `{path}:{n}`
		end)
		if source then
			report("control-char", controls(text), function(h)
				return `{path}:{h[1]} (byte 0x{string.format("%02X", h[2])})`
			end)
		end
		report("private-address", addresses(text), function(h)
			return `{path}:{h[1]} ({h[2]})`
		end)
	end
end

return Hygiene
