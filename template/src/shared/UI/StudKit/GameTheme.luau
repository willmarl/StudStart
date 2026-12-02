-- StudKit/GameTheme
-- GAME-OWNED theme overrides. `lune run add` copies this once and never overwrites it.
-- Everything here is optional; delete what you don't change.
return {
	-- "Toy" (game 4 look: white studded windows, tinted outlines, 3-stop gradients) or
	-- "Glass" (game 3 look: 44% black windows, white ring, near-black outlines, sheen bands).
	preset = "Toy",

	-- Deep-merged over the built-in tokens (see StudKit/Core/Theme.luau and docs/STYLE.md).
	overrides = {
		-- baseColors = { success = Color3.fromHex("#7FFD4A") },
		-- hues = { cyan = Color3.fromHex("#2FCCFF") },
		-- preset = { hoverScale = 1.08 },
	},

	-- Sound ids (rbxassetid://...). Empty = silent. Volumes are 0..1.
	sounds = {
		hover = { id = "", volume = 0.35 },
		click = { id = "", volume = 0.5 },
		open = { id = "", volume = 0.5 },
		close = { id = "", volume = 0.45 },
		reward = { id = "", volume = 0.6 },
		error = { id = "", volume = 0.5 },
		toggle = { id = "", volume = 0.4 },
		tick = { id = "", volume = 0.3 },
		badge = { id = "", volume = 0.4 },
	},

	-- Force reduced motion (also honoured automatically from the player's Roblox setting).
	reducedMotion = false,
}
