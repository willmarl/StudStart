# crates (needs pets)

Bronze, silver and gold pet crates bought with {{currency}} (never Robux: no paid random items).
Each tier has its own spot in the world: a vehicle presenting its crate and a pad in front of it.
Standing on a pad opens THAT tier's window; opening hides the window while the station plays the
opening (the vehicle lifts, the crate shakes, the lid pops with a puff), then the pet is shown
and the window comes back. Ported from DigPower's crates and HarvestHex's egg stations.

- **Player sees:** three stations behind the Foo plate. The window (DigPower's crate window):
  the pets as rarity cards with their real odds (the rarest featured, OP!), the pity bar, the
  price huge, the pet storage chip, and three key tiles: E Open x1 ("Open Free" while a free
  crate is held), R Open x10 (all ten or none; the results popup, rarest first, OK / Again x10),
  T Auto (until stopped, out of money or room). A dark tile offers the cheapest currency pack;
  full storage offers +50 Pet Storage.
- **Files:** `shared/CrateConfig` (tiers: cost, pity, pool with odds, station and pad places),
  `shared/CrateSave` (`d.Crates = { Pity, Free, Opened }`), `shared/CrateMath` (rules, pure),
  `shared/CrateRewards` (kind `crate`: a free crate held until opened),
  `shared/CrateStationBuilder` (the three vehicles), `server/CrateService` (world + remote),
  `client/CratesClient` (pads), `client/CrateStations` (the opening), `client/CrateWindow`,
  `client/CrateReveal` (the x1 reveal), `client/CrateState`, `checks/crates`, `smoke.luau`.
- **Plugs into:** save field `Crates`; remote `OpenCrate(tierId, 1 | 10, free?)`; window `crate`
  (arg = tier id; no HUD button: the pads open it); dev `cratesPityNear`, `cratesFree`; reward
  kind `crate`; counters `CratesOpened`, `PetsGot`; analytics `CrateOpen`, `CratePity`, the
  currency sink `Crate`; workspace `Crates.Stations` / `Crates.Pads`; world footprint `stations`  (108 x 48, the first row behind the spawn; Shared/Core/World places it).
- **Make it yours:** the marked lines in `shared/CrateConfig` (names, prices, pools, the stations'
  local places inside the footprint; widen the manifest's `world` if you add a tier) and `shared/CrateStationBuilder` (the vehicles' theme).
- **Text:** `shared/Text.luau` (10 keyed sentences: reward lines, the pity bar, the reveal line, Auto and x10 toasts, the window's line; crate, pet, rarity and currency names are parameters). OpenCrate's refusals come back in the player's language; Auto shows the reason as its own toast.
- **Prove it:** `lune run check-one crates`; in Studio, Play, paste `smoke.luau` into
  execute_luau (Server): expect `PASS`; walk onto each pad, press E (the opening and the reveal),
  R (the x10 popup), T (Auto, then Stop); on a phone, tap the tiles.
