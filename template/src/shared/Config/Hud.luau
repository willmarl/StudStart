--[[
	The game's own HUD entries (features add theirs through their manifest `hud`). The left nav
	is for the game's CORE menus only; live-ops (daily, spin, gifts...) go top right
	(StudKit docs/MENUS.md 1.22). Foo / Bar / Baz are placeholders: swap each for a real menu
	(its window id opens src/client/Core/UI/Windows or a feature's window).
	-- TODO(agent): replace Foo / Bar / Baz with this game's menus (or delete the ones it lacks).
]]

local Hud = {}

-- Left nav: { id, label, icon, variant, window, order }. Neighbours never share a hue.
Hud.nav = {
	{ id = "shop", label = "Shop", icon = "shop", variant = "gold", window = "shop", order = 10 },
	{ id = "foo", label = "Foo", icon = "inventory", variant = "cyan", window = "foo", order = 20 },
	{ id = "bar", label = "Bar", icon = "star", variant = "pink", window = "bar", order = 30 },
	{ id = "baz", label = "Baz", icon = "rocket", variant = "green", window = "baz", order = 40 },
}

-- Top-right live-ops the game itself owns (features add theirs). Usually empty.
Hud.liveops = {}

-- The Dev panel's core buttons (Server/Core/Dev actions); features add theirs in `dev`.
Hud.dev = {
	{ label = "+1,000 {{currency}}", action = "coins", value = 1000 },
	{ label = "+1M {{currency}}", action = "coins", value = 1000000 },
	{ label = "Reset save", action = "reset" },
}

return Hud
