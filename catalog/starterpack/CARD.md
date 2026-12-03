# starterpack (Starter Pack)

A one-time R$ 99 bundle of fixed rewards. Ported from HarvestHex's Starter Pack (shipped).

- **Player sees:** once ever, a few minutes into their first session (`offerAfter`, 180 s), a
  "Starter Pack" window: the art, "Nx VALUE" (only when the honest worth is at least 3x), what's
  inside one row each, "Worth separately" (the currency lines at the Shop's best pack rate),
  "Not now" and Buy (R$ 99). The pack is also a card in the Shop's Specials until bought; then the server sets the LocalPlayer attribute `StarterBought` and the core Shop hides it (manifest `shopHideAttr`).
- **Rules:** one purchase ever (`Store.onCheck` refuses a second before the prompt); the grant
  pays the fixed contents and marks `Bought` inside the receipt's own save update; never a random
  line (no paid random items; checks/starterpack fails on one).
- **Files:** `shared/StarterConfig` (contents, price, timing), `shared/StarterMath` (pure),
  `shared/StarterSave` (save `d.Starter = { Bought, Shown }`), `server/StarterService`,
  `client/StarterClient` (opens the window on the offer), `client/StarterWindow`,
  `checks/starterpack`, `smoke.luau`.
- **Plugs into:** save field `Starter`; remote event `StarterOffer`; window `starterpack`; product
  `StarterPack` (R$ 99, id 0 until created: its id goes in `Config/ProductIds.products`); dev
  `starterOffer`, `starterReset`; analytics `StarterOffer`.
- **Settings:** none. The agent marker in `shared/StarterConfig`: this game's contents (aim for
  3x worth at the best pack rate) and art. Keep the manifest's price equal to the config's.
- **Known limit:** the core Shop lists every product, so after buying, the Shop card stays (a tap
  says "Already yours"); the window's Buy says "Owned".
- **Text:** none: no sentence with a changing part (the reward lines are the core's keyed `RewardMath.lines`; "Nx VALUE" is built from config constants, so it is fixed text; `docs/localization.md`).
- **Prove it:** `lune run check-one starterpack`; in Studio, Play and paste `smoke.luau` into
  execute_luau (Server): expect `PASS`. Then Dev "Starter: offer now" and look at the pop-up.
