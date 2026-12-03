# Recording the trailer (the agent, no owner)

The vault's rule: the agent records the shots itself and reviews them on contact sheets; the
owner records only when this can't work (and is told why). One Studio per chat (the RAM gate),
closed with `Stop-Process -Id <pid>` when done.

## Before
1. The HUD and visuals are frozen (the vault's "When to record"). `lune run check` passes and
   `TrailerShots.draft` is false. Build the place (`rojo build -o build/<Game>.rbxl`).
2. Open the place in Studio. Game Settings > Security > Studio API access **off** (a shot
   rewrites the save; the director refuses otherwise). Close the Command Bar and any device
   emulator bar: they show in the capture.
3. A procedural world: pin it in the **Edit** datamodel before Play (execute_luau, Edit):
   `workspace:SetAttribute("TrailerWorldSeed", {{worldSeed}})` (TrailerShots.WORLD_SEED).
4. Play (one player). Make the game view big: maximize Studio, or a window title of its own.

## Record one reel (every shot, one file)
Start the capture first, in the background (PowerShell; `-t` = a generous length: about 8 s a shot):
```
ffmpeg -y -f gdigrab -draw_mouse 0 -framerate 60 -i "title=<Studio window title>" -t 160 -vf "crop=trunc(iw/2)*2:trunc(ih/2)*2" -c:v libx264 -preset ultrafast -crf 16 -pix_fmt yuv420p build/trailer/reel.mkv
```
(The crop: a window is often an odd number of pixels tall, which libx264 refuses.
`Get-Process RobloxStudioBeta | Select MainWindowTitle` gives the exact title; `-i desktop`
captures the whole screen instead. The slate finder reads only the frame's middle, so Studio's
toolbars round the game view don't matter for the cuts; for the FINAL recording, crop to the game
view: read its box off a first contact sheet and put `crop=W:H:X:Y` (even numbers) in `-vf`
instead. Never crop off the game's own top bar.)

Then trigger the reel from execute_luau (**Server**, while Playing), inside a `task.spawn` so the
MCP call returns at once (a long call drops):
```lua
task.spawn(function() workspace:SetAttribute("TrailerReel", "all") end)
return "started"
```
Poll (execute_luau, Server) until it is done, then stop waiting for ffmpeg (or let `-t` end it):
```lua
local p = game.Players:GetPlayers()[1]
return { left = p:GetAttribute("TrailerReelLeft"), last = p:GetAttribute("TrailerReelLast") }
```
`TrailerReelLast` lists each shot's result ("S03 ok", "S04 failed: why", "(2 setup warnings)").
One shot only: `workspace:SetAttribute("TrailerPlay", "S03")`, its answer in `TrailerLast`, its
file named `S03_<anything>.mkv` in a clips folder.

## Review, then cut
```
lune run tools/trailer/assemble -- --reel build/trailer/reel.mkv --contact
```
One `build/trailer/contact/Sxx.png` per shot: 8 frames from the slate drop, 0.25 s apart. Look at
each: did the lead-in run (moving on frame 1)? Is the subject framed? Did the beat land inside
the cut? No toast, offer, cursor or Dev button? A bad shot: fix its config, record it alone
(`TrailerPlay`) into a clips folder, and pass both (`--clips DIR` wins over the reel's take).

The cuts (after the final name: the cards are drawn from Config/Game.name):
```
lune run tools/trailer/assemble -- --reel build/trailer/reel.mkv --music track.ogg --music-drop <s>
lune run tools/trailer/assemble -- --reel build/trailer/reel.mkv --cut Full --no-vertical --brand-only --music <bgm.ogg> --music-start <s> --game-volume 1 --music-volume 0.7
```
`--placeholders` cuts an animatic before anything is recorded. Check each file is under 100 MB.
