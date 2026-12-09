# rebirth

Start over for a permanent multiplier: DigPower's rebirth ladder and Rebirth window, on the
game's one currency ({{currency}}).

- **Player sees:** a pink "Rebirth" button in the left nav with how close the next rebirth is
  ("57%" in red, a green "READY" when affordable; none at Max). The window compares "Now / Rebirth N" with "Rebirth N+1" (the {{currency}}
  multiplier, x1 -> x2 -> x3 ...), the {{currency}} bar over the buttons, Rebirth (dark until the
  bar is full: a click offers the cheapest pack that covers the rest) and Skip Rebirth (R$ 49).
- **Rules:** rebirth r+1 costs `First[r+1].Cost`, then `BaseCost x CostGrowth^(r-#First)`; the
  fields in `RebirthConfig.Resets` go to 0 (the currency always); counters, passes and the
  count stay. At `Max` nothing (not even Robux) rebirths.
- **Files:** `shared/RebirthConfig` (the ladder, Resets), `shared/RebirthMath` (pure rules),
  `shared/RebirthSave` (`d.Rebirth = { Count }`), `server/RebirthService`,
  `client/RebirthClient`, `client/RebirthWindow`, `checks/rebirth`, `smoke.luau`.
- **Plugs into:** save field `Rebirth`; remote `Rebirth`; HUD nav `rebirth` (progressAttr
  `RebirthProgress`; `RebirthReady` stays set too); window `rebirth`; Boosts source `rebirth` (the currency only); product
  `SkipRebirth` (R$ 49); dev `rebirthAfford`, `rebirthNow`, `rebirthReset`; analytics
  `Rebirth`, `SkipRebirth`, sink `Rebirth`; counter `Rebirths`; attributes `Rebirths`,
  `RebirthReady`, `CanRebirthMore`.
- **TODO(agent):** the ladder from this game's income (pacing) and what else a rebirth resets
  (`RebirthConfig`), and anything else it does (send the player home: `RebirthService`).
- **Text:** `shared/Text.luau` (4 keyed sentences: the multiplier, the rebirth toast / grant line, the "Rebirth N" titles, the cost refusal; the currency's name is a parameter).
- **Prove it:** `lune run check-one rebirth`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Then open the Rebirth window from the nav.
