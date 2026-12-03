# pets

A pet collection. Pets follow their owner, and every equipped pet adds its boost to the
{{currency}} multiplier (one Boosts source, "pets"). Crates (`lune run add crates`) are how
players get them; any reward can grant one too (reward kind `pet`).

- **Player sees:** a Pets button on the left nav. The window lists every pet (equipped first,
  then rarest; each card is the pet's 3D model), a detail panel (Equip / Unequip, Delete with a
  confirm), Equip Best and Unequip All, and header chips "out/slots" and "kept/storage" whose
  "+" prompts the +2 Pet Slots / +50 Pet Storage passes. Equipped pets walk behind every player.
- **Files:** `shared/PetConfig` (the pets: names, rarity, boost, look; slots and storage),
  `shared/PetSave` (`d.Pets = { NextId, List, Equipped }`), `shared/PetMath` (rules, pure),
  `shared/PetTrail` (follow maths, pure), `shared/PetBuilder` (part-built models),
  `shared/PetArt` (a card's 3D art: StudKit ModelView), `shared/PetRewards` (kind `pet`),
  `server/PetService`, `client/PetsClient`, `client/PetFollow`, `client/PetsWindow`,
  `checks/pets`, `smoke.luau`.
- **Plugs into:** save field `Pets`; remotes `EquipPet`, `EquipBestPets`, `UnequipPets`,
  `DeletePets`; HUD nav `pets`; window `pets`; dev `petsGive`, `petsAll`, `petsClear`; reward
  kind `pet`; Boosts source `pets`; passes `PetSlots` (R$ 99), `PetStorage` (R$ 49); the player
  attribute `PetsOut` (equipped kinds, for the followers); counter `PetsGot`; analytics `PetDelete`.
- **Make it yours:** the marked lines in `shared/PetConfig` (the pets, their looks and boosts).
  Pet ids are saved: never rename one in a live game.
- **Text:** `shared/Text.luau` (5 keyed sentences: the reward line, the boost, the storage refusal, the slots-full reason, the delete confirm; pet and currency names are parameters).
- **Prove it:** `lune run check-one pets`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`; then Dev "Pets: one of each", open Pets, Equip Best,
  and watch three pets follow you.
