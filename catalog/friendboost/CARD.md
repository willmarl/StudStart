# friendboost (Friend Boost)

More currency for each Roblox friend in your server (multiplier +{{per}} each, up to {{max}}
friends), shown as a "+N%" bonus. Ported from HarvestHex's friend boost (Common/BoostService).

- **Player sees:** a "Friends" icon top right (badge = friends here). The window: the bonus now on
  a big card, "N friends here", the rule, and Invite Friends (Roblox's invite prompt).
- **Files:** `shared/FriendMath` (rules, pure), `server/FriendBoostService` (counts friends, sets
  the attribute, adds the Boosts source), `client/FriendBoostClient` (the same source on the
  client), `client/FriendBoostWindow`, `checks/friendboost`, `smoke.luau`.
- **Plugs into:** Boosts source `friends` (currency only, both sides); player attribute `Friends`
  (0..max); HUD liveops `friends` (badgeAttr `Friends`); window `friendboost`; dev `friends`
  (value n = fake friends, -1 = the real count). No save field, no remotes.
- **How the server counts:** player:IsFriendsWith (pcall, cached per pair), recounted when anyone
  joins or leaves. A Boosts source sees only the save, so the server keeps each count by save
  table (a weak map).
- **Settings:** `per` (default 0.10), `max` (default 5): `lune run add friendboost --set per=0.05`.
- **Text:** `shared/Text.luau` (2 keyed sentences, `docs/localization.md`): "{currency} bonus" and "N friends here".
- **Prove it:** `lune run check-one friendboost`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Look at: the badge with fake friends, the Foo plate paying
  more with friends, the window and the invite prompt.
