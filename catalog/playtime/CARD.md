# playtime (Playtime Gifts)

Seven free gifts a UTC day for minutes played today (2, 5, 10, 15, 25, 40, 60 MIN). Ported from
DigPower's playtime gifts via HarvestHex (both shipped).

- **Player sees:** a "Gifts" button top right with a count of gifts ready (hidden once all seven
  are claimed today). Its window ("Playtime Rewards", rainbow title): 4 + 3 cards, each with a
  live countdown, a pulsing CLAIM when ready, CLAIMED after. A toast when a gift unlocks.
- **Files:** `shared/PlaytimeConfig` (the gifts and rewards), `shared/PlaytimeMath` (rules, pure),
  `shared/PlaytimeSave` (save `d.Gifts = { Day, Seconds, Claimed }`), `server/PlaytimeService`
  (the 5 s clock, remotes, attributes), `client/PlaytimeWindow`, `checks/playtime`, `smoke.luau`.
- **Plugs into:** save field `Gifts`; remotes `GetPlaytime`, `ClaimPlaytime`; HUD liveops
  `playtime` (badgeAttr `GiftsReady`, hideAttr `GiftsDone`); window `playtime`; dev
  `playtimeAdd` (minutes), `playtimeReset`, `playtimeClaim` (index); analytics `PlaytimeClaim`,
  source `Playtime`; counter `PlaySeconds` (lifetime seconds played: quests' "Play" kind reads it).
- **Settings:** none. The agent marker in `shared/PlaytimeConfig`: the rewards for this economy
  (add a feature's kinds, e.g. spins or an egg, to the later gifts).
- **Notes:** the clock writes the live save table without a push (the window asks the server);
  only time in the game counts; all seven reset at 00:00 UTC; never Robux, never paid random.
- **Text:** `shared/Text.luau` (1 keyed sentence, `docs/localization.md`): the card label "15 MIN". `GetPlaytime` sends data; the window words the labels and reward lines (`RewardMath.lines`) in the player's language.
- **Prove it:** `lune run check-one playtime`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Then open Gifts, Dev "Gifts: +5 min", claim two cards.
