# inventory

Everything a player owns in one window: the inventory's own items (gems, keys, potions...) and,
when `pets` is installed, every pet. Small and generic: one item shape for every source
(Shared InventoryMath.all), so a new kind of owned thing is one more block there.

- **Player sees:** an Items button on the left nav. The window: a grid of item cells (rarest
  first; pets as their 3D models), tabs by kind in the header (All / Items / Pets) when there is
  more than one kind, and a detail panel (the card, rarity, level; a pet's "Open Pets").
- **Files:** `shared/InventoryConfig` (the items: id, name, kind, rarity, icon), `shared/InventorySave`
  (`d.Inventory = { NextId, Items }`), `shared/InventoryMath` (rules + the sources, pure),
  `shared/InventoryRewards` (kind `item`), `server/InventoryService` (Dev levers),
  `client/InventoryWindow`, `checks/inventory`, `smoke.luau`.
- **Plugs into:** save field `Inventory`; HUD nav `inventory` ("Items"); window `inventory`;
  dev `inventoryGive`, `inventoryClear`; reward kind `item`. Reads `pets` when installed (not a
  dependency: it works without pets).
- **Make it yours:** the marked lines in `shared/InventoryConfig` (the items; icons are StudKit
  keys or uploaded ids: detailed icons only). Give items with a reward `{ kind = "item", item = id }`
  or `InventoryMath.add(d, id)` inside a `Data.Update`.
- **Text:** `shared/Text.luau` (3 keyed sentences: the reward line, "Lv N" and "Level N"; item names are parameters). A pet's stat comes from pets' keyed boost.
- **Prove it:** `lune run check-one inventory`; in Studio, Play, paste `smoke.luau` (Server):
  expect `PASS`; open Items.
