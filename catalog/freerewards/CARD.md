# freerewards (Free Rewards)

A one-time reward for joining the game's Roblox group. "Like the Game!" is asked but never paid
(no API sees a like; rewarding one breaks Roblox policy). Ported from HarvestHex's FREE REWARDS
chest.

- **Player sees:** a "Free" gift icon top right ("!" until claimed; the icon hides once claimed).
  The window: the reward card ("FREE!") left; "Complete:" with Like the Game! (thanks you only)
  and Join the Group! (Roblox's join prompt) right; Claim under them, lit once joined.
- **Files:** `shared/FreeRewardsConfig` (group, reward, words: edit here), `shared/FreeRewardsMath`
  (rules, pure), `shared/FreeRewardsSave`, `server/FreeRewardsService`,
  `client/FreeRewardsWindow`, `checks/freerewards`, `smoke.luau`.
- **Plugs into:** save `FreeRewards = { Claimed }`; remote `FreeRewardsClaim`; HUD liveops
  `freerewards` (badgeAttr `FreeRewardsOpen`, hideAttr `FreeRewardsClaimed`); window
  `freerewards`; dev `group` (simulate membership), `freeRewardsReset` (+ hook-only
  `freeRewardsClaim`); analytics `FreeRewardsClaim`, source `FreeRewards`.
- **Settings:** `groupId` (default 0 = "Coming soon" live; Studio can simulate a member) and
  `groupName`: `lune run add freerewards --set groupId=<id> --set groupName="<name>"`.
- **The server re-checks membership** (IsInGroupAsync, then GetGroupsAsync, which isn't cached,
  so a join this session counts) and grants in one save update, once per account.
- **TODO(agent):** the group id and the reward (FreeRewardsConfig). Optional: a world chest or
  pad that opens this window (`ctx.App.open("freerewards")` from a game controller), as HarvestHex
  did with its FREE REWARDS chest.
- **Prove it:** `lune run check-one freerewards`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Look at: the window on PC and phone (task rows are the
  tap targets), the join prompt, Claim.
