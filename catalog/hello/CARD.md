# hello (example feature)

The smallest feature that uses every plug-in point once. Copy its shape when making a new one;
delete it from a real game (`lune run remove hello`).

- **Player sees:** a "Hello" icon top right (badge "!" while today's wave is open). Its window
  shows the wave count and a Wave button: the first wave each UTC day pays {{reward}} {{currency}}.
- **Files:** `shared/HelloSave` (save `d.Hello = { Waves, Day }`), `shared/HelloMath` (rules,
  pure), `shared/HelloRewards` (reward kind `waves`), `server/HelloService`, `client/HelloClient`,
  `client/HelloWindow`, `checks/hello`, `smoke.luau`.
- **Plugs into:** save field `Hello`; remote `HelloWave`; HUD liveops `hello` (badgeAttr
  `HelloReady`); window `hello`; dev `helloNewDay`, `helloWaves`; reward kind `waves`; Boosts
  source `hello` (+1% currency per wave, max +10%); product `HelloWaves` (R$ 19, +10 waves);
  analytics `HelloWave`, source `Hello`; counter `Waves`.
- **Settings:** `reward` (default 25), `icon` (default `star`).
- **Text:** `shared/Text.luau` (2 keyed sentences, `docs/localization.md`): "Waves: 12" (`Loc.t`, the window) and "+10 Waves" (the reward kind: `Loc.forPlayer` on the server's grant). Copy this: every sentence with a changing part gets a key, fixed text stays a plain string.
- **Prove it:** `lune run check-one hello`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`.
