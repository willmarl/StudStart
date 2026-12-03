--[[
	The Mini Games' look: every name, colour, palette, scene layer and drawn kind the three games
	show, in one data module. The games' rules (speeds, hitboxes, timings, scoring, rewards, the
	server's checks, run tokens, save keys, board keys, the MinigameBest<Id> attributes) live in
	MinigameConfig and never change with the look. Think of this as the games' CSS theme file:
	swap it and the same games wear the game's own clothes.

	THE RULE: a game's mini games keep their gameplay but take the game's own theme and look.
	This file ships as a neutral default (plain sky, hills and cliffs, spikes, bombs, rockets, a
	little copter, crystals). Every game reskins it; `lune run doctor` warns while `themed` is
	still false (and `--launch` fails).

	How to reskin (about an hour):
	  1. Rename the games for your theme (name, blurb) and pick their card colours (color). Keep
	     the internal ids (SpikeDash, DroneFlight, GemCatch): they are save and board keys.
	  2. Recolour the palettes (or add your own and point each game's `palette` at it).
	  3. Swap the drawn kinds: a hazard / pickup / player / scene layer is a kind name. Reuse
	     one Art already draws, or add your own in client/Art.luau
	       function Art.draw.<kind>(parent, spec) -> Frame     (hazards, pickups, players)
	       function Art.layers.<kind>(scene, pal) -> ()          (scene layers: scene:strip(...))
	     and name it here. A drawn kind fills the box it's placed in (the hitbox comes from
	     MinigameConfig, not from the drawing), so any shape is fair.
	  4. Set `themed = true`, then `lune run check-one minigames` and `lune run doctor`.

	The fields (colours are "#RRGGBB" strings):
	  themed            false until this game has reskinned the file (the doctor warns till then)
	  text              the window's words: title (the header), subtitle (over the cards),
	                    notAtPit (a run started outside the pit), arcade / arcadeSub (the world
	                    pad's sign)
	  look              icon (the window header's StudKit icon key), header (its StudKit header
	                    variant), arcade (the pad's StudKit WorldPad variant and WorldText style),
	                    backdrop { top, bottom } (the dark body behind the field and the Top 10),
	                    box (the HUD's boxes), ink (outlines)
	  sounds            StudKit Core/Sound keys: newBest (a new best on the game-over panel)
	  <GameId>          one per game in MinigameConfig.Games:
	    name, blurb     the card's title and one line (also the play header and the Top 10 tab)
	    color           the card's colour
	    palette         a key of `palettes` (the scene's colours)
	    scene           scene layers back to front, each an Art.layers kind; the sky is always
	                    drawn behind them
	    controls        keys (the controls line on a keyboard), touch (on a phone), button (the
	                    touch button's word, Spike Dash and Drone Flight only)
	    hazards         role -> Art.draw kind. SpikeDash: row (1-3 on the ground, spec.n, spec.unit
	                    = SpikeW: its height is Art.spikeH, part of the hitbox), ball (on the
	                    ground), flyer (at head height). DroneFlight: pillar (spec.top = hangs from
	                    the top, spec.w, spec.pal; 100 units tall, its gap end at the anchor).
	                    GemCatch: drop (falls like a pickup, costs a heart)
	    player          DroneFlight only: the flyer's Art.draw kind ("image" draws `image`)
	    image           DroneFlight only: an uploaded detailed icon (rbxassetid://...) for the
	                    "image" kind; nil otherwise
	    pickups         GemCatch only: MinigameConfig GemCatch.Gems Id -> { kind, color, rainbow? }
	                    (the gem's Value and Weight stay in the config: rules, not looks)
	  palettes          name -> colours Art's scene and pillars read (every key below is needed;
	                    stars / moon / sunLow are optional switches): sky (6 bands, top to
	                    horizon), sun / sunRim, cloud / cloudShade, haze / hazeDark (far
	                    mountains), mesa / mesaLight / mesaDark / strata (cliffs), hill / hillDark /
	                    hillLight, grass / grassLight / grassDark, mortar / brick / brick2 /
	                    brickLight (the ground), rock / rockDark, shrub / shrubDark, pillar /
	                    pillar2 / pillarMortar (Drone Flight's pillars)

	The checks (checks/minigames) prove the skin is complete for every game, every kind it names
	has an Art draw (or layer), every palette has every key Art reads, and the window takes every
	name it shows from here.
]]

local Skin = {}

-- TODO(agent): reskin the mini games to this game's theme, then set this to true (the doctor warns till then)
Skin.themed = false

Skin.text = {
	title = "Mini Games",
	subtitle = "Beat the best scores of the game!",
	notAtPit = "Stand in the AFK Pit to play",
	arcade = "MINI GAMES",
	arcadeSub = "Step on to play",
}

Skin.look = {
	icon = "star", -- TODO(agent): a generated mini-games icon (a game controller) in this game's style
	header = "purple",
	arcade = "purple",
	backdrop = { "#2C2F3B", "#1A1B23" },
	box = "#0D1430",
	ink = "#07080C",
}

Skin.sounds = {
	newBest = "reward",
}

local SCENE = { "mountains", "clouds", "cliffs", "hills", "ground" }

Skin.SpikeDash = {
	name = "Spike Dash",
	blurb = "Jump the spikes, roll under the rockets!",
	color = "#FF6715", -- (StudKit orange)
	palette = "day",
	scene = SCENE,
	controls = {
		keys = "Space / W = Jump (twice in the air)  -  S / Ctrl = Dash down / Roll",
		touch = "Tap = Jump (twice in the air)  -  Roll = Dash down / Roll",
		button = "Roll",
	},
	hazards = { row = "spikes", ball = "bomb", flyer = "rocket" },
}

Skin.DroneFlight = {
	name = "Drone Flight",
	blurb = "Fly the drone between the pillars!",
	color = "#2FCCFF", -- (StudKit cyan)
	palette = "dusk",
	scene = SCENE,
	controls = {
		keys = "Space / W / Tap = Fly up  -  S / Ctrl = Dive",
		touch = "Tap = Fly up  -  Dive = Dive down",
		button = "Dive",
	},
	player = "copter",
	image = nil, -- (with player = "image": an uploaded detailed icon, "rbxassetid://...")
	hazards = { pillar = "pillar" },
}

Skin.GemCatch = {
	name = "Gem Catch",
	blurb = "Catch the falling gems, dodge the bombs!",
	color = "#9D2BFF", -- (StudKit purple)
	palette = "night",
	scene = SCENE,
	controls = {
		keys = "A / D or drag = Move",
		touch = "Drag = Move",
	},
	hazards = { drop = "bomb" },
	pickups = {
		Copper = { kind = "crystal", color = "#E0561C" },
		Tin = { kind = "crystal", color = "#DFE8F0" },
		Gold = { kind = "crystal", color = "#FFCF2E" },
		Emerald = { kind = "crystal", color = "#2EE87A" },
		Ruby = { kind = "crystal", color = "#FF2E55" },
		Prism = { kind = "crystal", color = "#7FF3FF", rainbow = true },
	},
}

Skin.palettes = {
	day = {
		sky = { "#2F7FE8", "#4A93F0", "#69A9F5", "#8BC0F8", "#AED5FB", "#D2E9FD" },
		sun = "#FFE45C", sunRim = "#FFB800",
		cloud = "#FFFFFF", cloudShade = "#C9DDF2",
		haze = "#A7C2E6", hazeDark = "#8EAEDA",
		mesa = "#D9995C", mesaLight = "#F2C48C", mesaDark = "#A8663A", strata = "#B5713F",
		hill = "#57C23A", hillDark = "#3F9F2C", hillLight = "#8BE364",
		grass = "#4CCB34", grassLight = "#93EE66", grassDark = "#2A7E1E",
		mortar = "#4E3020", brick = "#A86F45", brick2 = "#98623D", brickLight = "#C88E60",
		rock = "#A3A9B5", rockDark = "#6E7480", shrub = "#36A82E", shrubDark = "#23771E",
		pillar = "#8C8A96", pillar2 = "#7A7886", pillarMortar = "#3A3846",
	},
	dusk = {
		sky = { "#2B2160", "#43307E", "#6E3F93", "#A44F93", "#D8668A", "#F59A72" },
		sun = "#FFB15C", sunRim = "#FF7A3C",
		cloud = "#F7B9B0", cloudShade = "#C98AA6",
		haze = "#8A66A6", hazeDark = "#74548F",
		mesa = "#B86A48", mesaLight = "#E39A6C", mesaDark = "#86452F", strata = "#99563A",
		hill = "#3E9A4A", hillDark = "#2C7A3C", hillLight = "#68C267",
		grass = "#3AA445", grassLight = "#74D06E", grassDark = "#1F6A2C",
		mortar = "#3A2228", brick = "#8A5440", brick2 = "#7C4A3A", brickLight = "#AC6E55",
		rock = "#958AAA", rockDark = "#5E5672", shrub = "#2F8A3C", shrubDark = "#1E5E2A",
		pillar = "#C08A6A", pillar2 = "#A8765C", pillarMortar = "#3A2228",
		sunLow = true, -- (a big sun low behind the cliffs)
	},
	night = {
		sky = { "#0A0E2A", "#111843", "#18225A", "#1F2C6C", "#28387E", "#33468E" },
		sun = "#F2F0D8", sunRim = "#C9C6A8",
		cloud = "#45549A", cloudShade = "#323E78",
		haze = "#2C376C", hazeDark = "#252E5C",
		mesa = "#7E6A90", mesaLight = "#A892BE", mesaDark = "#584870", strata = "#67567E",
		hill = "#2E7050", hillDark = "#225A3E", hillLight = "#4A9A6E",
		grass = "#2F8A44", grassLight = "#56B865", grassDark = "#1A5A2C",
		mortar = "#2A1C30", brick = "#7A5E72", brick2 = "#6C5266", brickLight = "#9A7E92",
		rock = "#6A7096", rockDark = "#454A6C", shrub = "#24704A", shrubDark = "#174C32",
		pillar = "#5E6080", pillar2 = "#54566F", pillarMortar = "#22233A",
		stars = true,
		moon = true, -- (the sun is drawn as a moon with craters)
	},
}

-- A game's skin (nil for an unknown id).
function Skin.of(gameId: string): any
	local s = Skin[gameId]
	return if type(s) == "table" and type(s.name) == "string" then s else nil
end

-- "#RRGGBB" -> Color3 (a bad string is white, so a typo never breaks a run; the checks catch it).
function Skin.color(hex: string?): Color3
	local ok, c = pcall(Color3.fromHex, hex or "")
	return if ok then c else Color3.new(1, 1, 1)
end

return Skin
