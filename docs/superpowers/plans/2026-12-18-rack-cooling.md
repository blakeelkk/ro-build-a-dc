# Rack Cooling Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each rack holds one cooler, fitted from its panel and drawn on the rack. Heat is checked per rack. Four new voxel cooler models are built in Blender.

**Architecture:**
* A rack placement gains an optional `cooler` item id.
* `Config.ComputeStats` works out heat per rack and returns each rack's efficiency. The income it returns is already scaled by those efficiencies.
* `Inventory` stops placing coolers on wall slots and gains `fitCooler` and `removeCooler`.
* `EconomyService` exposes them through the existing `ShopRequest` remote.
* The rack panel in `UIController` gets a Cooling section.
* `PlotService` draws the cooler at its mount: a mesh template if one exists, otherwise placeholder parts.

**Tech Stack:** Luau `--!strict`, Argon sync, Roblox Studio MCP for playtests, Blender MCP with `tools/blender/voxel.py`.

**Spec:** `docs/superpowers/specs/2026-12-18-rack-cooling-design.md`

## Global Constraints

* The repo `.luau` files are the only source. Never edit scripts in Studio.
* Never edit `src/Server/Fixtures/save_v1.luau` (a shipped example save). Change the checks that read it instead.
* Cooler numbers:

  | Cooler | Cost | Cooling | Tier |
  | --- | --- | --- | --- |
  | `cool_fan` | 15 | 5 | 1 |
  | `cool_ac` | 400 | 50 | 2 |
  | `cool_immersion` | 6000 | 200 | 3 |
  | `cool_liquid` | 100000 | 8000 | 4 |

* Mounts: `cool_fan` "top"; `cool_ac` "top" on 1×1 racks, "side" on others; `cool_immersion` "back"; `cool_liquid` "sides".
* Every mount stays inside the rack's tiles: at most 3 studs out at the side, 4 studs out at the back.
* Uploading to Roblox creates permanent assets: ask the owner before Task 6.
* Tests are the assert checks in `src/Server/SelfChecks.luau`. Run them by starting a playtest. Passing looks like `[DC][SelfChecks] all passed` in the console; failing looks like `[DC][SelfChecks] FAILED "<name>"`.
* Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Selling a cooler that is fitted to a rack:** the unfitted copies go first. Otherwise the last rack in grid order loses its cooler, and the rack is not left pointing at a cooler the player no longer owns.
2. **Picking up a rack with a cooler:** the cooler goes back to the inventory with the rack, and fitting it again works.
3. **An old save with coolers in `c1`/`c2`:** after repair, they are in the inventory and nothing is lost.
4. **A rack with servers and no cooler:** it runs at `MinEfficiency`. An empty rack with no cooler counts as neither heat nor overheating.
5. **A forged request** to fit a server id or an unknown id as a cooler, or to fit onto a missing rack, is refused.

---

### Task 1: Per-rack heat in Config

**Files:**
- Modify: `src/Shared/DataCenterConfig.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- Produces:
  - `RackPlacement = { rack: string, facing: number?, servers: {[string]: string}, cooler: string? }`.
  - Cooling items get a `mount: string` field: "top" | "side" | "back" | "sides".
  - `Stats` gains `rawIncome: number` and `racks: { [string]: { heat: number, cooling: number, efficiency: number } }`, keyed by anchor.
    - `stats.income` is now income after each rack's efficiency.
    - `stats.efficiency` is `income / rawIncome` (1 when `rawIncome` is 0).
    - `stats.cooling` is the sum of the fitted coolers' outputs.
  - `Config.CoolerMount(coolerId: string, rackId: string): string`. It returns the item's `mount`, except `cool_ac` on a rack whose size is `{1, 1}`, which gives "top".

- [ ] **Step 1: Rewrite the three heat checks** ("stats count only placed items…", "efficiency and its 20% floor") so coolers sit on racks:

```lua
local stats = Config.ComputeStats({
	[T1] = { rack = "rack_frame", servers = { ["1"] = "srv_basic", ["2"] = "srv_basic" }, cooler = "cool_fan" },
	[T2] = { rack = "rack_small", servers = { ["1"] = "srv_basic" } }, -- no cooler: 1 heat, runs at the floor
	p1 = "gen_diesel",
})
assert(near(stats.rawIncome, 4) and near(stats.income, 3 + 1 * Config.MinEfficiency), `income {stats.income}`)
assert(stats.heat == 3 and stats.cooling == 5, "heat")
assert(stats.racks[T1].efficiency == 1 and stats.racks[T2].efficiency == Config.MinEfficiency, "per rack")
-- warm: rack_dense, six srv_basic, cool_fan → racks[T1].efficiency ≈ 5/6
-- hot: rack_standard, srv_gpu, cool_fan → racks[T1].efficiency == MinEfficiency
-- empty rack, no cooler: racks[T1].efficiency == 1 and stats.efficiency == 1
assert(Config.CoolerMount("cool_ac", "rack_frame") == "top" and Config.CoolerMount("cool_ac", "rack_dense") == "side", "ac mount")
```

- [ ] **Step 2: Run a playtest.** Expected: FAILED "stats count only placed items…".
- [ ] **Step 3: Implement the change.**
  - Change the four cooling items to the Global Constraints numbers, and add `mount`.
  - In `ComputeStats`, total each rack's server heat and income, take `cooling` from `contents.cooler`, and set `efficiency = heat > cooling ? max(MinEfficiency, cooling / heat) : 1`. Add income × efficiency to the total.
  - Wall-slot strings still add `powerOutput` only.
  - Add `CoolerMount`. The item load check asserts that every Cooling item has `coolingOutput` and `mount`.
- [ ] **Step 4: Run a playtest.** Expected: these checks pass. Inventory checks may still fail; Task 2 fixes them.
- [ ] **Step 5: Commit** — "Check heat per rack".

### Task 2: Coolers in Inventory

**Files:**
- Modify: `src/Server/Inventory.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- Consumes: `RackPlacement.cooler`, `Config.ComputeStats` from Task 1.
- Produces:
  - `Inventory.fitCooler(data, coolerId: string, anchorKey: string): (boolean, string)`. It returns any cooler already fitted to the inventory. Refusals: "Unknown item", "None in inventory", "No rack there". Success message: `Fitted {name}`.
  - `Inventory.removeCooler(data, anchorKey: string): (boolean, string)`. Refusal: "No cooler there". Success message: "Moved to inventory".

- [ ] **Step 1: Write and update checks.**
  - New player: `items.cool_fan == 1`, `placements.c1 == nil`, `Inventory.unplaced(data).cool_fan == 1`.
  - New check "cooling: fit, swap, take off, sell, pick up":
    - fit `cool_fan` on a placed rack_frame;
    - fitting `cool_ac` sends the fan back (`unplaced.cool_fan == 1`);
    - `removeCooler` frees it;
    - forged ids (`"srv_basic"`, `"nope"`) and a missing anchor are refused;
    - with one owned fan fitted, `Inventory.sell(data, "cool_fan")` leaves `contents.cooler == nil`;
    - `pickUpRack` on a rack with a cooler leaves the cooler in `unplaced`;
    - buying a cooler 13 times is not refused with "Limit reached".
  - In "repair: counts win", use `placements = { p1 = "gen_diesel", c1 = "cool_fan", p5 = "not_an_item" }` with `cool_fan = 1` owned. After repair, `c1` is gone and `unplaced.cool_fan == 1`.
  - Add `cooler = "srv_basic"` on a rack, and a fitted `cool_fan` with 0 owned. Repair drops both.
  - In "every stored example save loads cleanly", for `save_v1`, the coolers end in the inventory (`unplaced.cool_fan == 1` and `unplaced.cool_ac == 1`).
- [ ] **Step 2: Run a playtest.** Expected: FAILED on the new-player check.
- [ ] **Step 3: Implement the change.**
  - Remove `Cooling` from `WALL_PREFIX`, and change `allSlots` to power slots plus rack anchors.
  - `buy` and `setupNewPlayer`: a cooler goes into `items` only. `MaxPerSupportCategory` now limits generators only; update its comment in Config.
  - `placedCount` counts `contents.cooler`.
  - `sell` for Cooling: unfitted copies first; otherwise clear the cooler of the last rack (grid order) holding one.
  - Repair, rule 1, for each kept rack: drop a `cooler` that isn't a Cooling item. Rule 2: an extra cooler is removed from the last rack down.
  - `pickUpRack` needs no change, because the cooler leaves with the placement.
- [ ] **Step 4: Run a playtest.** Expected: `[DC][SelfChecks] all passed`.
- [ ] **Step 5: Commit** — "Fit coolers to racks instead of the front wall".

### Task 3: Requests, state and the rack panel

**Files:**
- Modify: `src/Server/Services/EconomyService.luau`, `src/Client/UIController.luau`, `src/Server/Services/TutorialService.luau`

**Interfaces:**
- Consumes: `Inventory.fitCooler` and `removeCooler` from Task 2; `stats.racks` from Task 1.
- Produces:
  - `ShopRequest` actions `"fitCooler"` (itemId, anchor) and `"removeCooler"` (nil, anchor). Both need `nearRack(player, anchor)`.
  - Each entry in the state's `racks` adds `cooler: string?`, `heat`, `cooling` and `efficiency`.

- [ ] **Step 1: Implement.**
  - Income is already scaled per rack, so don't multiply it by efficiency again. `stats.income` is used as it is when `Config.PowerAndHeat` is on, and `stats.rawIncome` when it's off: in the state, the one-second tick and offline earnings (passing efficiency 1 to `Config.OfflineEarnings`). The state's `efficiency` stays `stats.efficiency` for the banner.
  - Wire both actions next to `place`/`unplace`.
  - Add the fields to the `racks` entries in the state.
  - The overheat banner text becomes `Overheating! Running at {pct}%. Fit better cooling to your hot racks.`
  - The tutorial "heat" text becomes "It's getting hot! Heat slows your servers. Buy cooling in the Cooling tab, then fit it to a rack."
  - The shop detail for coolers becomes `+{coolingOutput} cooling · fits one rack`.
  - The rack panel opens with a **Cooling** section: the line `Heat {heat} / Cooling {cooling}` (red when heat > cooling).
    - With a cooler fitted: a row for it with **Take off**.
    - With none: a row for each cooler in the inventory with **Fit**; if there are none, "No coolers in your inventory. Buy one in the Shop."
  - Add `rack.cooler` and the heat to the panel's redraw signature.
- [ ] **Step 2: Playtest.**
  1. Buy a fan, open a rack, and press **Fit**. Expect the toast "Fitted Box Fan" and the line "Heat x / Cooling 5".
  2. Press **Take off**. Expect the fan back in the inventory.
  3. Check that `[DC][SelfChecks] all passed`.
- [ ] **Step 3: Commit** — "Fit and take off coolers from the rack panel".

### Task 4: Drawing coolers on racks

**Files:**
- Modify: `src/Server/Services/PlotService.luau`

**Interfaces:**
- Consumes: `Config.CoolerMount`, `stats.racks[anchor].efficiency`.
- Produces: `ServerStorage.CoolerModels.<itemId>` templates (front −Z, centred on their pivot), used by Task 6.

- [ ] **Step 1: Implement.**
  - `build` passes each rack its own `overheated = stats.racks[anchor].efficiency < 1`.
  - `wallSlotOffset` keeps "p" slots only.
  - Add `buildCooler(model, contents, cframe, size)` after the rack body. It works out the mount box in the rack's facing frame (the rack's front faces −Z after `facing` quarter turns, so `cframe * CFrame.Angles(0, -facing * π/2, 0)`), with w, h, d the rack's unrotated width, height and depth:

    | Mount | Box (centre offset → size) |
    | --- | --- |
    | top | (0, h/2 + 1, 0) → (w·0.8, 2, d·0.8) |
    | side | (w/2 + 1.25, 0, 0) → (2.5, h·0.6, d·0.7) |
    | back | (0, −h/2 + 2, d/2 + 2) → (w·0.9, 4, 3.5) |
    | sides | two boxes (±(w/2 + 0.3), 0, 0) → (0.5, h·0.9, d·0.9) |

  - With a template, clone it and stretch it into the box with the same method as `fitServer`; mirror it for the second "sides" box.
  - Without a template, draw plain SmoothPlastic parts in the item's colour. `cool_liquid` placeholders use `Material.Neon` plus a `PointLight` (Range 8, Brightness 1.5, the item's colour).
  - The 1×1 rack is 5 × 9 × 3 on a 12-stud tile, so "back" reaches 1.5 + 3.75 = 5.25 studs from the centre, inside the tile's 6.
- [ ] **Step 2: Playtest with screenshots.** Fit each cooler on a rack_frame, a rack_standard turned once, and a rack_quantum. Expect:
  - every cooler sits on its mount, inside the tile;
  - liquid glows;
  - an over-heated rack's servers turn red while the others don't.
- [ ] **Step 3: Commit** — "Draw coolers on their racks".

### Task 5: Voxel cooler models in Blender

**Files:**
- Create: `tools/blender/models/coolers.py`
- Create: `assets/models/Cooler_BoxFan.fbx`, `Cooler_AirConditioner.fbx`, `Cooler_ImmersionTank.fbx`, `Cooler_LiquidLoop.fbx` (each with its `_palette.png`)

- [ ] **Step 1: Gather references.** Look at gallery and retro or future-tech references, as `docs/voxel-models.md` describes. Look only.
- [ ] **Step 2: Write `coolers.py`** in the style of `racks.py`: `SIZE = 0.25`, a `MODELS` dict, `ONLY`, `export_all`, front facing −y, feet at z=0. Each model matches its mount box's proportions:
  - **Box fan:** a square frame, a grille and blades, in beige and grey.
  - **Air conditioner:** a beige retro box with grille slats and a dark vent.
  - **Immersion tank:** a dark steel tank, a cyan coolant window, a pump and two pipes towards +y (the rack).
  - **Liquid loop:** a vertical run of tubes with fittings. The coolant is a separate part, `Glow`, in neon cyan, so it can be set to Neon.

  Keep 12 colours or fewer per model.
- [ ] **Step 3: Check the look.** Screenshot each model front and side in Blender and compare it with its reference.
- [ ] **Step 4: Export** to `assets/models/`, then commit — "Add voxel cooler models".

### Task 6: Import and check in Studio (after the owner's yes)

- [ ] **Step 1: Ask the owner** to approve uploading four meshes. Uploads are permanent.
- [ ] **Step 2: Import** with the `rbx-import-asset` skill. Anchor each model, square it to the axes, scale it by 1 / 0.28, set any `Glow` part to Neon, and put it in `ServerStorage.CoolerModels` named `cool_fan`, `cool_ac`, `cool_immersion` and `cool_liquid`.
- [ ] **Step 3: Repeat the Task 4 playtest screenshots** with the meshes. Check `[DC][SelfChecks] all passed`.
- [ ] **Step 4: Save the place** only if the owner asks. Commit any doc notes, update `docs/voxel-models.md` with the cooler models, and open a PR into `dev`.
