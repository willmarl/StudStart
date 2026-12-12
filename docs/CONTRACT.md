# StudStart: the plug-in contract

What a catalog feature may rely on, and the exact shape of everything it declares. The template
(`template/`) implements it; `catalog/hello` uses every point once: copy its shape. When this
file and the code disagree, the code wins; fix this file.

## Folders
A feature is ONE folder, `catalog/<id>/`, copied by `add` to `<game>/src/features/<id>/`:
```
feature.luau        the manifest (data only)
CARD.md             ~30 lines for agents: what it is, files, plug-ins, settings, how to prove it
shared/  server/  client/     code (each optional); mapped by the generated project file to
                    ReplicatedStorage.Shared.Features.<id>, ServerScriptService.Server.Features.<id>,
                    StarterPlayerScripts.Client.Features.<id>
shared/Text.luau    the feature's keyed sentences (Localization, below), when it shows any
checks/<name>.luau  Lune checks (the game's `lune run check` runs every file here)
smoke.luau          a Studio smoke script (not synced into the place)
tools/<path>.luau   a tool for the game's tools/ (listed in the manifest `tools`; `add` copies it
                    there, `remove` deletes it; trailer: tools/trailer/assemble.luau)
shots/              reference screenshots (catalog only; `add` doesn't copy them)
```
Requiring inside a feature: `local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")`,
then `Shared.Features.<id>.<Module>`, `Shared.Core.<Module>`, `Shared.Config.<Module>`,
`Shared.UI.StudKit...`. A client module's siblings: `script.Parent.<Module>`.

## The manifest (`feature.luau`)
```lua
return {
  id = "quests",                      -- = the folder name
  name = "Quests",
  summary = "one line for docs/INDEX.md and FEATURES.md",
  needs = { "rewards" },              -- installed first (add pulls them in; remove refuses to orphan)
  settings = { reward = "25" },       -- {{reward}} in any copied text file; strings; may use {{currency}}
  save = "shared/QuestSave",          -- save fragment module (below)
  skin = "shared/MinigameSkin",       -- the look a game reskins (below, "Skins"); only features that ship one
  server = "server/QuestService",     -- .Start(ctx) (below)
  client = "client/QuestsClient",     -- .Start(ctx) (below)
  remotes = { functions = { "GetQuests", "ClaimQuest" }, events = { "QuestDone" } },
  hud = { { slot = "liveops", id = "quests", label = "Quests", icon = "quests", window = "quests",
            order = 40, badgeAttr = "QuestsReady", hideAttr = nil, countdownAttr = nil, variant = nil } },
  windows = { quests = "client/QuestsWindow" },
  dev = { { label = "Quests: finish", action = "questsFinish", value = nil } },
  rewardKinds = { "shared/QuestRewards" },
  products = { { key = "DailySkip", name = "Skip Day", price = 29, icon = "daily", desc = "..." } },
  passes = { { key = "Vip", name = "VIP", price = 199, icon = "vip", desc = "...", boost = { kind = "Coins", x = 2 } } },
  analytics = { events = { "QuestClaim" }, sources = { "Quest" } },   -- documentation (doctor/agents)
  counters = { reads = { "*" }, writes = { "QuestsClaimed" } },       -- documentation
  checks = { "checks/quests" },
  smoke = "smoke",
  world = { { id = "stations", w = 108, d = 48, zone = "front", order = 10 } },   -- world footprints
  everyPlace = true,                  -- games with several places: every place must run it (doctor)
  tools = { "tools/trailer/assemble.luau" },   -- copied from the feature folder to the game's tools/
}
```
`everyPlace`: the doctor's places check makes every place mount this feature's shared folder and
server / client entries, and list it wherever a place's entry script starts features from a list.
Default true for `sound`, `music` and `trailer` (what players notice when it's gone); `false` opts out.
Every feature's `save` and `rewardKinds` modules are required in every place anyway (the core loads them).

Paths are `side/Module` (no extension). `lune run generate` validates every path and fails on a
missing file, a hud entry opening an unknown window, or a product without key/name/price.

Built-in substitution keys (any copied file): `{{gameName}}`, `{{gameSlug}}`, `{{currency}}`,
plus the manifest's `settings` (a game may override them in `studstart.json` `settings.<id>`, or
`lune run add <id> --set key=value`).

## The save fragment
```lua
return {
  field = "Quests",                    -- d.Quests (unique across features)
  default = { Daily = {}, Weekly = {} },   -- deep-copied into new saves and old saves missing it
  sanitize = function(value, d) return value end,   -- repair junk; may return a new table; must not throw
}
```
Old saves get the field on their next load (additive, no version bump). Removing a feature leaves
the field in old saves (harmless).

## Server Start
`require(Server.Features.<id>.<server>).Start(ctx)`, after the core, in `needs` order. `ctx`:
| key | API |
|---|---|
| `Data` | `Get(player) -> d?`, `Update(player, fn(d) -> ...) -> ...` (the ONLY way to change a save; pushes it to the client), `WaitFor(player, timeout?)`, `OnLoaded(fn(player, d))` (also for already-loaded saves), `OnRelease(fn(player, d))`, `Reset(player)` |
| `Counters` | `add(player, key, n?) -> total`, `get(player, key)`, `changed: Signal(player, key, total)`; totals live in `d.Counters` |
| `Rewards` | `grant(player, list, source, { toast?, txType?, icon? }) -> (ok, lines)`, `text(r, player?)`, `lines(list, player?)` (with a player: in that player's language), `register(kind, { apply, text })` |
| `Store` | `onGrant(key, fn(player, d, item, ctx) -> lines?)` (runs inside the receipt's save update; ctx = { purchaseId, studio, now }), `onCheck(key, fn(player, d, item) -> (ok, reason?))` (before the prompt) |
| `Dev` | `register(action, fn(player, value) -> result?)` |
| `Analytics` | `custom(player, name, value?, { up to 3 "Field - Value" strings })`, `source(player, amount, balance, sku, txType?)`, `sink(...)`, `funnel(player, step, name)` |
| `Notify` | `toast(player, text, kind?, icon?)`, `gain(player, amount, kind?)` |
| `Owner` | `id() -> userId` (0 if unknown): the game's owner, a user-owned game's `CreatorId` or a GROUP-owned game's group owner (looked up once, cached). Never read `game.CreatorId` for "the owner": after a group transfer it's the group id |
| `Remotes` | `Function(name)`, `Event(name)` (declared in the manifest; created by the core) |
| `Boosts` | `addSource(id, fn(d, kind, now) -> x)`, `multiplier(d, kind, now?)`, `breakdown`, `addTimed(d, kind, seconds, now)`, `timedLeft` |
| `Features` | `list()`, `get(id)`, `has(id)`, `collect(kind)`, `hud(slot)`, `windows()` |
| `feature`, `settings` | this feature's id and its manifest settings |

Every client -> server remote is a public endpoint: validate every argument, rate-limit, one
call at a time per player for anything that grants.

## Client Start
`require(Client.Features.<id>.<client>).Start(ctx)`, after the core UI. `ctx`: `State`
(`get()`, `changed`, `useSave()` React hook (re-renders on every push: windows), `useSaveSelector(fn, eq?)` (re-renders only when `fn(save)` changes: always-on UI), `select(fn)`), `Remotes`, `App` (`open(windowId, arg?)`,
`push({ kind, text, icon })`, `topUp(short)`: prompt the cheapest currency pack covering it),
`Boosts`, `Features`, `feature`, `settings`. Register the same Boosts sources as the server so
client numbers match.

## Rewards
A reward list: `{ { kind = ..., ... } }`. Core kinds: `currency { amount }`,
`boost { boost = "<kind>", seconds }` (x2 of that kind), `counter { key, amount }`.
A `rewardKinds` module returns `{ [kind] = { apply = fn(d, r, ctx) -> line?, text = fn(r, player?) -> string,
name = fn(r) -> string? } }` (ctx = { now, rand(), player? }); loaded on both sides on first use.
`text` is a keyed sentence (Localization, below): `Loc.forPlayer(player, ...)` when given a player
(apply passes `ctx.player`), else `Loc.t(...)`. `name` (optional) is the bare name for small slots
(`RewardMath.name(r)`: never strip a prefix off `text`, it is translated). Never grant a random
item for Robux.

## HUD and windows
HUD slots: `nav` (left: the game's core menus only), `liveops` (top right: daily, spin, gifts,
quests, events), `bottom`, `currency` (slots `bottom` / `currency` are declared but not drawn by
the core yet). An entry: `{ slot, id, label, icon, window?, variant?, order?, badgeAttr?, progressAttr?, hideAttr?,
countdownAttr? }`. All four are LocalPlayer attributes the feature's server sets:
- `badgeAttr`: a number > 0 shows that number in a red dot, `true` shows "!", a non-empty string
  ("NEW", "1:47") shows a small dark pill.
- `progressAttr`: a fraction 0..1, how close the next goal is: under 1 a red "57%" badge, 1 or more
  a green "READY" (the sound plays when it turns READY). It wins over `badgeAttr`; nil = no badge
  (e.g. maxed out). Write it rounded to whole percents and only when it changes (rebirth:
  `RebirthMath.progress`, DigPower's Rebirth button).
- `countdownAttr`: a SERVER time (`Workspace:GetServerTimeNow()` + seconds). While `badgeAttr` shows
  nothing, a dark pill counts down to it ("1:47"); the pill ticks itself each second on the client
  (StudKit Badge `countdownTo`: only the pill re-renders), so the server sets it once, not every
  second (playtime: the next gift).
- `hideAttr = true` hides the entry.
Render cost: the HUD re-renders only when one of its entries' attributes, the currency or Settings
changes (`Hooks.useAttributes`, `State.useSaveSelector`). A feature's own always-on UI does the
same: subscribe to the few attributes / save slice it draws, never to every attribute or every save
push (a whole-HUD re-render costs ~20 ms; HP regen writes an attribute ~5x a second = hitches).
`tools/checks/hud_perf` guards the core.
Icons are StudKit icon keys (detailed icons only; never emoji, never flat images).

A window module returns a React function component. Props: `{ onClose, open(id, arg?), push(toast),
topUp(short), save, settings, arg }`. `topUp(short)` is the darkened buy button's offer: it
prompts the cheapest currency pack covering `short` (never a random item); use it in
`onDisabledActivated`. Build it from StudKit components (copy a shipped game's screen; don't
redesign). One window is open at a time; `open(nil)` closes.

## Products and passes
A product with `shop = false` is not listed in the core Shop window: it is sold only in its
feature's own window (the calendar's Skip Day, the wheel's spin packs), through the same
`StorePrompt` remote and `Store.onCheck` / `onGrant`.
A product or pass with `shopHideAttr = "<Attr>"` is hidden in the core Shop while that
LocalPlayer attribute is `true` (the server sets it: a Starter Pack once bought, an offer that
expired). The server's `onCheck` still refuses the purchase; hiding is only the display.
Declare them in the manifest with `productId = 0` (or `passId`); their real ids go in the game's
`src/shared/Config/ProductIds.luau` (never in the feature copy). Prices end in 9 (R$ 9 allowed,
else from 19). Until it can sell (`StoreMath.live`: a real id AND `Config/Store.onSale`, false
until launch): SOON live, a free test purchase in Studio. A window that shows a buy button asks
`StoreMath.soon(item, studio)` / `StoreMath.test(item, studio)`, never `id == 0` itself (a pure
module takes `StoreMath.onSale()` as a parameter, like `DailyMath.bar`). Grant with `Store.onGrant`.

## Counters
Lifetime totals in `d.Counters` (any string key). Write with `Counters.add` (or inside a
`Data.Update`), read anywhere. The core's game loop writes `PlateSteps` and `CurrencyEarned`;
quests and leaderboards read counters by key, so a new quest about anything is a new key.

## Localization
A sentence the player sees with a changing part (a number, a name, a time) is KEYED: its English
source goes in the feature's `shared/Text.luau` (`return { claimDay = { s = "Claim Day {1}", ex =
"Claim Day 3 (the calendar's button)" } }`) and the code shows `Loc.t("<id>.claimDay", { "3" })`
(`Shared.Core.Loc`; the server: `Loc.forPlayer(player, key, args)` for text it shows as is).
Fixed text stays a plain string (Roblox's automatic translation handles it). Numbers go in
formatted; names (pets, items, the currency) go in as parameters; literal keys only; one sentence
one key, never `..` between translated pieces. Translate once, at the edge: remotes carry data
(amounts, names, reward lists), never a finished sentence the other side wraps again. The
currency is a parameter too (`{currency}` = `Game.currency.name`), not a `{{currency}}` in the
source, so it stays English like the core's lines. The core's `loc`
check proves every key exists and is used; `lune run generate` writes the game's CSV for the
cloud table. Full rules: the game's `docs/localization.md`.

## Checks
A file in `checks/` returns `function(ctx)`; ctx = `{ check(name, ok, detail?), Loader, fs, Gen,
UiRender, LocTables, shared, feature, dir }`. Load pure modules with `ctx.Loader.require(ctx.shared.Features.<id>.<Module>)`
(server/client modules need Roblox: test their pure halves). Windows are rendered by the core's
`tools/checks/ui.luau` automatically (PC + phone).

## The world layout
A feature that builds things in the world declares each area it needs as a footprint in its
manifest: `world = { { id, w, d, zone, order? } }` (studs; w along X, d along Z). The game's own fixed
things (the spawn, the core loop's area) are in `src/game/world.luau` with the baseplate size, the
margin and the walkway. `lune run generate` places every footprint (tools/lib/Gen.layout):
- `front`: rows behind the game's fixed area (the spawn is at +Z; rows go toward -Z), each row
  centred on X = 0, a walkway between rows; `back`: the same rows, starting a new row after the
  front ones; `left` / `right`: columns beside everything placed, from the spawn's side back.
  Ties: `order`, then feature id, then footprint id (deterministic).
- Every footprint is axis-aligned and its FRONT faces +Z, the spawn side.
- The result is `Registry.world[owner][id] = { x, z, w, d }` (owner = feature id, or `game`).
  Read it with `Shared.Core.World`: `World.place(owner, id) -> { x, z, w, d, center, cframe }?`,
  `World.placeOr(owner, id, x, z, w?, d?)` (a stand-in outside a generated game), `World.at(place,
  lx, ly, lz)`, `World.floorY`, `World.bounds`. Lay parts out as local offsets from `center`.
- Hand-placing: `studstart.json` `world.<feature>.<footprint> = { x, z }` (then it's an obstacle for
  the rest). A feature may also keep its own position setting (afkpit's `origin`).
- The core check fails on two footprints closer than the margin, or one off the baseplate; a
  feature's check should prove its parts stay inside its footprint (crates does) and that no two
  flat faces share a plane (z-fighting: `Shared.Core.Coplanar.scan(folder, { floorY })`, pure,
  in Lune and in a smoke script; freerewards does) and that every placed model stands on its
  floor or support, neither sunk into it nor floating over it (`Shared.Core.Ground.scan(folder,
  { floorY, supports? })`: each child of the folder is one model, a model with the attribute
  `GroundSkip = true` floats on purpose; same places, freerewards does; unit tests:
  `tools/checks/ground.luau`). In Studio, over a whole map or plot:
  `require(game.ReplicatedStorage.Shared.Core.Ground:Clone()).scan(workspace.<Folder>, { floorY = 0, supports = { workspace.<Plot> } })`.

## Smoke scripts
`smoke.luau` is pasted into Studio's `execute_luau` (Server) while Playing with one player; it
drives the feature through `game.ServerStorage.DevHook:Invoke(player, action, value)` and the save,
and returns a string starting with `PASS` or `FAIL`.
Studio's command context gets its OWN, empty copies of every module, so a smoke script never
`require`s Core.Data / Core.Store: it reads the live save with the core Dev action
`save` (`hook:Invoke(p, "save", "Counters.AfkSeconds").Value`) and test-buys with `buy`
(`hook:Invoke(p, "buy", "StarterPack").Ok`).

The generated project maps every installed feature's `smoke.luau` to `ServerStorage.Smoke.<id>`
(a ModuleScript) and `src/smoke/RunAll.luau` to `ServerStorage.Smoke.RunAll`. To run them all, paste
`return require(game.ServerStorage.Smoke.RunAll:Clone())` into execute_luau (Server) while Playing:
a summary line, then one PASS / FAIL / ERROR line per feature in start order. One feature:
`return require(game.ServerStorage.Smoke.<id>:Clone())`. (Clone: a ModuleScript runs once per
instance.) They're inert on a live server: nothing requires them.

## Skins
A feature that draws its own world or game art (the mini games' scenes, obstacles and pickups)
ships it as a neutral default and keeps everything theme-specific in ONE shared data module, its
skin, declared in the manifest (`skin = "shared/<Module>"`): display names, blurbs, palettes,
colours, image ids, sounds, and each drawn thing as a kind name its client art module draws
(`Art.draw[kind]`, `Art.layers[kind]`: a game adds its own kinds there). The rules (numbers,
hitboxes, timings, save and board keys, ids) stay in the feature's config and never change with
the look. The rule for games: **a feature keeps its gameplay but takes the game's own theme.**
The skin has `themed = false` in the catalog; the game sets `themed = true` once it has
reskinned it. Until then `lune run doctor` warns (rule `theme`, fix "reskin the <feature> to this
game's theme: <skin>.luau") and `--launch` fails. The feature's checks prove its skin is complete
(every kind drawn, every palette full, the UI's names taken from it). `catalog/minigames` is
the example (`shared/MinigameSkin`, `client/Art`).

## The trailer flag
`Shared.Core.Trailer` (core) is the ONE "trailer active" flag. The catalog feature `trailer` sets
it on the player it films (attribute `TrailerShot`, plus `TrailerMode` between shots); without
that feature it is always false.
- `Trailer.active(player?)`: a shot is running. **Every timed pop-up a feature draws itself (an
  offer, an invite card, a banner, an auto-opened window) checks it and stays quiet.** The core
  App already drops toasts and "+N" pops and opens only the shot's own windows (`App.hold`), so
  anything that goes through `ctx.App` / `ctx.Notify` is covered.
- `Trailer.musicHeld(player?)`: a shot or trailer mode: the core Sounds plays no music (SFX stay).
- `Trailer.pinnedSeed()`: Studio only, the world seed an agent pinned (Workspace
  `TrailerWorldSeed`): a procedural world reads it at Start so every take frames the same world.

## Markers
`-- TODO(agent): <what to decide>` marks what a game must make its own (quest kinds, reward
values, theme). `add` lists them; `lune run doctor --launch` fails while any is left.
