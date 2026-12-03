# daily (Daily Rewards)

A 7-day login calendar with two Robux shortcuts. Ported from HarvestHex (DigPower's Daily Login
window): one claim per UTC day, a missed day PAUSES the streak (never resets), day 7 finishes a
round.

- **Player sees:** a "Daily" icon top right ("!" while today's claim is open). The window: days
  1-6 a 3 x 2 grid, day 7 the tall card, stickers on days 6 / 7, today's card is the Claim button,
  the next day counts down. The bar: Skip Day (R$ 29) | countdown | Unlock All (R$ 99, "N DAYS!").
  A bought day shows a Collect popup.
- **Files:** `shared/DailyConfig` (the rewards: edit here), `shared/DailyMath` (rules, pure),
  `shared/DailyLayout` (the window's geometry, pure), `shared/DailySave`, `server/DailyService`,
  `client/DailyWindow`, `checks/daily`, `smoke.luau`.
- **Plugs into:** save `Daily = { Day, Last, Rounds }`; remotes `DailyClaim`, `DailyBought`
  (event); HUD liveops `daily` (badgeAttr `DailyReady`); window `daily`; products `DailySkip`,
  `DailyUnlockAll` (`shop = false`: sold only here); dev `dailyNext`, `dailyReset` (+ hook-only
  `dailyState`, `dailyBuy`); analytics `DailyClaim`, `DailySkip`, `DailyUnlockAll`, source
  `Daily`; counter `DailyClaims`.
- **Rules worth knowing:** Skip Day is refused until today's free claim is made; Unlock All is
  refused after day 7 today. A receipt always pays (today's open claim first, then the bought
  days; a complete round pays the next whole round). A bought day never rolls anything random:
  a reward with `paidAs` gives that instead.
- **TODO(agent):** the rewards (DailyConfig.rewards) and an exclusive first-round day 7
  (`firstDay7`, from an installed feature's reward kind). Create the two products on Roblox and
  put their ids in `Config/ProductIds`.
- **Text:** `shared/Text.luau` (9 keyed sentences, `docs/localization.md`): the card's "Day 3", the "Round 2" chip, the "N DAYS!" tag, the two countdowns, the receipt popup's title (the window words it: `DailyBought` carries the rewards and days) and the purchase toast (server, `Loc.forPlayer`).
- **Prove it:** `lune run check-one daily`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Look at: the calendar on PC and phone, Claim, the bar's
  TEST buttons, the Collect popup.
