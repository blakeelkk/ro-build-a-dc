# Rack cooling: design

* **Date:** 2026-12-18. Approved in chat: "Per rack, sounds right — run with it".
* **Why:** a rack should look and feel like one complete machine with its own cooling. Today, coolers are lined up along the plot's front edge, and all heat and cooling go into one total for the plot.

## What the player sees

* **Buying and fitting:** you buy a cooler in the Cooling tab, and it goes to your inventory. You walk up to a rack, open its panel, and fit the cooler. The panel's new **Cooling** section shows the fitted cooler with a **Take off** button. When no cooler is fitted, it offers **Fit** for each cooler in your inventory.
* **One cooler per rack.** Fitting a new one sends the old one back to the inventory.
* **Heat is checked per rack.** A rack's heat (its servers' heat added up) is compared with its own cooler's output.
  * An under-cooled rack runs at cooling ÷ heat, never below `Config.MinEfficiency`, and only that rack's servers glow red.
  * A rack with no cooler and any servers runs at the minimum.
  * The HUD still shows the totals for heat and cooling. The "Overheating" banner shows when any rack is too hot and gives your overall rate: income earned ÷ income possible.
* **Any cooler fits any rack.** The numbers push you towards the cooler that matches the rack's tier.
* **Where each cooler mounts** (the rack's front faces −Z):

| Cooler | Tier | Mount | Look |
| --- | --- | --- | --- |
| Box Fan | 1 | on top | old-school fan in a square frame |
| Air Conditioner | 2 | on top of 1×1 racks, on the side (+X) of 1×2 and 2×2 racks | beige retro unit with grille slats |
| Immersion Tank | 3 | behind the rack, joined by pipes and a pump | dark tank with a coolant window |
| Liquid Cooling | 4 | tubes running up both sides, glowing | gaming-PC coolant loop, cyan neon (a `PointLight`) |

  Every mount stays inside the rack's own tiles. The gap around a rack is about 3.5 studs at the sides and 4.5 front and back, so a cooler never touches a neighbouring rack.
* **The plot's front edge** no longer holds coolers. Generators stay on the back wall.

## Numbers (tune after playtests, as agreed for v0.4)

The heat of a full rack of matching servers is 4 at tier 1, 24 at tier 2, 160 at tier 3, 1,040 at tier 4 and 7,200 at tier 5.

| Cooler | Cost | Cooling | Was |
| --- | --- | --- | --- |
| Box Fan | 15 | 5 | same |
| Air Conditioner | 400 | 50 | same |
| Immersion Tank | 6,000 | 200 | tier 4: 100,000 for 6,000 |
| Liquid Cooling | 100,000 | 8,000 | tier 3: 6,000 for 500 |

There is no tier 5 cooler yet, so Liquid Cooling covers both tier 4 and tier 5 racks.

## Saves

* **No save upgrade step.** Each rack's placement gains an optional `cooler` field (a Cooling item id). Old saves have none.
* **Existing coolers return to the inventory.** Without the cooling wall slots, `Inventory.repair` removes the `c1..c12` placements (anything that isn't a tile or a generator slot), and the coolers stay counted in `items`. Repair also drops a `cooler` that isn't a Cooling item, or that would place more of one than the player owns.
* **New players** start with the Box Fan in their inventory.

## Models

* **Built in Blender** with `tools/blender/voxel.py`, in a new `tools/blender/models/coolers.py`, exported to `assets/models/`.
* **Style:** voxel size 0.25, flat colours with about 12 or fewer per model, as `docs/voxel-models.md` says. Ideas come from the gallery and from retro and futuristic tech.
* **Placeholders until the meshes are in:** importing into Roblox creates permanent assets, so it waits for the owner's yes. Until then, `PlotService` draws each cooler from coloured parts at its mount point.
* **After import:** templates go in `ServerStorage.CoolerModels`, named by item id, and are fitted to the mount box the same way server templates are fitted.

## Approaches

1. **Per-rack heat, coolers fitted through the rack panel. Chosen:** it's what the author asked for, and it reuses the server placement flow.
2. **One shared heat total, with coolers mounted on racks for looks only.** Rejected by the author: a rack's cooling would mean nothing.
3. **Coolers placed on tiles next to racks.** Rejected: it uses up tiles, and the brief asks for cooling attached to the rack.

## Non-goals

* A tier 5 cooler.
* Choosing the mount side.
* Animated fans or flowing liquid. A spinning fan could come later.

## Left to the builder

* Exact model shapes and palettes.
* Placeholder part layout.
* Wording of messages.

## Revision: several coolers per rack, tier matching, Thermonuclear Cooling

* **Approved in chat (2026-12-18):** "The next free spot." / "higher tier cooling is more efficient with higher tier racks. Eg. Spamming box fans has bad efficiency, but having two liquid coolings is highly efficient" / "Looks good - to fix the tier gap issue, lets add a new tier of cooling: Tier 5: Thermonuclear cooling."
* **Several coolers per rack.** A rack stores a list of coolers (`coolers`). Fit adds the cooler to the next free spot of its kind; when none is left, it says "No room on this rack". The panel lists each fitted cooler with its own Take off.
* **Fixed sizes, never stretched.** Each cooler has a fixed size in studs (`unit`) and its model is scaled evenly to it. Every cooler fits a 1×1 rack (5 wide, 3 deep).
* **Spots.** Each face of a rack is a row that coolers fill in the order they were fitted: the top (rows of fans across the rack), the two sides (+X then −X; air conditioners and liquid loops share them) and the back (tanks and Thermonuclear share it). The 1×1 "air conditioner on top" exception is gone. One shared function (`Config.CoolerLayout`) decides the spots for the server's checks and for drawing.
* **Tier matching.** A cooler gives its full cooling on a rack of its own tier or lower, and half as much for each tier the rack is above it. A rack's cooling is the sum of its coolers.
* **Numbers.** By the old principle, a matching cooler covers a full rack of matching servers with about a quarter to spare.

| Cooler | Tier | Mount | Size (w × h × d) | Cost | Cooling | Was |
| --- | --- | --- | --- | --- | --- | --- |
| Box Fan | 1 | top | 2.5 × 0.9 × 2.5 | 15 | 5 | same |
| Air Conditioner | 2 | side | 0.95 × 2.25 × 3 | 400 | 50 | same |
| Immersion Tank | 3 | back | 4 × 4 × 3.5 | 6,000 | 200 | same |
| Liquid Cooling | 4 | side | 1.1 × 8 × 5.8 (the largest; too long for a 1 × 1 side) | 100,000 | 4,000 | 8,000 (owner: 4,000, so a Quantum Rack can run on four loops before Thermonuclear) |
| Thermonuclear Cooling | 5 | back | 5 × 5 × 3 | 1,500,000 | 16,000 | new (owner: 16,000, so it beats four liquid loops) |

* **Thermonuclear Cooling** is a retro-future fusion reactor: dark steel casing, yellow and black hazard bands, a glowing violet plasma core (its own Neon mesh) and pipes to the rack.
* **Saves.** Repair turns an old `cooler` into a one-item `coolers` list, drops ids that aren't coolers or that the player doesn't own, and returns to the inventory any cooler that no longer has a spot.
