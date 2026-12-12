# The gallery contact sheet (the agent, no owner)

Before every owner playtest (vault `Engineering/Testing.md`, item 5): every model beside its
icon, reviewed by a fresh subagent who has not seen the code. One Studio per chat, your own
(the vault's `Tools/studio-launch.ps1 -Owner <you>`, closed with `Tools/studio-close.ps1`).

## Record
1. `lune run check` passes; build the place (`rojo build -o <scratch>/<Game>.rbxl`, never into
   `build/`) and open it with `studio-launch.ps1`. It may stay behind other windows: Studio's own
   recorder films the game view, not the screen (ffmpeg gdigrab sees a background Studio's view
   as white).
2. Play (one player). Each page of the tour (12 items, about 28 s) is one recording, because
   Studio's `video_capture` stops at 30 s. For page 1, 2, ... (until `Page == Pages`):
   - `video_capture` (Client) `is_start = true`;
   - execute_luau (Server), which waits for the page to end:
     ```lua
     local p = game.Players:GetPlayers()[1]
     local r = game.ServerStorage.DevHook:Invoke(p, "galleryTour", 1)   -- the page
     task.wait(r.Seconds + 1)
     return r   -- { Page, Pages, From, To, Count, Total, Seconds }
     ```
   - `video_capture` `is_start = false`: note the `artifacts.video` path.
3. From the game folder, the recordings in page order:
   ```
   lune run tools/gallery/sheet -- --video <page 1 .mp4> --video <page 2 .mp4>
   ```
4. Out: `.qa/gallery/sheet-K.png` (4 x 3 frames each), `frames/NNN.png`, `index.md`. The
   first line says how many items it found; a WARN means a page or a slate was missed
   (re-record that page).

## Review (a fresh subagent)
Give it ONLY the sheet PNGs and this prompt (not index.md, not the code):
> Each frame shows one game item: a 3D model on a grey plinth on the left, and on the right the
> icon the game's UI shows for it, with its name, id and number. For every frame, by number:
> 1. say what the 3D model looks like in a few words, without reading the name;
> 2. MISMATCH if the icon shows a different thing than the model (or a different colour/kind);
> 3. PRIMITIVE if the model is a bare block, ball or cylinder where a real object should be,
>    or reads as unfinished; 4. GROUND if it floats over or sinks into its plinth;
> 5. UNREADABLE if it is cut off, too small, too dark or hidden.
> Answer as a list: `NNN: <what it is> | OK` or `NNN: <what it is> | <FLAGS>: <why>`.

Then compare its answers with `index.md`, fix every flag (the model, the icon, or the item's
registration), and record again until the list is all OK. Red text in a frame (the panel's
notes) is the gallery's own finding: fix those first.
