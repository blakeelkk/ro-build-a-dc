---
type: system
status: built
version: v0.5
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Building

Players floor their cleared tiles and build their own warehouse from walls and roof pieces, in three tiers: **Wood**, **Stone** and **Industrial**. The design is in `docs/superpowers/specs/2026-12-21-warehouse-building-design.md`, and the build plan is in `docs/superpowers/plans/2026-12-21-warehouse-building.md`.

## Tiers

Floors upgrade together, plot-wide. An upgrade is an expensive milestone, and it needs enough floored tiles first, so nobody lays one tile and rushes up. Each tier unlocks that tier's walls and roofing, and bigger racks.

| | Wood | Stone | Industrial |
| --- | --- | --- | --- |
| Wall height | 32 studs | 40 studs | 52 studs |
| Floor, per tile | 4 wood | $400 | $4,000 |
| Wall or roof item | 2 wood | $50 | $400 |
| Upgrade price | (the start) | $50,000 | $750,000 |
| Floored tiles needed | (none) | 16 | 48 |

- **Tier-up:** the server fires `BuildingTierUp` with a banner ("You can now purchase stone brick walls and slate roofing", or the Industrial version). The client dims the screen and pops in a slanted ribbon in the new tier's colour (Stone steel, Industrial purple) with the upgrade icon, for 4 seconds with a fanfare in the Effects group ([[Settings and Sound]]), then opens the Build panel with that tier's pieces marked NEW ([[UI and Style]]).
- **Refunds:** taking up a floor refunds half the current tier's floor price (in wood at the Wood tier). Walls and roof items sell at the usual 50%, but only while they aren't placed.

## Rack gates

- The **Open Frame Rack** needs no floor, so a new player can earn on bare ground.
- **Tier 2 and 3 racks** need every tile they cover floored.
- **High-Density** needs Stone floors, and **Quantum** needs Industrial.
- No wall may stand on an edge inside a rack's footprint.

The refusals: "Floor these tiles first (Build → Floor)", "Upgrade floors to Stone first", "Upgrade floors to Industrial first", "A wall is in the way" ([[Racks and Servers]]).

## Walls and roofs

- **Walls** stand on a tile edge, beside at least one floored tile. There are four kinds: solid, window, doorway, and loading (the door stands open).
- **Roof pieces** cover a floored tile at a height of 20 to 80 studs, in steps of 4. The pieces are flat, skylight, slope, ridge, outer corner and inner corner. A slope rises 8 studs across its tile, and a ridge peaks 4 above its edges.
- **Edge pieces** (gable, eave) go on an edge beside a roof.
- **Swapping:** placing a piece where one already stands swaps it, and the old one goes back to the inventory. Tiers mix freely, and gaps between a wall top and a roof are fine; there's no stretching.

### What holds a roof up

A roof tile is held when a wall on one of its edges is no taller than the roof. Joined roof tiles (at any height) stand or fall together. An edge piece falls when neither tile beside it keeps a roof. Whatever is left unheld after a change (a picked-up wall, a taller wall swapped in) goes back to the inventory: `Building.UnheldRoofs` finds it and `Construction.dropUnheld` takes it down.

## Code

| Where | What |
| --- | --- |
| `src/Shared/Building.luau` | Edge keys (`"x,y,n"` or `"x,y,w"`), roof heights, the edges inside a rack, and the roof support search. Shared, so the client preview and the server agree. |
| `src/Shared/BuildingShapes.luau` | What each floor, wall and roof piece is made of. The server draws the building with it and the client the placement preview, so they always match. |
| `src/Server/Construction.luau` | The rules as plain functions on a save, like `Inventory`: floor, removeFloor, upgradeFloors, placeWall, placeRoof, placeEdge, pickUp, rackAllowed. |
| `src/Server/Inventory.luau` | Counts placed pieces, charges wood for Wood-tier pieces, refuses to sell a placed piece, applies the rack gates, and repair takes down pieces a save doesn't own. |
| `src/Server/Services/EconomyService.luau` | Seven `ShopRequest` actions, each only while standing on your own plot ([[Remotes and Security]]); `StateUpdate` carries `building`. |
| `src/Server/Services/BuildingService.luau` | Draws the building into `plot.Building`, using `BuildingShapes`. Each placed piece is its own Model with `PieceWhat` and `PieceKey` attributes, and only pieces whose look changed are redrawn (under 1 ms to place one on a full Industrial plot; redrawing it all took about 0.45 s; the first draw on joining takes about 70 ms). |
| `src/Client/BuildController.luau` | Floor mode, piece placement, Pick up mode, and the tier-up banner. The bar's buttons carry their keys in chips: Turn R, Lower Q, Raise E, Done X; what's in hand shows on a dark strip above. Rack prompts are off while a mode is open, because they also use E. On short screens the hotbar hides too.<br>The preview works like a rack's: the piece itself, see-through, green where it fits and red where it doesn't. Walls keep their texture, so a window or door shows, under a coloured outline. Walls, gables and eaves snap to the tile edge nearest the pointer. A wall's front is its detailed side (bricks and sills stand proud); it starts facing out of the building, and R turns it round on the same edge. R turns a roof piece clockwise, as racks do. Gables and eaves follow their roof, so they don't turn. The arrow points out from a wall's front, away from a gable's or eave's roof, or to the low side of a roof piece. |
| `src/Client/UIController.luau` | The Build tile on the hotbar and the gold Build panel: Floor mode and Pick up mode as big buttons, the next upgrade with a floors bar, then walls and roofing as card grids by tier. A card's Buy stays rightmost; Place and Sell appear beside it once you own spares. Wood prices are brown buttons with the wood icon. |

## Save

`building = { tier, storeys = { ["0"] = { floors, walls, wallFacings, edges, roofs } } }` ([[Save System]]). `wallFacings` is optional: a wall placed before it existed has none, and points away from its floored side (`Building.WallFacing`). Only storey 0 is used; the save keeps a place for upper storeys later. Save version 3's upgrade floors every tile under a placed rack and sets the tier from the best rack the player owns, so no old rack stops working. Self-checks cover the rules, the upgrade and an old Quantum save.

## Art

- **Walls** are voxel models, one MeshPart each: `tools/blender/models/walls.py`, built with `voxel.py`'s `merge=True` (joins flat faces, under 3,000 triangles a wall). Precise collisions let players walk through doorways and the open loading doors.
- **Roofs and floors** are parts. Industrial roofs use the generated `RustedMetal` material; everything else uses built-in materials.
- **Details** are templates in `ServerStorage.BuildingModels`: the steel truss and timber beam under flat roofs (faceted stud models), and the hanging industrial lamp (a store model merged to 4 parts, lit with shadows). A missing template is drawn as plain parts.
- **Budget:** a full 15 × 15 plot comes to 585 parts at Wood and Stone, and 1,037 at Industrial (the limit is 1,200).

Asset IDs and how each template was made are in `docs/voxel-models.md`.
