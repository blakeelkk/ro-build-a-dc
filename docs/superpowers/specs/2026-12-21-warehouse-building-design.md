# Warehouse building: floors, walls and roofs, in three tiers

* **Author:** Dee
* **Date:** 2026-12-21
* **Status:** approved by Dee, 2026-12-21

## Why

At the moment, racks stand in a clearing in the forest. The goal is for each base to feel like a real data centre that the player builds up piece by piece, from a timber shed to a huge industrial warehouse. The reference is an empty industrial hall in the style of Half-Life and other Source-engine games: a cracked concrete floor, brick walls between concrete pillars, high factory windows, and a steel roof with skylights.

**Scale matters most.** The building should feel tall and industrial, like a real warehouse plot, and a tall building should block the view of the plot next door.

This was never part of the rollout plan, which runs from leaks (v0.5) to polish (v1.0). The only related idea there was an open decision to use wood as "possibly a material later". This design adds it as the next version, **v0.5 Building**. Leaks and everything after it each move back one version.

## Goals

* **Floors.** A cleared tile can be floored. Every rack except the Open Frame Rack needs a floored tile.
* **Floor tiers: Wood, then Stone, then Industrial.**
  * One upgrade for the whole plot re-floors every tile.
  * It also unlocks that tier's walls and roofing in the shop.
  * It unlocks the bigger racks.
  * It needs a minimum number of floored tiles first, so players can't lay one tile and rush to the top tier.
* **Walls and roofing are items** the player buys, holds in the inventory and places one at a time. Placing one where another already is swaps them, and the old piece goes back to the inventory. A warehouse grows gradually and can mix tiers.
* **Roofs placed by the player** at a height they choose, from flat roofs to pitched ones, with enough pieces that a roof can look seamless.
* **Rack gates.** High-Density racks need Stone floors or better. Quantum racks need Industrial.
* **Wood gets a use.** Wood-tier floors, walls and roofing are paid for in wood.
* **No base breaks.** Existing saves get floors under the racks they already have.

## Non-goals

* **Building upwards** (upper storeys). This is designed for below, so the save and code leave room for it, but it isn't built now.
* **Gameplay effects of walls or roofs.** A cooling bonus for enclosed rooms was raised and parked.
* **Roofs that build or fade on their own.** The player places every roof piece, and every roof is visible to everyone.
* **Free-form building.** Walls snap to tile edges, and roof pieces snap to tiles and height steps.
* **Interior props** (desks, crates, cable trays) and building on uncleared forest.

## Decisions

| Decision | Who made it |
| --- | --- |
| Floors are needed for racks. The Open Frame Rack is the exception, so a new player can start earning on bare ground. | Dee |
| One plot-wide floor tier: Wood, then Stone, then Industrial. High-Density needs Stone, Quantum needs Industrial. | Dee |
| A floor upgrade needs a minimum number of floored tiles. | Dee (the numbers are Claude's) |
| Walls and roofing are inventory items of their own tier. Placing one on an occupied spot swaps it, and the old piece goes back to the inventory. | Dee |
| Players place roofing themselves, over a wide height range, with flat, pitched and finishing pieces. | Dee |
| Existing racks get floors under them. | Dee |
| No cooling bonus from walls for now. | Dee |
| Building upwards goes in the design but is built later. | Dee |
| Art approach 3: big surfaces are Roblox parts with materials; details are store models where suitable, otherwise our own voxel models. | Dee |
| The wall kinds, roof pieces, height steps and pitch. | Claude, proposed |
| Prices, floor requirements, refunds and removal rules. | Claude, proposed (tuning) |

## How it plays

1. **Starting out.** A new player clears the middle tile and places an Open Frame Rack on bare ground, as they do today.
2. **Floors.** To place a Small Rack or bigger, they open **Build** (a new HUD button), choose **Floor**, and click cleared tiles. Each tile costs wood at the Wood tier, and a plank floor appears.
3. **Walls and roofing.**
   * They buy wall and roofing pieces in the shop, like racks. The pieces wait in the inventory.
   * From the inventory, a wall is placed on a tile edge, and a roof piece over a tile at a chosen height.
   * **Placing a piece where one already is swaps them:** the old piece goes back to the inventory. This is how a wooden shed becomes a brick warehouse a wall at a time.
   * **Gaps are fine.** Walls of different tiers are different heights, and pieces are never stretched to meet. A building can have gaps between a wall top and a roof. The reward for tiering up is being able to replace the old pieces with taller, better ones.
4. **Upgrading floors.** With enough floored tiles, **Build → Upgrade floors** moves the plot to Stone and then Industrial. Every floor rebuilds in the new material. The High-Density or Quantum rack unlocks, and so do that tier's walls and roofing in the shop.
5. **Removing things.**
   * Walls and roof pieces can be picked back up into the inventory. In the inventory, they sell for a 50% refund, like racks.
   * A floor can be removed for a 50% refund in the current tier's currency, except:
     * a floor with a rack on it;
     * a floor whose removal would leave a wall standing on no floor.

## Walls

* **Size and placement.** Each wall is 1 tile (12 studs) wide and stands on a tile edge with a floored tile on at least one side.
* **Height.** Each wall is its own tier's height: Wood 32 studs (~9 m), Stone 40 (~11 m), Industrial 52 (~15 m). For scale, a player is about 5 studs tall.
* **Wall items.** Every kind comes in all three tiers. There are 4 kinds × 3 tiers = 12 wall items, named like `wall_stone_window`.

| Kind | What it is |
| --- | --- |
| Wall | Solid wall |
| Window wall | Solid lower half, with a band of factory windows high up, like the reference |
| Doorway | A wall with a person-sized opening |
| Loading door | A wall with a roller door or sliding door the width of the tile, standing open |

## Roofing

* **Placement.**
  * A roof piece goes over one floored tile. Each tile holds one roof piece.
  * The player picks the piece's height and, for sloped pieces, which way it faces.
  * **Roofs must be held up by a wall.** See "What holds a roof up" below.
  * Placing a piece on a tile that already has one swaps them.
* **What holds a roof up.** (Dee's rule; the details are Claude's call.)
  * A roof piece is **held** if a wall stands on one of its tile's four edges and the piece's height is at or above that wall's top.
  * Roof pieces on side-by-side tiles join up into one roof, whatever their heights. A gable end or eave on an edge also joins the roof pieces on either side of it.
  * Every roof must contain at least one held piece. A piece can't be placed where it would join no held roof and isn't held itself.
  * **When a wall is removed or swapped,** the server checks every roof again. A roof with no held piece left goes back to the inventory, piece by piece, along with its gable ends and eaves. Swapping in a taller wall counts too, if the wall now rises above the roof resting on it.
* **Height range.** A roof piece sits 20 to 80 studs above the floor, in 4-stud steps (16 heights). The heights are measured to the low edge of a sloped piece.
  * **Why 20 studs at the lowest:** it stays above a player and a zoomed-in camera.
  * **Why 80 studs at the highest:** it leaves room above the tallest wall (52) for a pitched roof.
  * Inside, the default camera moves in front of the roof on its own, so a low roof only brings the camera closer. It never hides the player.
* **Pitch.** One pitch, rising 8 studs over one tile (about 34°). That is a multiple of the 4-stud height steps, so a slope's high edge always lands on a height another piece can use. Wall heights (32, 40, 52) are multiples of 4 too. A higher ridge is built by stacking a sloped run up the height steps.
* **Roof items.** Every kind comes in all three tiers, so there are 8 kinds × 3 tiers = 24 roof items, named like `roof_industrial_flat`.

| Piece | What it is | Why it's needed |
| --- | --- | --- |
| Flat roof | A flat slab over the tile | The basic piece, and the Industrial look |
| Skylight | A flat roof with a glass panel | The light through the roof in the reference |
| Slope | One tile of sloped roof, facing one of four ways | Pitched roofs |
| Ridge | The peak where two slopes meet, sloping down both ways | Joins two slopes without a gap |
| Outer corner | A slope turning an outside corner (a hip) | The corners of a hipped roof |
| Inner corner | A slope turning an inside corner (a valley) | L-shaped buildings |
| Gable end | A triangular wall panel under the end of a slope or ridge, on a tile edge | Closes the triangle between a wall top and a pitched roof |
| Eave edge | A thin overhanging trim along a roof edge | Hides the slab edges so the roof reads as one piece |

* **Making a roof seamless.** Gable ends and eave edges sit on tile edges, like walls, so each one is placed on an edge and keyed by it. The others sit on tiles.
* **The flat roof's look by tier:** under a Wood flat roof there are timber beams; under Stone, timber beams with slate on top; under Industrial, steel trusses with corrugated metal on top. An Industrial lamp hangs under every second Industrial flat roof or skylight piece.

## Tiers

| | Wood | Stone | Industrial |
| --- | --- | --- | --- |
| Floor | Wood planks | Slate flagstones | Concrete |
| Walls (voxel models) | Horizontal boards of mixed lengths in four browns, dark corner posts | Grey bricks in running bond, mortar set back | Corrugated ribs, orange-red above a teal band, dark steel columns | Corrugated metal, orange-red above a teal band, between dark steel columns |
| Wall height | 32 studs | 40 studs | 52 studs |
| Roofing | Wooden shingles | Slate | Corrugated metal on steel trusses |
| Loading door (standing open) | Barn door slid aside on its rail | Grey roller shutter, rolled up | Roller shutter, rolled up, with a hazard strip |
| Floors unlock | Small and Standard racks | High-Density rack | Quantum rack |

## Prices and requirements

These are starting values in `DataCenterConfig`, for tuning in playtests.

| | Wood | Stone | Industrial |
| --- | --- | --- | --- |
| Floor, per tile | 4 wood | $400 | $4,000 |
| Wall item, any kind | 2 wood | $50 | $400 |
| Roof item, any kind | 2 wood | $50 | $400 |
| Upgrade floors to this tier | free (the start) | $50,000 | $750,000 |
| Floored tiles needed before upgrading to this tier | none | 16 | 48 |

* **Why these prices:** a ring-1 tile yields 2 to 4 wood, and an outer tile yields 24, so clearing a tile roughly pays for its floor. **Tiering up is the expensive milestone; the pieces are cheap** (Dee's direction). The Stone upgrade costs about four High-Density racks, and the Industrial upgrade about five Quantum racks. Rebuilding 60 walls at the new tier costs a few percent of that.
* **Why these floor counts:** 16 tiles is a 4 × 4 warehouse, or about two rings of clearing. 48 tiles is close to a cleared 7 × 7 square, a third of a plot. Both need real clearing and building, and neither is far beyond where a player who can afford the upgrade would be.
* **How an upgrade works:** one fixed price, and every floor already laid reskins for free. After the upgrade, new floors cost the new tier's price. Walls and roofing never upgrade; they are bought and swapped in one at a time.
* **Making the milestone feel big** (Claude's call): an upgrade shows a full-screen banner naming what can now be bought (Dee's wording): "You can now purchase stone brick walls and slate roofing" for Stone, and "You can now purchase industrial brick walls and corrugated metal roofing" for Industrial. It also plays a fanfare in the Effects sound group, and opens the shop on the new tier's walls and roofing, marked "New".

## Art

* **Big surfaces: plain parts built in code.**
  * This covers floors, walls, flat roofs, slopes, gable ends and eaves.
  * Each tier uses Roblox's built-in materials: WoodPlanks, Slate, Brick, Concrete, Metal and Glass (there is no corrugated material: the `RustedMetal` variant gives Industrial roofs that look).
  * The Industrial tier also uses three custom materials made with Studio's material generator: cracked concrete, grimy brick and rusted corrugated metal.
  * Floor runs along a row of tiles are merged into one part, as the cleared ground is today.
  * Slope pieces are wedge parts. Corners and ridges are a few wedges each.
* **Details from the Creator Store.** These are free models that fit, found by searching:

  | Piece | Store model |
  | --- | --- |
  | Industrial loading door | *Rolling Shutter* (129982592563384, by cube3D) |
  | Stone loading door | *Security Shutter* (84938476411189, by cube3D), not yet viewed |
  | Wood loading door | *Rural Sliding Door* (8219872065, by bbsflare) |
  | Industrial lamp | *Hanging Industrial Ceiling Light* (13407781492, by LeFishe22) |

  * Before use, each model is checked for scripts, and any script is deleted.
  * Each is resized to one tile and recoloured to our palette where needed.
  * Each is kept as a template in `ServerStorage.BuildingModels`, like the tool models.
* **Details we make as voxel models,** where nothing in the store fit our style:
  * the factory window band and the doorway frame;
  * the Stone and Industrial pillar caps;
  * the steel roof truss and the timber beam.

  These are made in Blender with `tools/blender/voxel.py`, using the same palette as the racks and tools, then uploaded.
* **If the mix looks chopped** once it's in game, any piece can be swapped for another without changing code, because each piece is taken from one template.

## Data

* **Save fields.** One new save field, `building`:

  ```
  building = {
      tier = "wood" | "stone" | "industrial",    -- the floor tier
      storeys = {
          ["0"] = {
              floors = { ["x,y"] = true },
              walls = { ["x,y,n"] = "wall_stone_window" },             -- item id per edge
              edges = { ["x,y,n"] = "roof_wood_gable" },               -- gable ends and eaves, per edge
              roofs = { ["x,y"] = { id = "roof_industrial_slope", height = 44, facing = 1 } },
          },
      },
  }
  ```

* **Edge keys.** Each tile owns its north (`n`) and west (`w`) edges. The south and east edges of the last row and column use the neighbouring tile key past the grid: `x,16,n` and `16,y,w`. Every edge therefore has exactly one key.
* **Inventory.** Wall and roof items in the inventory use the existing inventory counts, so no new field is needed.
* **Storey 0 is the ground.** Only storey 0 is used now. Keys are strings because DataStores need them to be.
* **The save upgrade (SaveVersion 2 to 3):**
  * Every tile under a rack gets a floor.
  * The tier is the lowest one that allows every rack the player owns: Industrial if they own a Quantum rack, Stone for High-Density, otherwise Wood. These players keep their tier even below the floor count.
  * There are no walls or roofs.
  * A self-check covers this upgrade on the stored example save.

## Rules the server checks

Every request goes through the existing `ShopRequest`, with new actions.

* **`floor x,y`:**
  * The tile is cleared and on the player's plot.
  * The tile isn't floored yet.
  * The player can pay the current tier's floor price.
* **Buying a wall or roof item** uses the existing `buy`:
  * The item's tier has been reached by the floors.
  * The player can pay.
* **`placeWall key itemId`:**
  * The key is a valid edge, and the item is a wall in the inventory.
  * At least one tile beside the edge is floored.
  * The edge isn't inside a rack.
* **`placeRoof x,y itemId height facing`:**
  * The tile is floored, and the item is a tile roof piece in the inventory.
  * The height is 20 to 80 in steps of 4.
  * The facing is 0 to 3.
  * The piece is held, or it joins a roof that has a held piece.
* **`placeEdge key itemId`:**
  * The key is a valid edge, and the item is a gable end or eave in the inventory.
  * At least one tile beside the edge is floored.
  * A roof piece is on at least one side.
* **Swapping.** For `placeWall`, `placeRoof` and `placeEdge`, any piece already in that spot goes back to the inventory in the same step. The placed piece comes out of the inventory, so nothing is lost or copied.
* **After removing or swapping a wall, or picking up or swapping a roof piece** (which can split a roof in two), every roof without a held piece goes back to the inventory in the same step.
* **`pickUp key`:**
  * A wall, roof piece or edge piece is there.
  * It goes back to the inventory.
* **`removeFloor x,y`:**
  * The tile has no rack.
  * The tile has no roof piece.
  * No wall or edge piece would be left with a floor on neither side.
* **`upgradeFloors`:**
  * The next tier exists.
  * The plot has at least that tier's number of floored tiles.
  * The player can pay.
* **Rack placement adds three checks:**
  * A rack above tier 1 needs every tile it covers to be floored.
  * The rack's tier must be allowed by the floor tier.
  * The rack can't cross an edge that has a wall.
* **Walls can't cut through racks.** A wall can't go on an edge between two tiles of the same rack, such as the middle of a Standard or Quantum rack. (Claude's call.)
* **Prestige, later.** Prestige will reset cleared land, so it also resets the floors to bare Wood and takes down every wall and roof. Whether those pieces return to the inventory is settled when prestige is built.

The refusal text tells the player what to do, for example "Floor this tile first (Build → Floor)" or "Lay 16 floors to upgrade (9/16)". This doubles as the tutorial hint, so no new tutorial step is needed. (Claude's call.)

The new refusal codes are:
* `build.notCleared`, `build.floored`, `build.noFloor`, `build.hasRack`, `build.hasRoof`;
* `build.needsFloor`, `build.badHeight`, `build.badFacing`, `build.unsupported`, `build.notInInventory`;
* `build.maxTier`, `build.fewFloors`;
* `rack.needsFloor`, `rack.needsTier`.

Self-checks cover each of these, plus forged keys, forged item ids and heights, a swap that puts the old piece back in the inventory, and a roof that falls back to the inventory when its last wall is removed or when picking up its middle splits it.

## Building upwards (later, not built now)

* **What it is:** an Industrial-tier plot could add a second storey: a floor at a set height, reached by stairs or a lift, with racks on it.
* **What this design already does for it:**
  * Floors, walls, edges and roofs are saved per storey.
  * Placement and the rules take the storey as an input that is always 0 for now.
* **Open questions to settle then:**
  * How high is a storey?
  * Does an upper floor need a floor or roof under it, and what happens to the roof pieces it covers?
  * How do players get up?
  * Do upper storeys cost more?

## Approaches considered

1. **Parts and materials only.** This is closest to the reference and cheapest to scale, but it would look more realistic than the voxel racks inside it.
2. **Voxel models for every piece.** This matches the game's style, but it means dozens of models, and it looks least like the reference.
3. **A mix: parts and materials for big surfaces, with store or voxel models for details.** **Chosen by Dee.** It looks close to the reference while keeping the game's style in the details, and it can be adjusted piece by piece if it looks chopped.

## Left to the builder

* **The Build menu's layout.** It should follow the existing shop and inventory UI, with tap targets of at least 44 px. Choosing a roof height needs up/down controls (keys and on-screen buttons) while placing.
* **The placement preview** for floors, walls, roof pieces and edge pieces. It should reuse PlacementController's green/red ghost, and show the chosen roof height.
* **The finer art details:** the sizes of pillars, trusses and beams, as long as the hall reads like the reference.
* **The custom materials.** Material generation may upload images to Roblox, so ask the owner before running it.

## Risks

* **Part count.**
  * On a full plot (225 tiles) at the Industrial tier, with a wall on every outer edge and a roof piece on every tile, there are about 1,000 parts per plot: floors merged by row, 225 roof pieces of 1 to 4 parts each, 60 walls with pillars, and lamps. That is about 8,000 parts across 8 plots.
  * Check this in a playtest with SceneAnalysis. If it's too many, merge flat roof runs at the same height and tier the way floors are merged.
* **Placement on edges and at heights** is the fiddliest client work. The pointer has to pick an edge or a tile at a chosen height, not just a tile on the ground.
* **Roof pieces meeting cleanly.** Slopes, ridges and corners have to line up at every height step and facing. Self-checks can't see gaps, so this needs screenshots from several angles.
* **Store models** are other people's work. Any one of them can be swapped for a voxel model if it's moderated or looks out of place.
* **Models in the place, not the repo.** Like the tool templates, the store and voxel templates live in the place, not the repo, so a fresh clone needs them inserted. `docs/voxel-models.md` lists their IDs.
