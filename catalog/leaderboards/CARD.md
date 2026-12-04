# leaderboards (Leaderboards)

Global, all-time leaderboards on posts in the world. Ported from DigPower's world boards via
HarvestHex (both shipped): StudKit WorldBoard faces, a scrolling top 50, "Your rank" under each.

- **Player sees:** up to 3 posts (default: Top {{currency}} = `CurrencyEarned`, Top Steps =
  `PlateSteps`) behind the Foo plate, facing the spawn. Gold / silver / bronze bars for 1-3,
  avatars, 10 rows at a time (scroll with the wheel or a drag), and their own rank line
  ("Your rank: #1,204", "#1,001+" past the deep read).
- **How it works:** OrderedDataStores (one per board): changed scores written every 120 s and on
  leave, the top 50 read every 300 s (names in one UserService call), then deeper (to #1,000)
  for ranks while the request budget allows; errors back off and keep the last top 50. In Studio
  without DataStore access the posts show this server's players. The owner, `Config/Game.admins`
  and `BoardConfig.Hidden` are never on the live boards.
- **Files:** `shared/BoardConfig` (the boards; the posts stand in the world layout's `posts` footprint, a row behind the crates), `shared/BoardMath` (pure:
  scores, ranks, the rows attribute, mock rows), `server/BoardPosts` (the post parts),
  `server/BoardService` (stores, publishing), `client/BoardClient` (faces in PlayerGui),
  `checks/leaderboards`, `smoke.luau`.
- **Plugs into:** no save field, no remotes, no HUD; dev `boardsMock` (true / false),
  `boardsRefresh`; reads counters (`CurrencyEarned`, `PlateSteps` by default; any counter key).
- **Settings:** none. The agent marker in `shared/BoardConfig`: this game's boards and their
  spot. Top Spenders (`@robux`) stays off until the game has a "Show me on Top Spenders" setting.
- **Text:** `shared/Text.luau` (1 keyed sentence, `docs/localization.md`): "Your rank: #12", built by the server in each player's language (`BoardMath.youLine` with the player).
- **Prove it:** `lune run check-one leaderboards`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Then look at a post: bars, your rank, scroll it.
