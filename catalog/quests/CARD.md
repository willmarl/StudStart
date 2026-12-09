# quests (Quests)

Up to 3 daily quests (new at 00:00 UTC) and 4 weekly quests (new Monday 00:00 UTC), claimed in a
Quests window. Ported from DigPower's quests via HarvestHex (both shipped).

- **Player sees:** a "Quests" button top right with the count of quests ready to claim. Its window:
  Daily / Weekly tabs (the count ready on each), one row per quest (icon, text, bar, reward chips,
  Claim), the reset countdown, and a bonus row for finishing the whole daily set. A "Quest
  complete!" toast when a quest finishes while they play (`QuestMath.newlyDone`; not on join).
- **How it counts:** a quest is the GROWTH of one core counter (`d.Counters`) since it was dealt.
  So a quest about anything is a counter key: the game's loop (or a feature) calls
  `ctx.Counters.add(player, "GemsFound")` and a kind in `shared/QuestConfig` names `GemsFound`.
  Kinds of other features (`Play` = playtime's `PlaySeconds`, `Spins` = spin's `SpinsSpun`,
  `Crates` = crates' `CratesOpened`, `Rebirths` = rebirth's `Rebirths`) are used only when that
  feature is installed. Targets scale with the player's own average per quest day (floors).
- **Files:** `shared/QuestConfig` (kinds, targets, rewards), `shared/QuestMath` (rules, pure),
  `shared/QuestSave` (save `d.Quests`), `server/QuestService`, `client/QuestsWindow`,
  `checks/quests`, `smoke.luau`.
- **Plugs into:** save field `Quests`; remotes `GetQuests`, `ClaimQuest`; HUD liveops `quests`
  (badgeAttr `QuestsReady`); window `quests`; dev `questsFinish`, `questsReset`, `questsClaim`
  ("Daily:1"); analytics `QuestClaim`, `QuestBonus`, source `Quest`; reads every counter.
- **Settings:** none. The agent marker in `shared/QuestConfig`: this game's own kinds (one per
  counter its loop writes), drop Plate / Earn with the Foo plate, the rewards for this economy.
- **Text:** `shared/Text.luau` (15 keyed sentences, `docs/localization.md`): the quest lines (QuestConfig kinds' `Text` functions), the progress / bonus rows, the reset countdown, the tab counts. The window makes the words from Kind / Target / Value and the reward lists; a game's own quest kinds add their keys there.
- **Prove it:** `lune run check-one quests`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Then open Quests, Dev "Quests: finish", claim a row.
