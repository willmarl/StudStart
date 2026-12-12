# devgallery (Dev Gallery)

A dev-only QA area: every item the game has, its 3D model on a plinth with the icon the UI
shows for it on a board beside it, far off the map. And a filmed tour of it, cut into contact
sheets, so a fresh subagent can name each model and flag icon/model mismatches and primitive
models before the owner plays (vault `Engineering/Testing.md`: Before every owner playtest, 5).
Ported from BuildMarbleRun's devgallery, made generic.

- **Register the items:** `shared/GalleryItems` (the marked lines): `own` = the game's own
  items `{ id, name, kind, icon, build = fn() -> Model, give? }` (icon = a StudKit icon key or an
  `rbxassetid://` id; nil = its UI draws the model itself); `sources` = whole lists, already
  there for `pets` (models; their cards draw the model) and `inventory` (icons only) when they
  are installed. `GalleryItems.give(player, item, ctx)` gives an own item. Ships 3 placeholder
  items built from parts (the marked lines: replace them).
- **Dev panel:** "Gallery: go" (builds the floor once, moves you there), "Gallery: back" (the
  spawn), "Gallery: give one of every item" (each source's give + each own item's; says which it
  couldn't), "Gallery: tour (contact sheet)" (page 1; DevHook value = the page). Studio or
  `Config/Game.admins` only (Core/Dev).
- **Who sees it:** the server builds only a plain floor at `GalleryLayout.ORIGIN` (setting
  `originX`, default 4000); each dev's own client draws the displays (`client/GalleryClient`),
  normal players' clients never do. A **red label** = a problem: the model didn't build, it's
  too big for its cell (setting `cell`, default 24 studs), or its icon key is unknown.
- **The contact sheet:** `CAPTURE.md` (record the tour page by page with Studio's
  `video_capture`, `lune run tools/gallery/sheet`, the reviewer's prompt). The tour
  (`client/GalleryTour`, Dev value = the page, 12 items a page): red slate, item, red slate,
  item ...; each item framed on the left, its icon big on the right with its name, id and
  problems; the labels, the icon boards and the HUD hidden.
- **Files:** `shared/GalleryItems`, `shared/GalleryLayout` (places, seating, camera framing, the
  tour timeline; pure), `shared/GallerySheet` (slates, holds, crop, index; pure),
  `server/GalleryService`, `client/GalleryClient`, `client/GalleryTour`, `checks/devgallery`,
  `smoke.luau`, `CAPTURE.md`; the game's `tools/gallery/sheet.luau`.
- **Prove it:** `lune run check-one devgallery` (every item builds in Lune with a part that
  draws, ids unique, icons resolve, each model seated on its plinth passes `Shared/Core/Ground`,
  fits its cell, no two displays overlap, far off the map, the tour and the slate finder). In
  Studio, Play and run `smoke.luau` (execute_luau, Server): expect `PASS`. Then the sheet.
