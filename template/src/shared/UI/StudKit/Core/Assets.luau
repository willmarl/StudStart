-- StudKit/Core/Assets
-- Image ids for the kit's textures. Source PNGs live in the StudKit repo under assets/
-- (see assets/README.md). Uploaded with the Roblox Studio MCP `upload_image`.
local Assets = {
	-- stud tiles (tile with ScaleType.Tile; strength via ImageTransparency)
	studToy = "rbxassetid://100557137512008", -- square stud, dark L bottom-left + light top-right (game 4)
	studGlass = "rbxassetid://102585791720333", -- rounded-square bevel ring, light TL / dark BR (game 3)
	studFree = "rbxassetid://6348166067", -- known free stud texture (fallback / alternative)
	-- overlays
	stripes = "rbxassetid://110027195851104", -- tileable 2-tone diagonal stripes (white, alpha)
	sunburst = "rbxassetid://135634294132007", -- 16 soft white rays
	sheen = "rbxassetid://81091114717011", -- 2-3 narrow diagonal white bands (Glass static sheen)
	gloss = "rbxassetid://112484705697657", -- soft top gloss highlight
	sparkle = "rbxassetid://78369286780807", -- 4-point star, white with dark outline (tint with ImageColor3)
	glow = "rbxassetid://119294090468044", -- soft radial white glow
	galaxy = "rbxassetid://114171053941290", -- nebula blobs + stars for the animated galaxy background
	stars = "rbxassetid://118886505656801", -- sparse white star field (tileable)
	-- shapes
	hex = "rbxassetid://1215692026", -- white rounded flat-top hexagon with a soft shade (the image behind
	-- the free Creator Store decal 1215692028 "Hexagon [Gradient]" by ShireStorage); HexMap tints it
	chevronFill = "rbxassetid://81300701761293", -- Primitives/Chevron's shape, white (a UIGradient colours it)
	chevronOutline = "rbxassetid://70685590332223", -- the same shape grown by its outline, white (tinted navy)
	-- glyphs
	-- Roblox's own Robux icon from the client's built-in content (white, tintable; the
	-- same art CoreGui uses). The text glyph utf8.char(0xE002) draws it inline in any font.
	robux = "rbxasset://textures/ui/common/robux@3x.png",
	robuxKit = "rbxassetid://94909574830237", -- the kit's own placeholder hexagon (navy outline)
	-- No flat images (hard rule, 2026-11-30): these seven keys also exist in Core/Icons, and
	-- Primitives/Icon looks in Assets FIRST, so they must be the same DETAILED, shaded cartoon
	-- icons as Core/Icons (the flat glyphs they replaced: coin 101199909062732, check
	-- 80218423006307, lock 74398019377304, gift 106589792890297, star 101417766913161, trophy
	-- 116187254128138, plus 115112643548574). `lune run check` fails if they drift apart.
	coin = "rbxassetid://87175307004458", -- a gold coin with a star (= Icons.coin)
	check = "rbxassetid://95817545041912", -- a glossy green check (= Icons.check)
	lock = "rbxassetid://105916781899015", -- a gold padlock (= Icons.lock)
	gift = "rbxassetid://71146010409537", -- a pink gift box with a gold bow (= Icons.gift)
	star = "rbxassetid://119982435389674", -- a shiny gold star (= Icons.star)
	trophy = "rbxassetid://140424116782953", -- a golden trophy cup (= Icons.trophy)
	plus = "rbxassetid://98727418910309", -- a green plus (= Icons.plus)
}

-- true when an id has been uploaded (not a placeholder)
function Assets.has(id: string?): boolean
	return id ~= nil and id ~= "" and id ~= "rbxassetid://0"
end

return Assets
