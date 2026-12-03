# minigames

DigPower's Mini Games at the AFK Pit: Spike Dash (a runner), Drone Flight (a flappy game) and
Gem Catch, played in a window while your character stands in the pit. Needs `afkpit`.

- **Player sees:** a purple "MINI GAMES" arcade pad in the AFK Pit; stepping on it opens the
  window: three game cards (a still of the game, "Best: n", Top 10, Play). A game starts on the
  first tap ("Tap to start!"), ends with Game Over, the score, the best, the reward and Play
  Again / Top 10. A Top 10 per game (global, the owner off it) with a pinned "You" row. Your
  avatar runs and jumps in Spike Dash and Gem Catch (its R15 rig in a ViewportFrame).
- **Rules:** the server clamps a run's score to what the game's curves allow in the time that
  passed (no countdown: the first input starts both clocks), rejects absurd ones; a run's tier
  pays its Amount of {{currency}}, 15 rewarded runs a UTC day; bests and the boards count every
  run. The best tier never pays more than `RewardPerMinuteMax` a minute of play.
- **Files:** `shared/MinigameConfig` (every game number, tiers, the board), `shared/MinigameMath`
  (pure rules), `shared/MinigameSave` (`d.Minigames = { Best, Runs, Day, DayRuns }`),
  `server/MinigameService`, `server/MinigameBoards` (the Top 10s: OrderedDataStores),
  `client/MinigamesClient` (the arcade, the Studio API), `client/MinigamesWindow`,
  `client/SpikeDash` / `DroneFlight` / `GemCatch` (the games), `client/Art` (the scenes, all GUI
  frames), `client/Avatar`, `client/Input` (sinks the keys), `client/Kit`, `checks/minigames`,
  `smoke.luau`.
- **Plugs into:** save field `Minigames`; remotes `StartMinigame`, `FinishMinigame`,
  `GetMinigames`, `GetMinigameTop`, `MinigameRig`; window `minigames`; dev `minigamesGo`,
  `minigamesCap`, `minigamesNewDay`; analytics `MinigameStart`, `MinigameEnd`, source
  `Minigame`; counter `MinigameRuns`; attributes `MinigameBest<Id>`, `MinigameLeft`,
  `MinigameCap`, `MinigameResetAt`; the AFK Pit's `arcade` slot.
- **TODO(agent):** the tiers' Amount from this game's income (`MinigameConfig`); the scenes'
  theme (`client/Art`: a blocky quarry) and the drone's image; a mini-games icon for the window.
- **Text:** `shared/Text.luau` (9 keyed sentences, `docs/localization.md`): "Best: 290", the game-over reward line's variants, the rewarded-runs tooltip. FinishMinigame sends the reward list; the window words it (`RewardMath.lines`).
- **Prove it:** `lune run check-one minigames`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`; then from the Client context
  `game.Players.LocalPlayer.PlayerGui.MinigamesApi:Invoke("play", "SpikeDash")` and play one.
