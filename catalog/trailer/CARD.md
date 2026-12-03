# trailer (Trailer director)

The dev-only trailer director (the vault's `Launch/Trailer.md`): the game films its own trailer
shots under red slates, an agent records them with ffmpeg (RECORD.md), and
`lune run tools/trailer/assemble` cuts the 40 s, 15 s and 9:16 edits. Ported from SpiritDrift.

- **The shot list:** `shared/TrailerShots` (one config: the director films from it, the
  assembler cuts and captions from it, the checks validate it). Ships 3 placeholder shots that
  film in any fresh game, `draft = true`, the 40 s structure and the 15 s cut (`short`), the
  drop on the S01 -> S02 cut at 1.5 s, `PRELUDE` (the baseline every shot starts from), the seeds
  (settings `seed`, `worldSeed`), and the game's hide lists (`hud`).
- **A shot:** pure red slate (255, 0, 0) -> PRELUDE + setup on the server through the game's own
  Dev levers (`dev`), silent save writes (`currency`, `save`), the player's spot (`place`) and
  the game's own steps
  (`customSteps` + `server/TrailerSteps`) -> `settle` -> the camera sits at the move's first key,
  the client waits for steady frames (`steadyMax`, default 4 s), the pilot's lead-in (keys with
  t < 0) gets the player moving -> the slate drops on the move's first frame -> beats on their
  times -> dur + 0.4 s -> a 1 s red end slate -> everything back.
- **The trailer flag** (core, `Shared/Core/Trailer`): `Trailer.active(player)` is true while a
  shot runs. The core App drops toasts and "+N" pops and opens only the shot's windows
  (`App.hold`); the core Sounds holds the music (also between shots in trailer mode). **Every
  timed pop-up of the game's own checks `Trailer.active`** (offers, invites, banners).
- **UI modes** (`client/TrailerHud`): full / popups / clean; chat, cursor, player list, the DEV
  button and Robux UI (Shop nav, the currency "+") are off in every mode.
- **Camera** (`client/TrailerCam` + `TrailerMath.camAt`): chase (the game's own), dolly or orbit
  in the subject's frame. **Subjects** (`client/TrailerSubjects`): player, fight, target (a model
  the game tags `TrailerTarget`), world (an anchor tagged `TrailerAnchor`, or a point).
- **Pilot** (`client/TrailerPilot`): drives the character with Humanoid:Move; a vehicle game
  swaps `set` / `release` for its own input table.
- **Dev buttons:** `Trailer Sxx: <name>` per shot (pinned to the list by the check), all shots as
  one reel, stop, music back, slate test. Backslash stops a shot.
- **Agent triggers:** Workspace `TrailerPlay = "S03"` / `TrailerReel = "all"` (Studio, Server
  datamodel); the answer is the player's `TrailerLast` / `TrailerReelLast`.
- **Refusals:** Studio only; Studio API access must be OFF (a shot rewrites the save); a
  multi-place game films each shot in its `place` (Workspace `PlaceRole`).
- **Files:** `shared/TrailerShots`, `shared/TrailerMath` (pure: camera, pilot keys, slates, the
  cut, the validator), `server/TrailerService`, `server/TrailerSteps`, `client/TrailerClient`,
  `client/TrailerHud`, `client/TrailerCam`, `client/TrailerSubjects`, `client/TrailerPilot`,
  `checks/trailer`, `smoke.luau`, `RECORD.md`; the game's `tools/trailer/assemble.luau`.

**The game still writes:** the real shot list (and the manifest's `dev` lines to match), PRELUDE's
resets and seed levers, the caption claims (`checks/trailer`: computed from the configs), its
custom steps, its subjects (tags or `TrailerSubjects`), a vehicle pilot if it has one, the hide
lists, `Trailer.active` in its own pop-ups, `Trailer.pinnedSeed()` in a procedural world.

Prove it: `lune run check-one trailer`; in Studio, Play and run `smoke.luau` (execute_luau,
Server): expect `PASS` (it films the first shot twice end to end, through the Dev hook and
the TrailerPlay attribute: the same save both takes).
