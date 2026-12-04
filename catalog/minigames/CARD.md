# minigames

Three 2D arcade games at the AFK Pit, played in a window while your character stands in the pit:
a runner (Spike Dash), a flappy flyer (Drone Flight) and a catcher (Gem Catch), first built for
DigPower. Needs `afkpit`. **Every game reskins them to its own theme** (below).

- **Player sees:** a "MINI GAMES" arcade pad in the AFK Pit; stepping on it opens the window:
  three game cards (a still of the game, "Best: n", Top 10, Play). A game starts on the first
  tap ("Tap to start!"), ends with Game Over, the score, the best, the reward and Play Again /
  Top 10. A Top 10 per game (global, the owner off it) with a pinned "You" row. Your avatar runs
  and jumps in Spike Dash and Gem Catch (its R15 rig in a ViewportFrame).
- **Rules:** the server clamps a run's score to what the game's curves allow in the time that
  passed (no countdown: the first input starts both clocks), rejects absurd ones; a run's tier
  pays its Amount of {{currency}}, 15 rewarded runs a UTC day; bests and the boards count every
  run. The best tier never pays more than `RewardPerMinuteMax` a minute of play.
- **Files:** `shared/MinigameConfig` (every rule and number, tiers, the board), `shared/MinigameSkin`
  (the look: names, palettes, scene layers, drawn kinds, colours, sounds), `shared/MinigameMath`
  (pure rules), `shared/MinigameSave` (`d.Minigames = { Best, Runs, Day, DayRuns }`),
  `server/MinigameService`, `server/MinigameBoards` (the Top 10s: OrderedDataStores),
  `client/MinigamesClient` (the arcade, the Studio API), `client/MinigamesWindow`,
  `client/SpikeDash` / `DroneFlight` / `GemCatch` (the games), `client/Art` (how each kind and
  scene layer is drawn, all GUI frames), `client/Avatar`, `client/Input` (sinks the keys),
  `client/Kit`, `checks/minigames`, `smoke.luau`.
- **Plugs into:** save field `Minigames`; remotes `StartMinigame`, `FinishMinigame`,
  `GetMinigames`, `GetMinigameTop`, `MinigameRig`; window `minigames`; dev `minigamesGo`,
  `minigamesCap`, `minigamesNewDay`; analytics `MinigameStart`, `MinigameEnd`, source
  `Minigame`; counter `MinigameRuns`; attributes `MinigameBest<Id>`, `MinigameLeft`,
  `MinigameCap`, `MinigameResetAt`; the AFK Pit's `arcade` slot; manifest `skin`.

## Reskin for your game
The rule: **a game's mini games keep their gameplay but take the game's own theme and look.** The
catalog ships a neutral default (sky, hills, cliffs, spikes, bombs, rockets, a copter, crystals);
`lune run doctor` warns ("theme") until the game's `shared/MinigameSkin.luau` says
`themed = true`, and `--launch` fails on it. All of it is data in that one file (its header
documents every field):
1. **Names:** each game's `name` and `blurb` (cards, play header, Top 10 tabs), the window's
   `text` (title, subtitle, the pit message, the arcade sign), the controls lines. Internal ids
   (`SpikeDash`, `DroneFlight`, `GemCatch`, gem ids) stay: they are save and board keys.
2. **Colours:** card `color`s, `look` (header variant, icon, the dark backdrop), `palettes`.
3. **Kinds:** each hazard role (`row`, `ball`, `flyer`, `pillar`, `drop`), Drone Flight's
   `player` and each gem's `pickups` kind name an `Art.draw.<kind>`; each `scene` entry names an
   `Art.layers.<kind>`. Reuse one or add your own in `client/Art.luau` (a dino egg, a jungle
   layer); a drawing fills the box it's placed in, the hitboxes stay the config's.
4. `themed = true`; `lune run check-one minigames` proves every kind is drawn, every palette
   complete and the window's names come from the skin.
Never change `MinigameConfig` for a theme: speeds, hitboxes, timings and tiers are the rules.

- **TODO(agent):** the reskin above; the tiers' Amount from this game's income
  (`MinigameConfig`); a mini-games icon for the window (`look.icon`).
- **Text:** `shared/Text.luau` (9 keyed sentences, `docs/localization.md`): "Best: 290", the game-over reward line's variants, the rewarded-runs tooltip. FinishMinigame sends the reward list; the window words it (`RewardMath.lines`). The skin's names and fixed text stay plain strings (automatic translation).
- **Prove it:** `lune run check-one minigames`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`; then from the Client context
  `game.Players.LocalPlayer.PlayerGui.MinigamesApi:Invoke("play", "SpikeDash")` and play one.
