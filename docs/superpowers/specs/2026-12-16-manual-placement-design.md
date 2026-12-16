# Manual placement: racks on cleared land, servers in chosen slots

* **Date:** 2026-12-16
* **Builds on:** v0.4 (`docs/designs/build-a-data-center-v0.4.md`), not yet published.

## Why

Building the data centre should feel like building. Today the game does it for the player: a bought rack drops onto the first free cleared tile, and a server goes into the next free space of a rack picked from a list. The player wants to choose where each rack stands on the land they cleared, and to walk up to a rack and choose the slot each server goes in.

Larger racks also take more land. This keeps clearing forest important all game, not only at the start.

## Goals

* A bought rack waits in the inventory until the player places it, on cleared tiles of their own plot that it fits on.
* Rack size grows with tier: T1 and T2 cover 1 tile; T3 and T4 cover 2 tiles (1×2, can be turned a quarter); T5 covers 4 tiles (2×2).
* Rack capacity is counted in slots. A rack of tier N has N slots, and a server of tier N fills N adjacent slots. A T4 rack holds four T1 servers or one T4 server.
* The player places servers by walking to a rack, opening it, and choosing the slot where the server starts. Racks can have gaps.
* A placed rack can be picked up again. The rack and its servers go back to the inventory.

## Non-goals

* Moving generators and cooling. They stay on the plot walls and place themselves.
* Placing racks anywhere off the tile grid. Racks snap to tiles.
* Moving a server between racks in one action. Take it out, then place it.

## Anti-goals (would make this a failure even if it works)

* Tap targets under 44 px on a phone. This is why servers are placed from a 2D panel, not by tapping 3D slot panels.
* A client deciding anything. Every placement is checked again on the server: own plot, cleared, free, in range, fits.
* Losing a player's items. Anything repair can't keep placed goes back to the inventory, never deleted.

## Decisions made with the author

| Question | Decision |
| --- | --- |
| Rack footprint | T1–T2 1×1, T3–T4 1×2 (turnable), T5 2×2 |
| Rack capacity | Tier N rack = N slots; tier N server = N slots |
| How racks are placed | A see-through preview that snaps to tiles under the mouse or finger, green where it fits, red where not; R key or a button turns it; click or tap to place |
| How servers are placed | Walk to the rack; its prompt "Open rack" opens a rack panel that draws the slots; tap an empty slot, pick a server; tap a server to take it out |
| The lower late-game ceiling (see Balance) | Build as written and tune after playtests (option 4 of 4) |

## Approaches considered

1. **Preview to place, rack panel for servers** *(chosen)*. You have to go to the rack, which is the feel the author wants, and the 2D panel keeps slot buttons phone-sized.
2. **Preview to place, tap the 3D slot panels.** Rejected: slot panels are about 1 stud tall, well under 44 px on a phone from a few steps away.
3. **Stand on a tile and press "Place rack here".** Rejected: no preview of a 2×2 footprint and no clean way to turn a rack.

## Design

### Config (`src/Shared/DataCenterConfig.luau`)

* Racks: `spaces` is replaced by `slots` = tier (1 to 5). New `size = { x, y }` in tiles: `{1,1}` for T1–T2, `{1,2}` for T3–T4, `{2,2}` for T5.
* Servers: new `slots` = tier.
* Prices, income, power and heat are unchanged. The match bonus (1.5× when tiers are equal) is unchanged.
* Shared helpers for the server and the client preview:
  * `Config.RackTiles(rackId, anchorKey, turned)` lists the tile keys a rack covers, or nil if it leaves the grid. The anchor is the rack's lowest x, lowest y tile. A turned 1×2 rack covers 2×1 instead.
  * `Config.ServerFits(rackPlacement, serverId, startSlot)` is true if slots `startSlot` to `startSlot + slots − 1` are inside the rack and empty.
* Load-time asserts: every rack has `slots` and `size`; every server has `slots`.

### Save layout

* A placed rack is saved once, under its anchor tile: `placements["x,y"] = { rack = "rack_dense", turned = false, servers = { ["1"] = "srv_basic", ["3"] = "srv_blade" } }`.
* `servers` maps the start slot to the server id. Keys are strings, so gaps don't break saving (the original design doc warned about number keys with gaps).
* Tiles a rack covers other than its anchor hold nothing in `placements`. Which tiles are taken is worked out from the anchors and sizes.
* Owned racks not in `placements` are the rack inventory, exactly like servers today.
* **Save version.** v0.4 is unpublished, so the layout changes in place: `SaveVersion` stays 1, and `Fixtures/save_v1.luau` is rewritten to the new layout. *If v0.4 is published before this ships*, this becomes `SaveVersion = 2`, with a migration step and a new `save_v2` fixture, and `save_v1` stays as it is.

### Rules (`src/Server/Inventory.luau`, data only, so self-checks can test them)

* **Buy rack:** adds to `items`. Never placed automatically, so "No free slot" can no longer happen on buy.
* **`placeRack(data, rackId, anchorKey, turned)`.** Refusals, in this order:
  * "None in inventory"
  * "Doesn't fit there": a tile is off the grid
  * "Clear the trees first": a tile is not in `clearedTiles`
  * "Something's already there": a tile is covered by another rack
* **`pickUpRack(data, anchorKey)`:** removes the placement; the rack and its servers stay owned, so they show in the inventory. "No rack there" if the anchor is empty.
* **`placeServer(data, serverId, anchorKey, startSlot)`.** Refusals:
  * "None in inventory"
  * "No rack there"
  * "Doesn't fit there": the slots are out of range or taken
  * "Not enough power" (as today)
* **`unplaceServer(data, anchorKey, startSlot)`:** "No server there".
* **Selling a rack** takes an unplaced one first. If all are placed, it picks up the last placed one in grid order, and its servers go to the inventory. Selling a server is unchanged: from the inventory first, then from a rack.
* **Repair (counts win).** Same idea as today, but nothing is placed automatically. Each step works through slots in order:
  * Racks: a rack whose tiles are off the grid, not cleared, or overlapping an earlier rack goes back to the inventory.
  * Servers: a server that is unknown, overflows its rack or overlaps another goes back to the inventory.
  * Power: if power drawn exceeds power available, servers come out from the last rack, as today.
  * Racks don't need re-placing, because unplaced racks are the inventory.

### Requests (`ShopRequest`, `src/Server/Services/EconomyService.luau`)

* `"placeRack", rackId, anchorKey, turned`: argument types checked (string, string, boolean). The player must be standing on their own plot, so the preview can't be used from across the map.
* `"pickUpRack", nil, anchorKey`: the player must be within `Config.RackRange` (12 studs) of the rack.
* `"place", serverId, anchorKey, startSlot`: within `RackRange` of the rack. `startSlot` must be a whole number.
* `"unplace", nil, anchorKey, startSlot`: within `RackRange`.
* Each refusal is logged with its reason, as today.

### On the plot (`src/Server/Services/PlotService.luau`)

* A rack is drawn centred over its tiles:
  * 1×1: 5 × 9 × 3 studs, as today.
  * 1×2: longer along the long axis.
  * 2×2: a wider, taller cabinet.
* It shows one panel per slot. A server's panel spans its slots and lights in the server's colour. Overheat makes the lit panels red, as today.
* Each rack has a `ProximityPrompt` "Open rack" (and "Pick up" as a second prompt, so they can't be pressed by mistake). The rack model carries its anchor key as an attribute so the client knows which rack it is.

### Client

* **Inventory panel (`UIController`):**
  * Unplaced racks get a "Place" button that starts the preview.
  * Unplaced servers show "Walk to a rack and open it to place this".
  * Placed racks and their servers no longer appear in the Inventory panel.
* **Placing preview (new `src/Client/PlacementController.luau`):**
  * A see-through copy of the rack follows the mouse or finger, using a raycast against the player's plot floor, and snaps to the nearest anchor tile.
  * It is green when `RackTiles` all exist, are cleared, and are free on the client's latest state. Otherwise it's red.
  * A bar at the bottom of the screen has Turn (also the R key), Place and Cancel. The 44 px tap minimum applies.
  * On phones, tapping the ground moves the preview and the Place button confirms.
  * The server decides; a refusal shows as a toast and the preview stays open.
* **Rack panel (new, in `UIController` or its own module, builder's choice):**
  * The "Open rack" prompt opens it. The client turns off prompts on racks that aren't on its own plot.
  * It draws the rack's slots top to bottom as rows at least 44 px tall. Filled blocks show the server's name and colour and span their slots.
  * Tapping an empty slot lists the unplaced servers. Each shows whether it fits from that slot, and "Match +50%" when tiers match.
  * Tapping a server offers "Take out".
  * The panel closes when the player walks more than `RackRange` away.
* **`StateUpdate`** sends, per placed rack: its anchor, id, `turned` and `servers` map. It also sends the set of taken tiles, so the preview can colour itself without asking.

### Tutorial (`TutorialService`)

* A new step, `placeRack`: "Place your rack on cleared ground. Open your Inventory and press Place." It fires when the first rack is bought and none is placed, and points at the Inventory button.
* `buyServer` fires after the first rack is *placed* (it fired after the first rack was bought).
* `placeServer` text: "Walk to your rack and open it to place your server." It points at the player's rack.
* `expand` fires when a rack placement is refused for "Clear the trees first" or "Something's already there" (it fired on a "No free slot" buy).
* That makes nine steps. Onboarding funnel numbers shift by one; this is safe because v0.4 is unpublished.

### Checks (`src/Server/SelfChecks.luau`)

* Footprints: `RackTiles` for each size, turned and not, at the grid edge.
* Placing a rack: on cleared free tiles; refusals for uncleared, overlapping and off-grid tiles.
* Picking up a rack moves its servers to the inventory.
* Servers by slot:
  * four T1 in a T4 rack;
  * one T4 in a T4 rack;
  * a T2 refused where only one slot is free;
  * gaps kept after taking one out.
* Selling a rack takes an unplaced one first.
* Repair:
  * an overlapping rack goes to the inventory;
  * a server that no longer fits goes to the inventory;
  * the power rule still applies.
* The rewritten example save loads with no repairs.

## Balance (decided: build as written, tune after playtests)

These rules lower capacity, and the author accepted that for now:
* **Per rack:** racks hold 1 to 5 slots instead of 2, 3, 4, 6 and 8 servers.
* **Late game:** land becomes the limit instead of power. A 7×7 plot fits only 9 Quantum Racks (2×2 each), so 9 Quantum Cores, where power and cooling allowed about 40 before. Top income is roughly a quarter of today's.
* **Early game:** barely changes. The first rack holds one Basic Server.

The author chose to keep the rules and tune the numbers after playtests. Slot counts, footprints, `GridSize` and prices are all in `DataCenterConfig`. These options were considered and set aside for now:
* a grid of 8×8, the most the current 100-stud plot spacing allows (16 Quantum Racks);
* more slots for top-tier racks.

## Builder's calls (from the review, settled here)

* **`RackRange`** (12 studs) is measured from the character to the centre of the rack's model, whatever its size.
* **Repair order:** "an earlier rack" means the earlier anchor in grid order (`Config.TileKeys`, row by row). When two racks overlap, the later one goes back to the inventory.
* **Rack panel:** slot 1 is drawn at the top.
* **Repair:** generators and cooling are still placed automatically on the walls, as today. Only racks stop being placed automatically.

## Left to the builder

* Exact rack model sizes and colours for 1×2 and 2×2.
* Whether the rack panel lives in `UIController` or its own module.
* Preview visuals: transparency, colour shades, any grid lines drawn on cleared tiles.
* The exact wording of refusals and toasts, keeping the meanings above.
