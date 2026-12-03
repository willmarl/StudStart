# Localization

{{gameName}}'s text is written in English. Roblox's **automatic translation** turns it into the
player's language. It translates whole strings: a fixed string ("Shop", "Claim") is captured and
translated by itself. A sentence with a changing part ("+34 {{currency}}", "Claim Day 3", "Lava Pup
hatched!") is a new string every time, so it is never translated. Those sentences are **keyed**.
StudStart ships the layer (from SpiritDrift, 2026-12-03); the vault's `/roblox-localize` skill and
`Launch/Localization.md` have the rules' reasons and the Creator Hub steps.

## The code rule

- **Fixed text** stays a plain string in the UI code. Do nothing. Text built once from config
  constants and never changing at runtime (a sign's "Step on: +1 {{currency}}") counts as fixed.
- **A sentence with a changing part** (a number, a name, a time, a count) gets a key:
  - the English source goes in the feature's `src/features/<id>/shared/Text.luau`, or for the core
    (src/client, src/server, src/shared, src/game) in `src/shared/Config/Text.luau` (prefix `core`);
  - the code shows `Loc.t("<id>.<name>", args)` (client), or `Loc.forPlayer(player, "<id>.<name>", args)`
    when the server builds text a player sees as is (toasts, notices);
  - `Loc` is `ReplicatedStorage.Shared.Core.Loc` (`src/shared/Core/Loc.luau`).
- **Text table entries:** `name = "source with {1} or {name}"`, or `name = { s = "...", ex = "an example" }`
  when a translator needs context (what `{1}` is, where it shows).
- **Parameters:**
  - positional `{1}`, `{2}` with `args = { a, b }`, or named `{name}` with `args = { name = ... }`;
  - **numbers come already formatted** the game's way (StudKit `Format.commas` / `Format.short`,
    times as the code already formats them): pass `"1,900"`, never a raw number to be formatted later;
  - **names stay English:** pet, item, zone, boss and product names, the currency's name, player
    names and other proper nouns are parameters, never part of the source;
  - one sentence = one key. Never glue translated pieces together with `..`: word order differs
    between languages. A plural (1 pet / 3 pets): two keys (`one`, `many`), or a wording one form
    fits ("Pets: {1}").
- **Translate once, at the edge.** What crosses a remote is DATA (a level, a name, an amount, a
  reward list, a key and its args), never a finished sentence the other side then wraps in its own
  keyed sentence: that translates twice, or leaves English inside a translated sentence. The side
  that shows the text translates it: the client calls `Loc.t`; the server calls `Loc.forPlayer`
  only for text it shows as is (a toast). Prefer sending reward lists and letting the client call
  `RewardMath.lines(list)`.
- **Keep out of keys:** dev-only text (the Dev panel, Studio-only notes, `warn` / `print`),
  analytics names, saved data, ids, smoke and check output.
- **Literal keys only:** `Loc.t("daily.claimDay", ...)`, never `Loc.t("daily." .. x)`: the check
  finds keys by their literal text.
- **Pure shared modules stay pure.** A `*Math` module can return the parts (or a key + args) and
  let the client call `Loc.t`; `Loc.t` itself works in Lune too (it returns English).

The `loc` check (`tools/checks/loc.luau`, part of `lune run check`) fails on a key used in code
but missing from its Text table, an entry no code uses, an entry with no `{parameter}`, a bad
brace, and a CSV behind the Text tables.

## Fitting longer languages

German and Portuguese run about 30% longer than English, Russian more.
- A label that shows a sentence in a fixed-size box needs room to spare, `TextScaled` (with a max
  size), wrapping, or StudKit's `fitText` (Button, ListRow ...).
- `Loc.fitSize(text, size, w, floor)` gives the size that fits one line; `Loc.fitLines(text, size,
  w, h, floor)` gives `(size, wrap)`: one line, or two (set `TextWrapped = wrap`) rather than going
  under the floor.
- Never size a box to the English text's exact width.
- Check it in Studio: Test > Emulation (or the Localization tools) > a long language / pseudo-locale.

## Shipping it (each time a Text table changes)

1. `lune run tools/loc/export` writes `docs/loc/{{gameName}}-source.csv` (`Key, Context, Example,
   Source`; the key is in Context too, because the cloud table refuses two entries with the same
   Source + Context). `lune run generate`, `add` and `remove` write it too, and `lune run check`
   fails while it is behind the Text tables.
2. Upload it: Creator Hub > the game > Localization > Table management > **Upload CSV**, past
   Roblox's ~50-entries-per-try timeout (the vault's `/roblox-localize` skill, part B, drives it in
   the built-in browser).
3. Once: the source language English, automatic text capture and translated text on, every
   language Roblox auto-translates, automatic translation of the strings and of the name and
   description (the same skill).

## At runtime

- `Loc.t` fetches the local player's translator once, asynchronously. Until it arrives, or when
  anything fails, the English source shows.
- English-language players always get the English from code, so a cloud table one upload behind
  never shows stale English. Other languages show the cloud table's translation of the key.
- **Studio** has no cloud translations, so Studio shows English unless you emulate a language that
  has translations.

## Known limits

- **Automatic text capture still sees the keyed labels** (their `AutoLocalize` is on), and may
  capture number variants as source strings. Roblox drops stale auto-captured strings by default.
- **Names shown on their own** (a pet's nameplate) are fixed strings, so automatic translation may
  translate them. To keep them English, add the name to the cloud table with a manual translation
  equal to the English.
- **Text StudKit components build inside themselves** ("Day 3", "x5") stays English until the kit
  takes a sentence from the game.
