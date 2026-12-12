# StudStart: the spec

StudStart is the starting point for every new Roblox game. It's built for AI agents to drive:
deterministic scripts do the mechanical work (copy, wire, register, check), so the agent spends
its effort on the game's own loop, balance and art.

The model is shadcn/ui's, applied to a whole game:
- `lune run new MyGame` makes a small game that runs in Studio right away: the core (save,
  store, HUD, settings, toasts, dev panel, checks) plus a placeholder "Foo" loop: step on a plate,
  gain 1 Coin.
- `lune run add <feature>` copies a tested feature from the catalog into the game and wires it in.
  The game owns the copy from then on.
- `lune run remove <feature>` takes it out again, as cheaply.
- Nothing is wired by editing shared code. The shared lists are GENERATED from the installed
  features, so `add` / `remove` are exact, idempotent and never conflict with each other.

Sources: the two shipped games. **DigPower** (Strength Excavator; single place, simulator) is the
main source for the core and most features. **HarvestHex** (Hub + Match places, roguelite) is the
source for anything it does better (its Common/ services shared by places, Meta's pure save
logic, the data-driven live-ops row in Shared/UI/CornerLayout). Copy their working code and
generalize it lightly; never redesign a screen that already exists in them. Both are READ-ONLY.

The UI is StudKit (the `StudKit` repo next to StudStart): copied in with StudKit's own
`lune run add <Component> --into <game>`, never hand-written look-alikes.

## Hard rules (every file, every feature)
- StudKit components only. No emoji in any Roblox UI.
- **No flat images.** Every picture is a detailed, shaded icon (StudKit `Core/Icons` or a generated,
  uploaded icon). StudKit's `Core/Assets` must not shadow a `Core/Icons` key with a flat image.
- Phone fit: Galaxy A06 (scale ~0.62) and iPhone 7; 36 px tap floor.
- Prices end in 9 (from R$ 19), a cheap first buy; no paid random items (eggs/crates are soft
  currency only; Robux never rolls anything random).
- Content rating Minimal/Mild: no casino words.
- Products a live server can't sell yet show "SOON" there and are free test purchases in Studio:
  id 0, or a real id while `Config/Store.onSale` is false (items are created off sale; the switch
  flips at launch, the vault's Launch Checklist). Windows ask `StoreMath.soon` / `.test`, never
  the id alone.
- A feature keeps its gameplay but takes the game's own theme: a feature that ships art (the mini
  games) keeps its look in a skin module (manifest `skin`, docs/CONTRACT.md "Skins") that every
  game reskins; the doctor warns until it does.
- Localized from day one: a UI sentence with a number or a name is keyed (`Shared.Core.Loc`,
  the feature's `shared/Text.luau`, `Loc.t` / `Loc.forPlayer`), names and the currency stay
  English parameters, and remotes carry data, never a finished sentence the other side wraps
  again (translate once, at the edge). Fixed text stays a plain string. The `loc` check proves
  it; the game's `docs/localization.md` has the rules.
- Built things sit right: no two flat faces in one plane (`Shared.Core.Coplanar`) and every placed
  model touches its floor or support, neither sunk nor floating (`Shared.Core.Ground`); a feature
  that builds in the world runs both in its check and its smoke script (freerewards does).
- Comments explain why, in plain words, with a web-dev analogy where it helps.
- No personal machine or environment details anywhere (no host names, no offload notes).

## Repo layout
```
StudStart/
  template/                 the game `new` copies (a complete Rojo game)
    default.project.json
    wally.toml, rokit.toml, stylua.toml, .gitignore
    src/
      server/  Main.server.luau, Core/ (services)          -> ServerScriptService
      client/  Main.client.luau, Core/ (controllers, UI)    -> StarterPlayerScripts
      shared/  Core/ (pure modules, Loc), Config/ (Text: the core's keyed sentences), UI/StudKit/
                                                            -> ReplicatedStorage.Shared
      game/    the game's own code (the Foo plate): server/, client/, shared/
      features/  installed features (one folder each; empty in the template)
      shared/Generated/Registry.luau   generated: never edit by hand
    tools/   check.luau, check-one.luau, (the game-side copies of the CLI), loc/export.luau
    docs/    GAME.md (pitch + loop, filled by the agent), localization.md, launch kit templates;
             loc/<Game>-source.csv  generated: the keyed sentences for the cloud table
  catalog/                  the features `add` copies from
    <id>/
      feature.luau          the manifest (below)
      CARD.md               ~30 lines: what it is, files, plug-ins, settings, how to prove it
      server/ client/ shared/   the code (shared/Text.luau: its keyed sentences)
      checks/<id>.luau      Lune checks (run by tools/check)
      smoke.luau            a Studio smoke script (Server context; uses the Dev hook)
      tools/...             tools the feature brings into the game's tools/ (manifest `tools`)
      shots/                reference screenshots (PC + phone) to compare against
  tools/                    the CLI (Lune): new, add, remove, generate, doctor, list
  docs/  SPEC.md (this), CONTRACT.md (the plug-in API, written with the core), INDEX.md (generated:
         one line per feature)
```

## The manifest (catalog/<id>/feature.luau)
A plain Luau table, data only, so tools read it without running game code:
```lua
return {
  id = "quests",
  name = "Quests",
  summary = "3 daily and 4 weekly quests, claimed in a Quests window",
  needs = { "rewards" },            -- other features installed first (add pulls them in)
  conflicts = {},
  settings = { currency = "Coins" },-- substituted in the copied files ({{currency}})
  save = "shared/QuestSave",        -- a module returning { field = "Quests", default = {...}, sanitize = fn }
  skin = nil,                       -- a feature with its own art: its look, which games reskin ("shared/MinigameSkin")
  remotes = { functions = { "GetQuests", "ClaimQuest" }, events = {} },
  server = "server/QuestService",   -- has .Start(); started by the core after the save loads
  client = "client/QuestsUI",       -- has .Start() or mounts UI through the HUD slots
  hud = { { slot = "liveops", id = "quests", label = "Quests", icon = "quests", window = "quests", order = 40 } },
  windows = { quests = "client/QuestsWindow" },
  dev = { { label = "Quests: finish", action = "questsFinish" } },
  analytics = { events = { "QuestClaim" }, sources = { "Quest" } },
  products = {},                    -- { key, name, price, desc, icon } for Robux products it sells
  icons = {},                       -- icon keys it needs that StudKit doesn't have (to generate)
  counters = { reads = { "*" } },   -- core Counters it reads / writes
  checks = { "checks/quests" },
  smoke = "smoke",
  tools = {},                       -- "tools/<path>.luau" files `add` copies into the game's tools/
}
```

## The plug-in points (the core reads the generated Registry)
`lune run generate` (run by add/remove/new) writes `src/shared/Generated/Registry.luau` from the
installed features' manifests. The core uses it so no shared file is ever edited by `add`:
- **Save:** the core's save template + each feature's save fragment (field, default, sanitize).
- **Remotes:** created from the registry.
- **Services:** the server Main starts every feature's server module (in `needs` order).
- **HUD:** slots `nav` (left), `liveops` (top right), `bottom`, `currency`; entries sorted by order.
  Windows are opened by id.
- **Dev panel:** the core panel lists every feature's dev buttons; one Dev hook
  (`game.ServerStorage.DevHook:Invoke(player, action, value)`) runs them, also from the command bar.
- **Rewards:** the core reward grant (one typed "grant" endpoint every source posts to:
  `Rewards.grant(save, { {kind=..., ...} })`); features register new kinds (pets adds "pet",
  "crate").
- **Counters:** a core `Counters.add(player, key, n)` (saved totals: PlateSteps, CoinsEarned,
  PlaySeconds, ...). Features add to them, quests and leaderboards read them. The game's Foo loop
  adds PlateSteps / CoinsEarned.
- **Multipliers:** one core stack (`Boosts.multiplier(save, "Coins")`); features add sources
  (passes, pets, rebirth, friend boost).
- **Store:** the core's Store config + each feature's products; one ProcessReceipt.
- **Analytics:** the core wrapper; features list their events.
- **Checks:** tools/check discovers src/features/*/checks.
- **Text:** each feature's `shared/Text.luau` (keys `<id>.<name>`), read by `Shared.Core.Loc`;
  the generator writes `docs/loc/<Game>-source.csv` from every table, so add / remove keep it.
- **The trailer flag:** `Shared.Core.Trailer.active(player)` is true while the trailer director
  films a shot; the core App and Sounds honour it, and every feature's own timed pop-up checks it.

## The CLI
- `lune run new <Name> [--currency Coins] [--into <dir>] [--with a,b,c | --preset base|simulator]`
  copies template/ to `../<Name>` (default), renames, adds the preset's features, generates, runs
  the checks, builds the place. The `base` preset = the universal live-ops (below).
- `lune run add <id...> [--into <game dir>]`, `lune run remove <id...>`: copy / delete the feature
  folders, regenerate, run that feature's checks. Print a short report: files, wiring, checks, and
  "TODO for the agent" (the `-- TODO(agent):` markers left in the copied files).
- `lune run list`: the catalog, one line each (also written to docs/INDEX.md).
- `lune run doctor`: every hard rule as a check (no emoji, no flat image keys, prices end in 9,
  tap floor, products with names/prices, no TODO(agent) left and no feature still in the
  catalog's default skin before launch), with the fix; and the
  repo's hygiene over the tracked files (no conflict markers, no control bytes but tab / LF / CR,
  no private IPs or `.local` host names: only file and line are printed) and, for a game with
  several `*.project.json` places, places parity: every place mounts the core, every feature's
  save fragment and reward kinds, and the every-place features (tools/lib/Places).
- In the game: `lune run check`, `lune run check-one <names>`.
Output is short and machine-readable first (a summary line), human-readable second.

## The catalog (first set)
Universal (the `base` preset): `rewards` (the grant + reward popup), `daily` (calendar, Skip Day /
Unlock All), `playtime` (gifts), `quests`, `spin` (wheel, odds, pity), `freerewards` (like + group,
a chest station in the world), `friendboost`, `leaderboards` (world boards, scrolling top 50),
`starterpack`, `settings`.
Simulator: `pets` (pets, equip, storage), `crates` (bronze/silver/gold world stations, the crate
window with x1 / x10 / Auto, the results popup), `inventory`, `rebirth`, `afkpit`, `minigames`.
Launch: `trailer` (the trailer director, from SpiritDrift: a Dev button per shot, red slates, a
scripted camera and input, UI modes, the music held; agent recording by a Workspace attribute
and ffmpeg gdigrab; brings `tools/trailer/assemble.luau`, which cuts the 40 s, 15 s and 9:16
edits at the slates).
QA (in `base`): `devgallery` (dev only: every item's model beside its icon far off the map, Dev
buttons go / back / give one of every item, and a filmed tour that `tools/gallery/sheet.luau`
cuts into contact sheets for a reviewer subagent; ported from BuildMarbleRun).
Later: the roguelite run loop and the Hub + Match places (from HarvestHex).

## Done means
A fresh `lune run new TestGame --preset simulator` builds, its checks pass (the `loc` check
included), `lune run doctor` passes, `lune run tools/loc/export` writes its CSV, and in Studio: the Foo plate pays, every HUD button opens its window, each feature's
smoke script passes, on PC and on a phone (Device Simulator).
