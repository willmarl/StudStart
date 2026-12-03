--!strict
--[[
	Loc: the game's translatable sentences (docs/localization.md). Every game starts with it.

	Roblox's automatic translation translates whole strings. A sentence with a changing part
	("+34 Coins", "Claim Day 3") is a different string every time, so it never matches a
	translation. Such sentences are KEYED: their English source lives in a Text table with
	parameters ("+{amount} {currency}"), the CSV (`lune run tools/loc/export`, also written by
	`lune run generate`) goes to the game's cloud localization table, automatic translation fills
	the other languages, and at runtime Translator:FormatByKey puts the parameters back in.
	Fixed text ("Shop", "Claim") stays a plain string: Roblox captures and translates it by itself.

	Keys are "<prefix>.<name>": prefix "core" = src/shared/Config/Text.luau, any other prefix
	= a feature id = src/features/<id>/shared/Text.luau (ReplicatedStorage.Shared.Features.<id>.Text).
	A Text table maps name -> source, or name -> { s = source, ex = "an example for translators" }.
	Keys are literal in code (`Loc.t("daily.claimDay", ...)`, never "daily." .. x): the loc check
	finds them by their text.

	Parameters: {1}, {2} (positional, args = { a, b }) or {name} (args = { name = ... }). Pass
	numbers already formatted the game's way (StudKit Format.commas / Format.short: "1,900",
	"12.5K"); names (pets, items, zones, players, the currency) go in as parameters so they stay
	English. One sentence = one key: never join translated pieces with `..` (word order differs).

	TRANSLATE ONCE, AT THE EDGE. Text crosses a remote as DATA (a level, a name, an amount, a key
	and its args), never as a finished sentence that the other side then puts inside its own keyed
	sentence: that translates it twice, or leaves an English fragment inside a translated one. The
	side that shows the text calls Loc.t; the server calls Loc.forPlayer only for text it shows as
	is (a toast, a notice). (SpiritDrift, 2026-12-03: the server sent "Lv 6 Porchbolt" already built,
	and the client keyed "Wrecked by a {1}" around it; the fix sent { lv = 6, name = "Porchbolt" }.)

	Loc.t(key, args)                 -> the local player's language on the client; English on the server
	Loc.forPlayer(player, key, args) -> server: that player's language (for text the server shows)
	Loc.source(key) / Loc.example(key) -> the English template / the translators' example (nil if unknown)
	Loc.format(template, args)       -> pure English fill-in (used by the checks and as the fallback)
	Loc.fitSize(text, size, w, floor)        -> the text size that fits `text` on one line in w px
	Loc.fitLines(text, size, w, h, floor)    -> (size, wrap): one line if it fits at or over floor,
	                                            else two lines (set TextWrapped = wrap)

	It never errors: an unknown key returns the key itself, and any translator failure (no
	translator yet, the key not uploaded to the cloud table yet, Studio) falls back to the
	English source. English-language players always get the source from code, so a cloud table
	that's a version behind never shows stale English.

	Longer languages: German and Portuguese run ~30% longer than English, Russian more. A keyed
	sentence in a fixed box needs room to spare, TextScaled with a max size, StudKit's `fitText`
	(Button, ListRow ...), or Loc.fitSize / Loc.fitLines. Never size a box to the English width.
]]

local Loc = {}

type Args = { [any]: any }
type Entry = string | { s: string, ex: string? }

local tables: { [string]: { [string]: Entry } } = {}

-- (Lune checks run this module without `game`)
local hasGame = typeof(game) == "Instance"

local function tableFor(prefix: string): { [string]: Entry }
	local t = tables[prefix]
	if t then
		return t
	end
	local shared = script.Parent.Parent
	local mod: any = nil
	if prefix == "core" then
		local config = shared:FindFirstChild("Config")
		mod = config and config:FindFirstChild("Text")
	else
		local features = shared:FindFirstChild("Features")
		local folder = features and features:FindFirstChild(prefix)
		mod = folder and folder:FindFirstChild("Text")
	end
	local ok, loaded = pcall(function()
		return if mod then require(mod) else nil
	end)
	t = if ok and type(loaded) == "table" then loaded else {}
	tables[prefix] = t :: any
	return t :: any
end

local function entry(key: string): Entry?
	local prefix, name = string.match(key, "^([%w_]+)%.(.+)$")
	if not prefix or not name then
		return nil
	end
	return tableFor(prefix)[name]
end

function Loc.source(key: string): string?
	local e = entry(key)
	if type(e) == "table" then
		return e.s
	end
	return e :: string?
end

-- the example text for translators (the CSV's Example column), if any
function Loc.example(key: string): string?
	local e = entry(key)
	return if type(e) == "table" then e.ex else nil
end

-- {1} / {name} / {1:int} -> args[1] / args.name (the ":spec" is dropped: numbers come formatted)
function Loc.format(template: string, args: Args?): string
	if not args then
		return template
	end
	return (string.gsub(template, "{([%w_]+)[^}]*}", function(p: string)
		local v = args[tonumber(p) or p]
		if v == nil then
			return nil -- leave "{p}" as it is
		end
		return tostring(v)
	end))
end

-- the translator's own args: Roblox wants every value as a string or number
local function cleanArgs(args: Args?): Args
	local out = {}
	if args then
		for k, v in args do
			out[k] = if type(v) == "number" then v else tostring(v)
		end
	end
	return out
end

local function english(key: string, args: Args?): string
	local src = Loc.source(key)
	if not src then
		return key
	end
	return Loc.format(src, args)
end

local function viaTranslator(translator: any, key: string, args: Args?): string
	if not translator or string.sub(translator.LocaleId, 1, 2) == "en" then
		return english(key, args)
	end
	local ok, out = pcall(function()
		return translator:FormatByKey(key, cleanArgs(args))
	end)
	if ok and type(out) == "string" and out ~= "" then
		return out
	end
	return english(key, args)
end

-- the translators: the local player's (client), one per player (server); fetched once, async
local localTranslator: any = nil
local fetching = false
local byPlayer: { [any]: any } = {}
local pending: { [any]: boolean } = {}

local function fetchFor(player: any, store: (any) -> ())
	task.spawn(function()
		local ok, tr = pcall(function()
			return game:GetService("LocalizationService"):GetTranslatorForPlayerAsync(player)
		end)
		if ok then
			store(tr)
		end
	end)
end

function Loc.t(key: string, args: Args?): string
	if not hasGame or not game:GetService("RunService"):IsClient() then
		return english(key, args)
	end
	if not localTranslator and not fetching then
		fetching = true
		local player = game:GetService("Players").LocalPlayer
		if player then
			fetchFor(player, function(tr)
				localTranslator = tr
			end)
		end
	end
	return viaTranslator(localTranslator, key, args)
end

function Loc.forPlayer(player: any, key: string, args: Args?): string
	if not hasGame or typeof(player) ~= "Instance" then
		return english(key, args)
	end
	local tr = byPlayer[player]
	if not tr and not pending[player] then
		pending[player] = true
		fetchFor(player, function(t)
			if player.Parent then
				byPlayer[player] = t
			end
			pending[player] = nil
		end)
		player.AncestryChanged:Connect(function()
			if not player.Parent then
				byPlayer[player] = nil
				pending[player] = nil
			end
		end)
	end
	return viaTranslator(tr, key, args)
end

------------------------------------------------------------------------------------------------
-- fitting longer languages (pure: StudKit World.textWidth's estimate of the kit's heavy font)

local textWidth: ((string, number) -> number)? = nil
local function width(text: string, size: number): number
	if not textWidth then
		local World: any = require(script.Parent.Parent.UI.StudKit.Core.World)
		textWidth = World.textWidth
	end
	return (textWidth :: any)(text, size)
end

-- The text size (px, at most `size`, at least `floorSize`) that fits `text` on one line in `w` px.
function Loc.fitSize(text: string, size: number, w: number, floorSize: number): number
	local em = width(text, 1)
	if em <= 0 then
		return size
	end
	return math.max(floorSize, math.min(size, math.floor(w / em)))
end

-- `text` in a w x h box: one line if it fits at or over `floorSize`, else two lines (the size
-- for the split at the space that keeps the longer line shortest; TextWrapped breaks there).
-- -> (size, wrap)
function Loc.fitLines(text: string, size: number, w: number, h: number, floorSize: number): (number, boolean)
	local one = Loc.fitSize(text, math.min(size, h), w, floorSize)
	if width(text, one) <= w then
		return one, false
	end
	local best = math.huge
	for at in string.gmatch(text, "() ") do
		local a, b = string.sub(text, 1, at - 1), string.sub(text, at + 1)
		best = math.min(best, math.max(width(a, 1), width(b, 1)))
	end
	if best == math.huge or best <= 0 then
		return one, false
	end
	return math.max(floorSize, math.min(size, math.floor(h / 2), math.floor(w / best))), true
end

-- (checks) every Text table that was loaded, by prefix
function Loc._tables(): { [string]: { [string]: Entry } }
	return tables
end

return Loc
