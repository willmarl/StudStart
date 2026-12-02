-- StudKit/Core/Icons
-- Full-colour cartoon icon set (navy outline, cel-shaded, transparent 512 x 512), generated with
-- tools/icons (prompt list + seeds in tools/icons/prompts.json), processed to clean cut-outs and
-- uploaded with the Roblox Studio MCP `upload_image`. Sources: assets/icons/*.png (file name =
-- the key in snake_case), contact sheet assets/icons/contact_sheet.png.
--
-- Pass an id straight to any image slot: `e(Icon, { image = Icons.coin, size = 64 })`,
-- `e(HudButton, { icon = Icons.shop, ... })`, `ImageLabel.Image = Icons.gift`.
-- (Core/Assets keeps the kit's own flat glyphs and textures; these are richer game-style art.)
local Icons = {
	shop = "rbxassetid://116096123427415",         -- a chunky shopping basket
	rebirth = "rbxassetid://114109625650185",      -- two thick curved arrows chasing each other in a circle
	pets = "rbxassetid://100534714962806",         -- a big paw print
	trophy = "rbxassetid://140424116782953",       -- a golden trophy cup
	coin = "rbxassetid://87175307004458",          -- a single gold coin
	gem = "rbxassetid://85182684555940",           -- a faceted gemstone
	gift = "rbxassetid://71146010409537",          -- a wrapped gift box
	star = "rbxassetid://119982435389674",         -- a five-pointed star
	lock = "rbxassetid://105916781899015",         -- a closed padlock
	unlock = "rbxassetid://71751953948012",        -- an open padlock
	check = "rbxassetid://95817545041912",         -- a check mark
	daily = "rbxassetid://114084757072810",        -- a daily rewards calendar
	spin = "rbxassetid://92073728349708",          -- a prize spin wheel
	trails = "rbxassetid://115426607961570",       -- a sparkling magic trail
	worlds = "rbxassetid://128622162260612",       -- a cartoon planet Earth globe
	titles = "rbxassetid://108870933585724",       -- a royal crown
	inventory = "rbxassetid://96002420309861",     -- a backpack
	settings = "rbxassetid://128965139953869",     -- a gear cog
	music = "rbxassetid://120772211549706",        -- a music note
	sfx = "rbxassetid://71909505813978",           -- a loudspeaker
	plus = "rbxassetid://98727418910309",          -- a plus sign
	timer = "rbxassetid://111539709116616",        -- an alarm clock
	boost = "rbxassetid://78507653595236",         -- a lightning bolt
	potion = "rbxassetid://73950217228653",        -- a potion bottle
	chest = "rbxassetid://72340199132504",         -- a treasure chest
	mail = "rbxassetid://124333278297216",         -- a mailbox
	achievements = "rbxassetid://106034067132725", -- a medal
	leaderboard = "rbxassetid://77778349507047",   -- a winners podium
	friends = "rbxassetid://107036496345229",      -- two friendly round cartoon heads side by side
	quests = "rbxassetid://81990819379556",        -- a parchment scroll
	codes = "rbxassetid://135318169665766",        -- a ticket
	vip = "rbxassetid://131716929088316",          -- a VIP crown with a big gem
	x2 = "rbxassetid://104876036697189",           -- a multiplier badge that is the bold stylised characters x2
	magnet = "rbxassetid://136718353492342",       -- a horseshoe magnet
	rocket = "rbxassetid://90767961320136",        -- a rocket
	compass = "rbxassetid://124232198213673",      -- a compass
	skillTree = "rbxassetid://137607400828899",    -- a skill tree
	workshop = "rbxassetid://72532695093994",      -- a hammer crossed with a wrench
	map = "rbxassetid://86119601053268",           -- a folded treasure map
	heart = "rbxassetid://95800394356667",         -- a heart
	fire = "rbxassetid://88767107725959",          -- a flame
	snowflake = "rbxassetid://139564916685870",    -- a snowflake
	egg = "rbxassetid://125270639955107",          -- a pet egg
	key = "rbxassetid://131230161359054",          -- a key
	shield = "rbxassetid://127575838032561",       -- a shield
}

-- Aliases: the names docs/MENUS.md uses for menu glyphs, mapped onto the set above (no new art).
Icons.paw = Icons.pets
Icons.bag = Icons.inventory
Icons.calendar = Icons.daily
Icons.wheel = Icons.spin
Icons.clock = Icons.timer
Icons.flame = Icons.fire
Icons.speed = Icons.boost
Icons.crown = Icons.titles
Icons.medal = Icons.achievements

return Icons
