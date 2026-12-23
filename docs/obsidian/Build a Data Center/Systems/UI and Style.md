---
type: system
status: built
version: v0.5
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
  - ui
---

# UI and Style

Every screen in the game is built from one shared kit, to one style. The full spec is the [UI style guide](../../../ui-style-guide.md) (`docs/ui-style-guide.md`): colours, type, every part, layout rules, motion, a checklist for new UI, and the asset IDs. The build plan was `docs/superpowers/plans/2026-12-22-ui-uplift.md`. Merged into `dev` in PR #18 (2026-12-22).

The style was studied from the owner's chosen reference, a paid "studs" UI pack on BuiltByBit. None of its images are used: all the art here is our own.

## The look

- **Slanted** buttons, title ribbons, chips and the hotbar tray, leaning right about 10°. Panels and cards stay square.
- **Dark navy panels** (`#1E2235`) with faint diagonal stripes, framed in the screen's **accent colour**: Shop red, Inventory blue, Build gold, Rack purple, Settings and the tutorial steel.
- **Big 3D icons that break the frame**: out of a panel's ribbon, above a hotbar tile, over a currency bar's end.
- **One font**, Fredoka One, white with a dark stroke. Sizes: Title 34, Heading 22, Body 16, Small 13. Nothing under 13 px (a long item name may shrink to 12).
- **Cooling is icy and power is electric**, on every screen: snowflakes and icicles in ice blue, lightning and an electric arc in yellow (`Theme.Skin`). A bar that turns red drops its skin until it recovers.
- **Studded item cards** coloured by tier (Common grey → Mythical pink), with chips for the count, tier and level.
- **Taps are at least 44 px** everywhere.

## Code

| File | What it is |
| --- | --- |
| `src/Client/UI/Theme.luau` | Every colour (each accent with a darker partner), the rarity colours, the font and type sizes, and the sprite and icon asset IDs. |
| `src/Client/UI/UIKit.luau` | The parts: `text`, `button` (+ `setEnabled`), `panel` (+ `open`, `close`), `popup`, `tab`, `chip`, `badge`, `keybind`, `bar`, `card`, `currencyBar`, `hotbar` and `hotbarTile`, `promptCard` and `promptRow`, `banner`, `toggle`, `slider`, `row`, `toast`, and `scaled` for each ScreenGui. |

Screens are built only from `UIKit` parts and take colours from `Theme` (`UIKit.Theme`). The controllers that use them: `UIController` (HUD, hotbar, Shop, Inventory, Rack, Build, toasts, banners, the offline popup, the prompt card), `UI/ToolBar` (the tools), `TutorialController`, `SettingsController`, `PlacementController` and `BuildController`. The server's "Tile cleared!" label in `ForestService` sets the font, gold and stroke by hand, because server code can't require the client kit.

> [!tip] Sprites fail safe
> Every sprite-backed part starts with a flat background in its own colour, and turns it see-through once the image has loaded. A sprite that never loads still shows a readable flat block.

## Screens

- **HUD (top right):** Cash and Wood bars that count up, income under Cash, the wood's sale price, and thin Power and Heat bars (electric and icy; each goes red at its limit).
- **Hotbar (bottom centre):** Shop, Inventory and Build tiles. The open screen's tile rises and grows. The tiles keep the names `ShopButton`, `InventoryButton` and `BuildButton` for the [[Tutorial]]. It draws above panels. Beside them, `UI/ToolBar.luau` shows the player's tools in place of Roblox's own tool bar (switched off): a tile per tool with its item icon, name and number key, cheapest first. Tap a tile or press its number to take the tool out or put it away; L1 and R1 step through them on a gamepad. The one in hand is raised with a white edge.
- **Shop:** five icon tabs (Racks, Servers, Power, Cooling, Axes) and a grid of item cards: count chip, tier chip, name, stats, and a Buy (short prices like "$12K") and Sell button. Counts update in place, so nothing moves under a finger. Sell asks first, here and in Build: what you get back, and a warning when it would come out of a rack or off the plot.
- **Inventory:** cards for racks waiting to be placed (Place) and servers waiting ("Open a rack to place"). See [[Server Inventory]].
- **Rack:** titled with the rack's name; a heat-versus-cooling bar, one row per kind of cooler (icon, "2 of 5 attached", Take off, Fit), then each bay as a box with its servers as small tier cards (with "+50%" when the tier matches) and Take out, plus Place for free slots, which lists your spare servers with their icons. See [[Racks and Servers]].
- **Build:** Floor mode and Pick up mode as two big buttons, the next upgrade with a floors bar, and walls and roofing as card grids by tier. Wood prices show the wood icon and a number. See [[Building]].
- **Sounds:** buttons click, buying and selling ring a till, and refusals play a low whistle, all under the Sound effects slider ([[Settings and Sound]]).
- **Toasts:** slide up above the hotbar; refusals have a red edge, successes green.
- **Banners:** the overheat ribbon pinned at the top; the big tier-up ribbon across the middle in the new tier's colour, popping in with a burst of gold and white sparks behind its icon.
- **Popups:** "Welcome back" for [[Offline Earnings]] (the amount counts up); the tutorial's "Next step" card.
- **Placement bars:** kit buttons with the key in a white chip (Turn R, Cancel Q; Lower Q, Raise E, Done X), and what's in hand on a dark strip (a piece or a rack, with how many are left).
- **Settings:** a slanted gear with the settings icon opens a steel popup with three sliders. See [[Settings and Sound]].
- **Prompt card (bottom left):** what you can do with the rack or wood stand you're standing at: its icon and name on a ribbon, and a button per action with its key. Holding fills a white strip. On touch the buttons are tapped or held, and the card sits above the thumbstick. It hides while a panel is open or something is being placed. The server sets each prompt's `Icon` and `Accent` attributes and its `Custom` style.

## Phones and small screens

| Screen | What changes |
| --- | --- |
| **Short** (under 600 tall: landscape phones) | Panels are 80% of the height and sit left of the HUD. Tabs 52 tall, item cards 96 px without their stats line, hotbar tiles 56 px (tools 48 px, without names), and the hotbar hides while a panel is open or while building. The HUD drops the wood's sale price. |
| **Under 800 px wide** (portrait phones) | The tools go under the screens' tiles, 48 px and without names. |
| **Narrow** (under 1,220 wide: portrait phones, tablets) | Panels start below the HUD instead of beside it, and tabs shrink to fit. In panels under 420 wide, rows with an icon put their buttons under the text. |
| **Tall** | A panel ends just above the hotbar and grows up to 720 × 480. |

Scale never drops below 1 on small screens, so taps stay 44 px and text stays readable; layouts fit by their scale sizes instead.

Checked with every panel open at 390 × 844, 844 × 390, 667 × 375, 1180 × 820 and 1920 × 1080: no overlaps, taps 44 px, text 13 px.

## Art

- **Icons:** 22 faceted 3D icons (axe, build, cash, check, clock, cooler, floor, generator, gift, heat, income, inventory, lock, power, rack, roof, server, settings, shop, upgrade, wall, wood). Models in `tools/blender/models/icons/` (the faceted-stud style, not [[Voxel Models|voxel]]), rendered by `tools/ui/render_icons.py` to `assets/ui/icons/`.
- **Item icons:** 57 more in the same style, one per shop item (all but the Diesel Generator, which keeps the generator icon), rendered by `tools/ui/render_item_icons.py` to `assets/ui/icons/items/`. Cards look up `Theme.Icon` by item id and fall back to the category's icon.
- **Sprites:** 13 white sprites tinted in code (slanted button, ribbon, bar, chip and square; stripes, studs, dashes, badge; frost, icicles, bolts, arc), made by `tools/ui/make_sprites.py` into `assets/ui/`. The slanted ones 9-slice sideways only, so their slanted ends stay whole.
- All were uploaded as Images; the IDs are in `Theme` and the guide's section 9.

## Checking new UI

- `tools/ui/gallery.luau`: one of every part on screen, in a playtest. Set `BROKEN = true` to check the flat fallback.
- `tools/ui/sweep.luau`: open each screen and it lists buttons under 44 px, text under 12 px, overlaps and pieces off-screen.

> [!warning] Studio testing gotchas
> - Scripted clicks on the Device Simulator's touch phones: click by `instance_path`, which worked on 2026-12-24. Clicking by x and y can miss, because the top bar shifts everything. If neither works, use a custom **desktop-form** device at the phone's size, then delete it.
> - Inside the simulator, a band near the top swallows clicks; it isn't there at real desktop size.
> - Argon left duplicate copies of some modules in Studio, and once a stale `BuildController` ran ahead of the synced one. Check the running script's `Source`, and delete stale duplicates before publishing ([[Repo and Tooling]]).

## Open

- [ ] Check on a real phone (only the simulator so far).
- [ ] The gamepad's L1 and R1 for the tools, and holding F to pick up a rack from the prompt card, haven't been tried.
- [ ] The income icon has a new star-coin drawing that isn't uploaded; no screen uses it.
- [ ] Layout is chosen at start, so rotating a phone mid-game doesn't re-lay it out (phones are landscape-only by default).
