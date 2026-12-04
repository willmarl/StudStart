# {{gameName}}

Made with StudStart. Read this, then `docs/GAME.md` (the pitch and loop) and `docs/FEATURES.md`
(the installed features; each has a `src/features/<id>/CARD.md`).

## Commands (from this folder)
```
rokit install && wally install          # tools + React-lua (once)
lune run check                          # every check: "check: N passed, M failed"
lune run check-one core <feature>       # a faster loop on one area
lune run doctor                         # the hard rules (emoji, flat images, prices, ids, on-sale, TODOs, themes,
                                        # conflict markers, control bytes, private IPs, places parity)
lune run generate                       # after editing any feature.luau or project.base.json
lune run tools/loc/export               # after editing a Text table: docs/loc/{{gameName}}-source.csv
lune run add <id>                       # copies a feature in from StudStart (studstart.json `studstart`)
lune run remove <id>
rojo build -o build/{{gameName}}.rbxl
```

## Where things are
- `src/server/Core`, `src/client/Core`, `src/shared/Core`: the core (save, store, rewards,
  counters, boosts, analytics, HUD, windows, dev panel). Plug-in API: `docs/CONTRACT.md`.
- `src/shared/Config`: Game (name, currency), Store (passes, packs), ProductIds (real Roblox
  ids), Hud (nav, dev buttons), Sounds, Text (the core's keyed sentences).
- Localization (`docs/localization.md`): a UI sentence with a number or a name is keyed in a
  Text table (`src/shared/Config/Text.luau`, `src/features/<id>/shared/Text.luau`) and shown with
  `Loc.t` (client) / `Loc.forPlayer` (server). Pass data over remotes and translate once, where
  it shows. The CSV for Creator Hub: `docs/loc/{{gameName}}-source.csv`.
- `src/game`: this game's own code (server / client / shared). Starts as the Foo plate.
- `src/features/<id>`: installed features (feature.luau, CARD.md, server/, client/, shared/,
  checks/, smoke.luau). Owned by this game once copied.
- `src/shared/Generated`, `default.project.json`, `docs/FEATURES.md`, `docs/loc/*.csv`: GENERATED. Never edit;
  edit `project.base.json` or a feature.luau, then `lune run generate`.

## Work left for the agent
`lune run doctor` lists every `TODO(agent)` marker; `lune run doctor --launch` fails on any left.
It also warns ("theme") for each feature still in the catalog's default look: reskin its skin
(the mini games: `src/features/minigames/shared/MinigameSkin.luau`) to this game's theme and set
`themed = true`.
