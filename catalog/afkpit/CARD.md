# afkpit

An AFK area: stand on a spot and it pays {{currency}} every second. DigPower's Practice Pit
(park at a node and train while AFK), as stud-styled pads instead of ore nodes.

- **Player sees:** a sand floor with an "AFK PIT" sign and six coloured spot pads, each labelled
  with its name, its multiplier and what it needs ("OPEN", "3 Rebirths", "R$ 69"). On an open
  spot: "+N" over your head and by the counter every second. On a locked one: a toast once
  ("Needs 3 Rebirths"); a Robux spot has an "Unlock" prompt that buys its pass.
- **Rules:** rate x the spot's Mult x the multiplier stack a second, whole units (the fraction
  carries). Spots 2-4 need d.Counters.Rebirths (the rebirth feature writes it; without it they
  stay locked), 5-6 a game pass.
- **Files:** `shared/AfkPitConfig` (tiers, rate, the floor), `shared/AfkPitMath` (layout, zone,
  unlocks, pay: pure), `shared/AfkPitSave` (`d.AfkPit = { Seconds, Earned }`),
  `server/AfkPitService` (builds the pit, pays), `client/AfkPitClient` (the "+N", the unlock
  prompt), `checks/afkpit`, `smoke.luau`.
- **Plugs into:** save field `AfkPit`; event `AfkPitGain`; passes `AfkEmerald` (R$ 69),
  `AfkPrism` (R$ 299); dev `afkpitGo` (value = spot), `afkpitPasses`; analytics source
  `AfkPit` (batched a minute); counters `AfkSeconds`, `CurrencyEarned` (reads `Rebirths`);
  attribute `AfkSpot`; `workspace.AfkPit`. The minigames feature puts its arcade in the
  layout's `arcade` slot and uses `AfkPitMath.inZone`.
- **Settings:** `origin` ("" = the world layout's `pit` footprint, beside the rows near the spawn; or "x, y, z" to hand-place it), `rate` (default 1).
- **TODO(agent):** the tiers and the rate from this game's income (`AfkPitConfig`), the look.
- **Text:** `shared/Text.luau` (2 keyed sentences: the locked-spot toasts; spot names are parameters). The pit's world labels and sign are fixed text, built once from the config.
- **Prove it:** `lune run check-one afkpit`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`.
