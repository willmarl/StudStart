# freerewards (Free Rewards)

A one-time reward for joining the game's Roblox group. "Like the Game!" is asked but never paid
(no API sees a like; rewarding one breaks Roblox policy). Ported from HarvestHex's FREE REWARDS
chest; the station from DinoDig's.

- **Player sees:** a station in the world (no HUD button): a blue treasure chest with gold
  corners, straps and lock on a slate plinth, its lid open over a glowing heap of gold with
  sparkles and a "FREE!" badge; in front, a gold plate under "FREE REWARDS / Like + join the
  group". Stepping on the plate opens the window; stepping off closes it (only if it's still the
  open one). Once you've claimed, your own view of the station stops glowing, the badge goes and
  the label says "Claimed" (it stays as decoration). The window: the reward card ("FREE!")
  left; "Complete:" with Like the Game! (thanks you only) and Join the Group! (Roblox's join
  prompt) right; Claim under them, lit once joined.
- **Files:** `shared/FreeRewardsConfig` (group, reward, words: edit here), `shared/FreeRewardsMath`
  (rules, pure), `shared/FreeRewardsSave`, `shared/FreeStation` (the station: builder, plate
  test, attribute sync, claimed look; pure, about 36 parts), `server/FreeRewardsService`,
  `client/FreeRewardsClient` (the plate opens the window; your own claimed look),
  `client/FreeRewardsState`, `client/FreeRewardsWindow`, `checks/freerewards`, `smoke.luau`.
- **Plugs into:** save `FreeRewards = { Claimed }`; remote `FreeRewardsClaim`; world footprint
  `station` (16 x 24, zone front: the first row behind the spawn, after the crates); workspace
  `FreeRewards` (`Station`, `Pad` + `PadRim`, `FreeLabel` on the pad, `FreeBadge` on the heap);
  player attributes `FreeRewardsOnPad` (the server's plate poll), `FreeRewardsOpen`,
  `FreeRewardsClaimed`; window `freerewards` (opened from the plate); no HUD entry; dev `group`
  (simulate membership), `freeRewardsReset` (+ hook-only `freeRewardsClaim`); analytics
  `FreeRewardsClaim`, source `FreeRewards`. Its check uses the core's `Shared/Core/Coplanar` and `Shared/Core/Ground`.
- **Settings:** `groupId` (default 0 = "Coming soon" live; Studio can simulate a member) and
  `groupName`: `lune run add freerewards --set groupId=<id> --set groupName="<name>"`.
  Hand-place the station: `studstart.json` `"world": { "freerewards": { "station": { "x": .., "z": .. } } }`.
- **The server re-checks membership** (IsInGroupAsync, then GetGroupsAsync, which isn't cached,
  so a join this session counts) and grants in one save update, once per account.
- **TODO(agent):** the group id and the reward (FreeRewardsConfig); the chest's colours if blue
  and gold don't fit the game (FreeStation).
- **Text:** `shared/Text.luau` (1 keyed sentence, `docs/localization.md`): "Join {group} on Roblox" (the group's name stays English).
- **Prove it:** `lune run check-one freerewards` (the rules; no HUD entry; the station builds
  under 45 parts, inside its footprint with its plate, no coplanar faces, on the floor, claimed look and back;
  the plate's attribute flips and the window's open / close edge). In Studio, Play and paste
  `smoke.luau` into execute_luau (Server): expect `PASS` (it walks onto the plate and off).
  Look at: the station from the spawn and up close, the window from the plate on PC and phone
  (task rows are the tap targets), the join prompt, Claim, the station dimmed after.
