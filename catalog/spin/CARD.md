# spin (Spin the Wheel)

A prize wheel: a free spin every 30 minutes, banked spins, the real odds printed on every slice,
a MEGA PRIZE with pity. Ported from HarvestHex (DigPower's wheel).

- **Player sees:** a "Spin" icon top right (badge = spins usable now). The window: the StudKit
  SpinWheel left, the legend (art, name, chance), "Free spin in 21:40" / "Free spin ready!", the
  Spin (n) button, and the 1 / 3 / 10 Spins packs (only where paid random items are allowed).
  A "Free spin ready!" toast when the free spin comes due while they play (`SpinMath.freeCameDue`;
  not on join, not for bought spins, which toast "+N Spins").
- **Files:** `shared/SpinConfig` (slices, packs, pity: edit here), `shared/SpinMath` (rules,
  pure), `shared/SpinLayout` (geometry, pure), `shared/SpinSave`, `shared/SpinRewards` (reward
  kind `spins`), `server/SpinService`, `client/SpinWindow`, `checks/spin`, `smoke.luau`.
- **Plugs into:** save `Spin = { NextFree, Banked, Spun, SinceMega }`; remote `SpinNow`; HUD
  liveops `spin` (badgeAttr `SpinsReady`); window `spin`; reward kind `spins` (any feature can
  grant spins); products `Spins1` R$ 19, `Spins3` R$ 49, `Spins10` R$ 149 (`shop = false`); dev
  `spinReady`, `spins`, `spinPityNext`, `paidRandom` (+ hook-only `spinNow`, `spinState`);
  analytics `SpinUsed`, source `Spin`; counter `Spins`.
- **Policy:** the server asks PolicyService per player (ArePaidRandomItemsRestricted; a failed
  lookup counts as restricted) and sets the attribute `PaidRandomOk`; the packs show and sell
  only then. Free and banked spins work everywhere. Never sell a spin as part of another Robux
  item (daily's bought days use `paidAs`).
- **TODO(agent):** the prizes (SpinConfig.segments: amounts that matter in this game). Create the
  three packs on Roblox and put their ids in `Config/ProductIds`.
- **Text:** `shared/Text.luau` (5 keyed sentences, `docs/localization.md`): Spin (n), the "n banked" chip, "+3 Spins" (`SpinMath.plusText`; the server's grant lines in the player's language), "You won: ...!" and the free-spin countdown.
- **Prove it:** `lune run check-one spin`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Look at: the wheel on PC and phone (labels drop to art + %
  on a phone), a spin's ease-out and toast, the packs row with TEST tags.
