# Warehouse Building Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Players floor their cleared tiles, and build their own warehouse from wall and roof pieces in three tiers (Wood, Stone, Industrial). Floor tiers gate the bigger racks, and tiering up is an expensive milestone.

**Architecture:**
* **New save field.** A save gains `building` (the floor tier, plus per-storey floors, walls, edge pieces and roofs). Wall and roof pieces are ordinary items, so the existing `data.items` counts and the inventory cover them.
* **Shared geometry.** A new shared module, `Building`, holds edge keys, roof geometry and the "what holds a roof up" search. It has no state, so the server rules and the client preview use the same code.
* **Server rules.** A new server module, `Construction`, has plain functions on a save, like `Inventory`. `EconomyService` exposes them through the existing `ShopRequest`.
* **Rendering.** A new `BuildingService` draws the building from parts, using a template from `ServerStorage.BuildingModels` wherever one exists.
* **Client.** A new client `BuildController` handles placement. `UIController` gets a Build button, Wall and Roof shop tabs, and the tier-up banner.

**Tech Stack:** Luau `--!strict`, Argon sync, Roblox Studio MCP for playtests, Blender MCP with `tools/blender/voxel.py`.

**Spec:** `docs/superpowers/specs/2026-12-21-warehouse-building-design.md`

## Global Constraints

* **Source of truth.** The repo `.luau` files are the only source. Never edit scripts in Studio.
* **Fixtures.** Never edit `src/Server/Fixtures/save_v1.luau`. Change the checks that read it instead.
* **Tests.** Tests are the assert checks in `src/Server/SelfChecks.luau`, run by starting a playtest.
  * Passing looks like `[DC][SelfChecks] all passed`.
  * Failing looks like `[DC][SelfChecks] FAILED "<name>"`.
  * Check that the Edit sources have synced before starting, because Argon can sync after a playtest begins.
* **Tiers.** `"wood"`, `"stone"` and `"industrial"`, in that order (index 1, 2, 3).

  | | Wood | Stone | Industrial |
  | --- | --- | --- | --- |
  | Wall height (studs) | 32 | 40 | 52 |
  | Floor price, per tile | 4 wood | $400 | $4,000 |
  | Wall or roof item price | 2 wood | $50 | $400 |
  | Floor upgrade price | (the start) | $50,000 | $750,000 |
  | Floored tiles needed to upgrade | (none) | 16 | 48 |

* **Rack gates.**
  * Rack tier 1 (`rack_frame`) needs no floor.
  * Tiers 2 and 3 need a floor.
  * Tier 4 (`rack_dense`) needs Stone or better.
  * Tier 5 (`rack_quantum`) needs Industrial.
* **Wall kinds:** `solid`, `window`, `doorway`, `loading`. Item ids are `wall_<tier>_<kind>`: 12 items in category `"Wall"`.
* **Roof kinds.**
  * Tile pieces: `flat`, `skylight`, `slope`, `ridge`, `outer`, `inner`.
  * Edge pieces: `gable`, `eave`.
  * Item ids are `roof_<tier>_<kind>`: 24 items in category `"Roof"`.
* **Roof heights.** 20 to 80 studs above the floor, in steps of 4. A slope rises 8 studs per tile. A ridge peaks 4 studs above its low edges. Facing is 0 to 3 (`Config.ValidFacing`).
* **Refunds.** Removing a floor refunds 50% of the current tier's floor price, in wood at the Wood tier. Wall and roof items sell at `Config.SellRefund`, but only while unplaced.
* **SaveVersion goes from 2 to 3.** Shipped migration steps are never edited.
* **Banner text (exact):**
  * Stone: `You can now purchase stone brick walls and slate roofing`
  * Industrial: `You can now purchase industrial brick walls and corrugated metal roofing`
* **Uploads and inserts need the owner's OK.** Uploads, store inserts and material generation are permanent or outward-facing. Ask the owner before Task 7, and delete any scripts inside store models.
* **No stretching.** No wall extensions, and no model is ever stretched to close a gap.
* **Commits.** Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit only when the owner asks.

## Review Focus

1. **A 2-tile or 4-tile rack** stands over tiles that aren't its anchor. `removeFloor` on any covered tile is refused, and a wall can't go on an edge inside its footprint. Use `Config.TakenTiles`, not just the anchor.
2. **Swapping in a taller wall** (e.g. Industrial, 52 studs, under a roof at 44) drops any roof that this wall was the only thing holding up. The old wall goes back to the inventory, the new one comes out of it, and the dropped roof pieces return too. All item counts stay balanced.
3. **Selling a placed wall or roof piece:** the sale is refused with "Pick it up first". It never silently removes a placed piece.
4. **An old save with a Quantum rack and only 4 floors** migrates to Industrial. `upgradeFloors` then says "Already the top tier", and the racks still pass the tier gate.
5. **Forged roof requests** (height 22 or 84, facing 1.5 or 4, an edge piece sent to `placeRoof`, a tile piece sent to `placeEdge`, an unknown id) are each refused, and the save is unchanged.

Each item has a check in the task that owns it (Tasks 1 to 3).

---

### Task 1: Building numbers, items and shared geometry

**Files:**
- Modify: `src/Shared/DataCenterConfig.luau`
- Create: `src/Shared/Building.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- **Produces in `Config`:**
  * `Config.BuildingTiers = { "wood", "stone", "industrial" }`
  * `Config.TierIndex: { [string]: number }`
  * `Config.WallHeight: { [string]: number }`, values 32, 40, 52.
  * `Config.FloorPrice: { [string]: { wood: number?, cash: number? } }`
  * `Config.PiecePrice`, the same shape.
  * `Config.UpgradePrice: { [string]: number }`, with `stone = 50000` and `industrial = 750000`.
  * `Config.FloorsToUpgrade: { [string]: number }`, with `stone = 16` and `industrial = 48`.
  * `Config.RoofMin = 20`, `Config.RoofMax = 80`, `Config.RoofStep = 4`, `Config.RoofPitch = 8`.
  * `Config.RackNeedsTier: { [number]: string? }`: `{ [4] = "stone", [5] = "industrial" }`.
- **`Item` fields:**
  * Gains `buildTier: string?`, `kind: string?` and `woodCost: number?`. A Wood-tier piece has `cost = 0` and `woodCost = 2`.
  * `Config.ShopCategories` gains `Wall = true` and `Roof = true`.
  * `Config.RoofEdgeKinds = { gable = true, eave = true }`.
- **Produces in `Building` (`ReplicatedStorage.Building`, requires Config):**
  * `Building.EdgeKey(x: number, y: number, side: "n" | "w"): string`, which builds `"x,y,n"`.
  * `Building.EdgeTiles(key: string): (string?, string?)` returns the two tile keys beside an edge, each nil if off the grid, or both nil if the key is malformed. A valid edge has x in 1..16 and y in 1..16, and at least one of its tiles is on the grid.
  * `Building.TileEdges(tileKey: string): { string }`: a tile's 4 edge keys.
  * `Building.ValidRoofHeight(h: any): boolean`
  * `Building.RackEdges(rackId: string, anchor: string, facing: number): { string }`: the edges inside a rack's footprint.
  * `Building.UnheldRoofs(storey: Storey, wallHeight: (wallId: string) -> number): ({ string }, { string })` returns the roof tile keys and the edge keys that nothing holds up (see the algorithm in Step 3).
  * `export type Storey = { floors: {[string]: boolean}, walls: {[string]: string}, edges: {[string]: string}, roofs: {[string]: { id: string, height: number, facing: number }} }`

- [ ] **Step 1: Write the failing check** `"building: items, edge keys and roof support"` in SelfChecks:

```lua
local Building = require(ReplicatedStorage.Building)
local walls, roofs = 0, 0
for _, item in Config.Items do
	if item.category == "Wall" then walls += 1 elseif item.category == "Roof" then roofs += 1 end
end
assert(walls == 12 and roofs == 24)
assert(Config.ItemsById.wall_wood_solid.woodCost == 2 and Config.ItemsById.wall_wood_solid.cost == 0)
assert(Config.ItemsById.roof_industrial_flat.cost == 400)
local a, b = Building.EdgeTiles("3,4,n")
assert(a == "3,3" and b == "3,4")
local c, d = Building.EdgeTiles("1,1,w")
assert(c == nil and d == "1,1")
assert(Building.EdgeTiles("16,16,n") == nil and Building.EdgeTiles("x,1,n") == nil)
assert(Building.ValidRoofHeight(20) and Building.ValidRoofHeight(80) and not Building.ValidRoofHeight(22) and not Building.ValidRoofHeight(84))
-- Two joined roof tiles at 44: held by a 40-stud Stone wall on one of them; a 52-stud wall holds nothing.
local storey = { floors = { ["5,5"] = true, ["6,5"] = true }, walls = { ["5,5,w"] = "wall_stone_solid" }, edges = { ["7,5,w"] = "roof_stone_eave" },
	roofs = { ["5,5"] = { id = "roof_stone_flat", height = 44, facing = 0 }, ["6,5"] = { id = "roof_stone_flat", height = 44, facing = 0 } } }
local height = function(id) return Config.WallHeight[Config.ItemsById[id].buildTier] end
local tiles, edges = Building.UnheldRoofs(storey, height)
assert(#tiles == 0 and #edges == 0)
storey.walls["5,5,w"] = "wall_industrial_solid"
tiles, edges = Building.UnheldRoofs(storey, height)
assert(#tiles == 2 and #edges == 1)
```

- [ ] **Step 2: Run the check and confirm it fails.** Start a playtest. Expected: `FAILED "building: items, edge keys and roof support"` because `Building` doesn't exist yet.

- [ ] **Step 3: Implement the Config values, the items and `Building`.**
  * Generate the 36 items in a loop over tiers × kinds, after the existing `Config.Items` list and before `ItemsById` is built.
  * Names read like `Stone Window Wall` and `Industrial Skylight`.
  * Colours: Wood `(150,110,70)`, Stone `(130,130,135)`, Industrial `(120,70,55)`.
  * The `UnheldRoofs` algorithm:
    1. A roof tile is **held** if any of its 4 edges has a wall `w` with `wallHeight(w) <= roof.height`.
    2. Flood-fill over 4-neighbour roof tiles at any height. A group with no held tile is unheld.
    3. An edge piece is unheld when neither tile beside it has a roof that survives.
    4. Return both lists sorted, so the results don't change between runs.

- [ ] **Step 4: Run the checks.** Expected: `[DC][SelfChecks] all passed`.

- [ ] **Step 5: Commit** (when the owner asks): `git add src/Shared/DataCenterConfig.luau src/Shared/Building.luau src/Server/SelfChecks.luau`.

---

### Task 2: The save field and the version 3 upgrade

**Files:**
- Modify: `src/Server/Services/DataService.luau`, `src/Server/Services/Migrations.luau`, `src/Shared/DataCenterConfig.luau` (`SaveVersion = 3`)
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- Consumes: `Config.RackNeedsTier`, `Config.TakenTiles`.
- **Produces:**
  * A new save's `building = { tier = "wood", storeys = { ["0"] = { floors = {}, walls = {}, edges = {}, roofs = {} } } }`.
  * `SaveData.building` is typed.
  * Migration step `{ to = 3, run = floorUnderRacks }`:
    * Every tile in `Config.TakenTiles(data.placements)` gets a floor.
    * `tier` becomes the highest `RackNeedsTier` among the racks the player owns, placed or not, otherwise `"wood"`.

- [ ] **Step 1: Write the failing check** `"save v3: floors under racks, tier from racks"`.
  * Run `DataService.upgrade` from version 2 on a fake save that has a placed `rack_standard` at `"5,5"` facing 0 (covering 2 tiles) and an unplaced `rack_quantum` in `items`.
  * Assert both covered tiles are floored and `building.tier == "industrial"`.
  * Also update the existing check that loads `save_v1` so it asserts the upgraded save has `building.storeys["0"]` and `building.tier == "wood"`. Do not edit the fixture.

- [ ] **Step 2: Run the check and confirm it fails.** Expected: `FAILED "save v3: ..."`.

- [ ] **Step 3: Add the default, the type and the step.** `fillMissing` gives old saves the default before the steps run. The step only adds floors and the tier.

- [ ] **Step 4: Run the checks.** Expected: all passed. The `"save upgrades run in order"` check still passes.

- [ ] **Step 5: Commit** (when asked).

---

### Task 3: Server rules (Construction and Inventory)

**Files:**
- Create: `src/Server/Construction.luau`
- Modify: `src/Server/Inventory.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- Consumes: Task 1's `Building.*` and the Config values; Task 2's `data.building`.
- **Produces.** Every function is pure on a save and returns `(ok: boolean, message: string)`. Storey is always `"0"`.
  * `Construction.floor(data, tile: string)`
    * Refusals: "Clear the trees first", "Already floored", "Not enough wood", "Not enough cash".
  * `Construction.removeFloor(data, tile: string)`
    * Refusals: "No floor there", "A rack is on it", "Pick up the roof first", "A wall stands on it".
    * The last one applies when a wall or edge piece would be left with no floored tile beside it.
  * `Construction.upgradeFloors(data)`
    * Refusals: "Already the top tier", `Lay {n} floors to upgrade ({have}/{n})`, "Not enough cash".
    * On success it returns the new tier's banner text (Global Constraints) as the message.
  * `Construction.placeWall(data, edge: string, wallId: string)`
    * Refusals: "Unknown item", "None in inventory", "Doesn't fit there", "Floor a tile beside it first", "A rack is in the way".
    * "A rack is in the way" applies when the edge is inside a rack's footprint.
    * On success it swaps out any old wall, then calls `dropUnheld`.
  * `Construction.placeRoof(data, tile: string, roofId: string, height: number, facing: number)`
    * Refusals: "Unknown item", "None in inventory", "Floor this tile first", "Bad height", "Bad facing", "Needs a wall to hold it up".
    * It swaps out any old roof piece, then calls `dropUnheld`.
  * `Construction.placeEdge(data, edge: string, roofId: string)`
    * Refusals: "Unknown item", "None in inventory", "Doesn't fit there", "Needs a roof beside it".
  * `Construction.pickUp(data, key: string, what: "wall" | "roof" | "edge")`
    * Refusal: "Nothing there". On success it calls `dropUnheld`.
  * `Construction.dropUnheld(data): number` removes every unheld roof and edge piece and returns how many went back to the inventory. A piece is "back in the inventory" simply because it is no longer placed.
  * `Construction.rackAllowed(data, rackId, anchor, facing): (boolean, string)`
    * Refusals: "Floor these tiles first (Build → Floor)", "Upgrade floors to Stone first", "Upgrade floors to Industrial first", "A wall is in the way".
- **Inventory changes:**
  * `placedCount` also counts walls, edge pieces and roof pieces in `building.storeys`.
  * `buy`:
    * Refuses a Wall or Roof item whose `buildTier` is above `building.tier` ("Upgrade floors first").
    * Charges `woodCost` from `data.wood` ("Not enough wood").
  * `sell`:
    * Refuses Wall and Roof items unless one is unplaced ("Pick it up first").
    * Refunds `woodCost × SellRefund` wood for Wood pieces.
  * `placeRack` calls `Construction.rackAllowed` after its own checks.
  * `repair`: placed pieces whose count is short are removed from the building, the same way "counts win" works for racks.

- [ ] **Step 1: Write the failing check** `"building: floors, walls, roofs and refusals"`. It uses a fake save with `land(49)` (a 7 × 7 block from `1,1`), `wood = 200` and `cash = 2e6`.
  * **Floors:**
    * Floor the 21 tiles of rows 1 to 3. `upgradeFloors` succeeds with message `You can now purchase stone brick walls and slate roofing`, and cash drops by 50000.
    * A second `upgradeFloors` is refused with `Lay 48 floors to upgrade (21/48)`.
  * **Rack gates:**
    * `placeRack("rack_small")` on an unfloored cleared tile (row 4, before it's floored): "Floor these tiles first (Build → Floor)".
    * `rack_frame` on the same tile: ok, then pick it up.
    * `rack_quantum` on floored tiles at Stone: "Upgrade floors to Industrial first".
  * **Walls and roofs:**
    * Buy and place `wall_stone_solid` on `"2,2,w"`.
    * Buy a `roof_stone_flat` and place it on `"2,2"` at height 40: ok.
    * The same at height 36: "Needs a wall to hold it up".
    * At height 22: "Bad height".
    * At facing 1.5: "Bad facing".
    * `placeRoof` with `roof_stone_eave`: "Unknown item". `placeEdge` with `roof_stone_flat`: "Unknown item".
  * **Swaps (Review Focus 2):**
    * Buy `wall_stone_window` and place it on `"2,2,w"`. `wall_stone_solid` is back in `Inventory.unplaced`, and the roof stays.
    * Floor 27 more tiles (rows 4 to 7, at $400 each) and upgrade to Industrial. Then swap in `wall_industrial_solid` (52 studs, above the roof at 40). The roof is dropped, and both the roof and the window wall are in `unplaced`.
  * **Racks and floors (Review Focus 1):**
    * Place a `rack_standard` facing 0 at `"4,2"` (covering `4,2` and `4,3`).
    * `removeFloor("4,3")` is refused with "A rack is on it".
    * `placeWall` on `"4,3,n"` is refused with "A rack is in the way".
  * **Selling (Review Focus 3):** `sell("wall_stone_window")` while it's placed: "Pick it up first".
  * **Splitting a roof:** a 3-tile roof row held only at its west end drops its east tile after `pickUp` of the middle tile.

- [ ] **Step 2: Write the failing check** `"building: old Quantum save keeps Industrial"` (Review Focus 4).
  * Use the Task 2 upgrade on a save with a placed `rack_quantum` on 4 tiles.
  * `upgradeFloors` is refused with "Already the top tier".
  * `Construction.rackAllowed` passes for that rack.

- [ ] **Step 3: Run the checks and confirm they fail.** Expected: `FAILED "building: floors, walls, roofs and refusals"`.

- [ ] **Step 4: Implement `Construction` and the Inventory changes** to the signatures and messages above.

- [ ] **Step 5: Run the checks.** Expected: all passed, including the existing rack, shop and repair checks.

- [ ] **Step 6: Commit** (when asked).

---

### Task 4: Requests and client state

**Files:**
- Modify: `src/Server/Services/EconomyService.luau`
- Test: playtest with `execute_luau` (Client)

**Interfaces:**
- Consumes: Task 3's `Construction.*`.
- **Produces `ShopRequest` actions.** Every one is refused with "Stand on your own plot" unless the player is standing on their own plot.
  * `"floor", nil, tile`
  * `"removeFloor", nil, tile`
  * `"upgradeFloors"`
  * `"placeWall", wallId, edge`
  * `"placeRoof", roofId, tile, { height, facing }`. The 4th argument is a table; read its two numbers by key, and refuse anything else as "Bad request".
  * `"placeEdge", roofId, edge`
  * `"pickUpPiece", what, key`
  * **Argument types** are checked as for the existing actions. Anything else is "Bad request".
- **`StateUpdate` gains `building = data.building`.**
- **After `upgradeFloors` succeeds,** a `BuildingTierUp` RemoteEvent fires to that player with `(tier, bannerText)`.

- [ ] **Step 1: Add the actions.** Add them to `onShopRequest` and to its header comment, plus `Net.event("BuildingTierUp")` in `start()`. Record analytics on floor and upgrade spends, as `buy` does now.

- [ ] **Step 2: Playtest.** From the Client, call `Remotes.ShopRequest:InvokeServer` with each of the following:
  1. `"floor"` on a cleared tile. Expected: `true`, and the `StateUpdate` `building` shows the floor.
  2. `"placeRoof", "roof_wood_flat", "5,5", { height = 22, facing = 0 }`. Expected: `false, "Bad height"`.
  3. `"placeRoof", "roof_wood_flat", "5,5", "x"`. Expected: `false, "Bad request"`.

  Then check that the console shows no errors.

- [ ] **Step 3: Commit** (when asked).

---

### Task 5: Drawing the building

**Files:**
- Create: `src/Server/Services/BuildingService.luau`
- Modify: `src/Server/Services/PlotService.luau` (call `BuildingService.build` from `PlotService.build` and clear it in `release`), `src/Server/Main.server.luau` (if services are listed there)
- Test: playtest screenshots

**Interfaces:**
- Consumes: `data.building`, the `Building` geometry, and the Config heights.
- **Produces:**
  * `BuildingService.build(plot: Model, frame: CFrame, building: any)` draws into `plot.Building` (a Folder). It skips the rebuild when `HttpService:JSONEncode(building)` matches the last build for that plot.
  * `BuildingService.clear(plot: Model)`
- **Template names** in `ServerStorage.BuildingModels`. Each one is a Model with a PrimaryPart, sized for one tile and stood at the origin.
  * Loading doors: `door_wood`, `door_stone`, `door_industrial`
  * Windows and doorways: `window_band`, `doorway_frame`
  * Pillar caps: `pillar_cap_stone`, `pillar_cap_industrial`
  * Roof structure: `truss_industrial`, `beam_timber`
  * Lamp: `lamp_industrial`
  * **Fallback:** a missing template is drawn as plain parts in the tier's colour, so the code works before the art lands.

- [ ] **Step 1: Implement the parts.**
  * **Floors:** merged into one part per run along a row, `Material` from the tier: WoodPlanks, Slate or Concrete. The Industrial tier uses the `CrackedConcrete` MaterialVariant if it exists.
  * **Walls:** 12 × height × 1, centred on the edge.
    * Pillars are 1.5 × height × 1.5 at each end. Wood uses a timber post; Stone and Industrial use stone or concrete, with a cap template.
    * `window`: solid below 60% of the height, then the `window_band` template.
    * `doorway`: a 4 × 7 opening.
    * `loading`: an 10 × 14 opening holding the tier's door template.
  * **Roofs:**
    * `flat` is a 12 × 1 × 12 slab at the height, with a beam (Wood or Stone) or truss (Industrial) under it.
    * `skylight` is a flat slab with a Glass centre at 0.5 transparency.
    * `slope`, `ridge`, `outer` and `inner` are built from WedgeParts with the Config pitch.
    * `gable` is a triangular wall of 2 wedges filling from the wall top to the roof's ridge line on that edge.
    * `eave` is a 12 × 1 × 2 trim strip.
    * Wood roofs use WoodPlanks, Stone roofs Slate, and Industrial roofs Metal (Roblox has no corrugated material; the `RustedMetal` variant if it exists).
  * **Lamps:** a `lamp_industrial` hangs under every Industrial `flat` and `skylight` tile where `(x + y) % 2 == 0`.

- [ ] **Step 2: Playtest.**
  * Use `execute_luau` on the Server to fill a test plot through `Construction` calls:
    * a 4 × 4 Stone room with one wall of each kind;
    * a flat roof at 40;
    * a pitched roof (slope, ridge, slope) at 44;
    * a gable and eaves.
  * Take `screen_capture` from outside at 3 angles, and from inside at player height.
  * Expected:
    * pieces line up on tile edges;
    * slopes meet the ridge with no gap;
    * the camera inside stays below the roof;
    * no errors.

- [ ] **Step 3: Measure parts.** Use `execute_luau` to count descendants of `Plot1.Building` with a full 15 × 15 Industrial floor and a flat roof on every tile. Expected: under 1,200. If it's more, merge flat roof runs at the same height and tier, the way floors are merged.

- [ ] **Step 4: Commit** (when asked).

---

### Task 6: Build menu, placement and the tier-up banner

**Files:**
- Create: `src/Client/BuildController.luau`
- Modify: `src/Client/UIController.luau`, `src/Client/Main.client.luau`
- Test: playtest

**Interfaces:**
- Consumes: Task 4's actions and `BuildingTierUp`; the `Building` geometry for previews.
- **Produces:**
  * `BuildController.start()`
  * `BuildController.floorMode(on: boolean)`
  * `BuildController.placePiece(itemId: string)`. Set it as `UIController.onPlacePiece`, the way `PlacementController` sets the rack callback.
- **UI:**
  * **HUD:** a **Build** button beside Shop and Inventory.
  * **Build panel:**
    * Floor (toggles floor mode: click cleared tiles; a second click on a floored tile offers Remove).
    * Upgrade floors. It shows the price and `have/needed`, and is greyed out until both are met.
  * **Shop and inventory:**
    * The shop gains **Walls** and **Roofing** tabs. Items above the floor tier show "Upgrade floors first". Wood items show the wood price.
    * Inventory rows for Wall and Roof items have a **Place** button.
  * **Placement preview:**
    * A ghost piece that snaps to the nearest edge (walls, gable, eave) or tile (roof pieces). It is green when `Building`'s checks would pass and red otherwise; the server decides either way.
    * Keys: R turns the facing; Q/E lower or raise the roof height by 4; on-screen ▲/▼ buttons do the same (44 px tap targets). Click places it.
    * Placed pieces get a "Pick up" ProximityPrompt, owner only, like racks.
  * **Tier-up:** `BuildingTierUp` shows a full-screen banner with the server's text for 4 seconds, plays a fanfare in `AudioController.groups.effects`, and opens the shop on the new tier's Walls tab with a "New" tag on those rows.

- [ ] **Step 1: Pick the fanfare sound.** `search_asset` (Audio, Creator Store, free) for a short fanfare or level-up sound, 1 to 4 seconds long. Put its id in `BuildController` with its name in a comment.

- [ ] **Step 2: Implement** the controller and the UI changes. The input bindings go through an InputContext enabled only while placing, as `PlacementController` does.

- [ ] **Step 3: Playtest with real input.**
  * In order:
    1. Floor 16 tiles through the Build panel.
    2. Upgrade to Stone.
    3. Buy and place a wall.
    4. Raise a roof piece to 40 and place it.
    5. Swap a wall.
    6. Pick up a roof piece.
  * Expected:
    * the banner reads `You can now purchase stone brick walls and slate roofing`;
    * the fanfare plays in Effects;
    * the inventory counts update after each step;
    * there are no errors.
  * Check the layout at a phone size with the Device Simulator.

- [ ] **Step 4: Commit** (when asked).

---

### Task 7: Art (store models, voxel details, materials)

**Files:**
- Create: `tools/blender/models/building.py`, `assets/models/Building_*.fbx`
- Modify: `docs/voxel-models.md`
- Studio (Edit, not code): `ServerStorage.BuildingModels`, `MaterialService` variants

**Ask the owner before this task:** inserting 4 store models, uploading 6 voxel models (permanent), and generating 3 materials (may upload textures).

- [ ] **Step 1: Insert the store models.**
  * The models: Rolling Shutter 129982592563384, Security Shutter 84938476411189 (view its thumbnail first), Rural Sliding Door 8219872065, and Hanging Industrial Ceiling Light 13407781492.
  * Insert each into `ServerStorage.BuildingModels`, delete every Script, LocalScript and ModuleScript inside, and scale it to fit a 10 × 14 opening (the doors) or to hang 3 studs (the lamp).
  * Name them per Task 5.
  * Expected: `GetDescendants` contains no `LuaSourceContainer`.

- [ ] **Step 2: Build the voxel models in Blender** with `voxel.py`, using the existing palette: `window_band` (multi-pane factory window, 12 wide), `doorway_frame`, `pillar_cap_stone`, `pillar_cap_industrial`, `truss_industrial` and `beam_timber`. Export them to `assets/models/Building_<name>.fbx`, then upload and insert them through the same flow as the tool models.

- [ ] **Step 3: Generate the materials.** Use `generate_material` for `CrackedConcrete` (base Concrete), `GrimyBrick` (base Brick) and `RustedMetal` (base Metal), into MaterialService.

- [ ] **Step 4: Playtest.**
  * Take the Task 5 screenshots again.
  * Expected: the Industrial hall reads like the reference (concrete floor, brick between pillars, trusses, skylights) and has no floating or clipped templates.
  * Show the owner the screenshots.

- [ ] **Step 5: Update the docs.** Add the asset ids and template names to `docs/voxel-models.md`. Save the place only if the owner asks.

---

### Task 8: Docs

**Files:**
- Modify:
  - `docs/CHANGELOG.md`
  - `docs/obsidian/Build a Data Center/Systems/` (new note `Building.md`, linked from the map canvas)
  - `docs/designs/build-a-data-center-v0.4.md` (refusals list, and a note that v0.5 is now Building)
- Test: none (docs only)

- [ ] **Step 1: Write the Building note.** Cover tiers, prices, the rack gates, the roof support rule, the save field and the templates, in the vault's existing style.

- [ ] **Step 2: Add a CHANGELOG entry** for v0.5 Building.

- [ ] **Step 3: Commit** (when asked).
