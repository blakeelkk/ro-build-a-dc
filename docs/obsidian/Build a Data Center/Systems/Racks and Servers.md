---
type: system
status: built
version: v0.1
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Racks and Servers

The original design doc's five "racks" became **servers**. **Racks** are a new item that take a floor slot and hold servers ([[Decision - Separate tiered racks and servers]]).

## Racks

| Rack | Tier | Cost ($) | Slots | Tiles | Collider (studs, W × H × D) |
| --- | --- | --- | --- | --- | --- |
| Open Frame Rack | 1 | 10 | 4 | 1 × 1 | 5 × 9 × 3 |
| Small Rack | 2 | 100 | 8 | 1 × 1 | 5.25 × 9 × 3 |
| Standard Rack | 3 | 1,000 | 12 | 1 × 2 | 5 × 10 × 15 |
| High-Density Rack | 4 | 12,000 | 16 | 1 × 2 | 5.83 × 10 × 15.83 |
| Quantum Rack | 5 | 150,000 | 20 | 2 × 2 | 15 × 12 × 15 |

The collider is the invisible body used for placing and clicking (`RACK_SIZES`, plus `RACK_SIZE_BY_ID` for a rack whose mesh is a different size, in `DataCenterConfig.luau`). A tile is 12 studs.

Open Frame Rack was added so each server tier has a matching rack ([[Decision - Fifth rack tier]]). Names and costs are starting values.

## Bays and slots

Every rack has **4 bays** side by side (`Config.RackBays`). Each bay is one slot per tier tall, so a tier-N rack has 4 × N slots ([[Decision - Four bays per rack]]).

- A tier-N server fills N slots, all in one bay. **No server spans two bays.**
- So a rack holds four servers of its own tier: a Quantum Rack fits 4 Quantum Cores, or 20 Basic Servers, or any mix that fits the bays.
- A server only fits a rack of its own tier or higher: a lower-tier rack's bays are too short.
- Slots are numbered down bay 1 (slot 1 at the top), then bay 2, and so on (`Config.SlotBay`). A Quantum Rack's slot 7 is bay 2, shelf 2.
- Saves keep each server by its start slot (`"1"`–`"20"`). Saves from before bays only used slots 1 to tier, which is bay 1, so they still load unchanged.

On the 3D rack models, each shelf's opening (`Slot<n>` attachment on the shelf top, one per tier; size in the template's `ServerSize` attribute in `ServerStorage.RackModels`) is split into 4 bays as columns × layers × rows, whichever makes each bay closest to a flat rack unit, twice as wide and deep as tall (`Config.BayCell`). Bays fill the bottom layer's front row first, so servers stack up from the shelf. The tall Open Frame and Small racks stack 4 layers; the Quantum Rack uses 2 × 2; the long Standard and High-Density racks run 1 × 4, front to back. A server is drawn as one model per shelf it takes, stretched to fill its bay there.

## Servers

| Server | Tier | Cost ($) | Income ($/s) | Power | Heat |
| --- | --- | --- | --- | --- | --- |
| Basic Server | 1 | 25 | 1 | 1 | 1 |
| Blade Server | 2 | 250 | 8 | 5 | 6 |
| GPU Cluster | 3 | 2,500 | 60 | 30 | 40 |
| AI Supercomputer | 4 | 30,000 | 500 | 200 | 260 |
| Quantum Core | 5 | 400,000 | 5,000 | 1,500 | 1,800 |

Racks draw no power and make no heat.

## Tier match

A server fits any rack of its tier or higher (see [[#Bays and slots]]). A server in a rack of **its own tier** earns **1.5×** (`Config.MatchBonus`); anywhere else it earns its listed income. A tier 4 rack full of tier 1 servers earns less than one full of tier 4 servers, so players gain most by upgrading both together ([[Decision - Tier match bonus]]).

## Buying and selling

- **Buy a rack or a server:** goes to the inventory. Never placed automatically.
- **Place / take out servers:** see [[Server Inventory]].
- **Sell a server:** from the inventory first, otherwise from the last rack in grid order.
- **Sell a rack:** 50% refund for the rack; its servers go to the inventory.

## Placing racks

- Press Place on a rack's card in the Inventory to enter placement mode. A see-through copy of the rack model follows the pointer, green where it fits and red where it doesn't, with an arrow showing its front.
- The tile under the pointer is the pivot; long racks trail their other tiles behind the front. Turn it clockwise in four facings (saved as `facing` 0–3); the buttons sit at the bottom left, with their keys in chips (Turn R, Cancel Q), under a strip with the rack's name and how many are left.
- It fits only on cleared tiles not taken by another rack, and where no tree is inside the rack's box ([[Forest and Wood#Trees and rack placement]]). The server checks all of this again (`Inventory.placeRack`).
- Placement mode stays open while you have more of that rack, so you can place several in a row.
- A placed rack can be picked up; it and its servers go back to the inventory.

## Cooling on racks

Coolers fit onto racks; they no longer sit along the plot's front wall. Design: `docs/superpowers/specs/2026-12-18-rack-cooling-design.md` (and its "Revision"). Plan: `docs/superpowers/plans/2026-12-18-multi-coolers.md`.

- **Fitting:** buy a cooler in the Cooling tab and it goes to the inventory. Open a rack and fit it, or take it off again, in the panel's Cooling section: one row per kind of cooler you have, with "2 of 5 attached" (on this rack, out of those plus your spares). A rack takes **several coolers** while there's room (`Config.CoolerLayout`); otherwise you get "No room on this rack".
- **On the back:** every cooler sits on the rack's back, flush with it, and keeps to its own place (`mount` in Config):
  - **Floor:** Immersion Tanks and Thermonuclear, side by side in one row, never stacked.
  - **Middle:** Liquid Cooling, halfway between the floor row and the top rows.
  - **Top:** Box Fans along the top edge, with Air Conditioners beside or under them.

  There's room while the rows fit the back's width and height. On its own, a kind fits this many:

| Rack | Box Fan | Air Conditioner | Immersion Tank | Liquid Cooling | Thermonuclear |
| --- | --- | --- | --- | --- | --- |
| 1×1 | 6 | 8 | 1 | 1 | 1 |
| 1×2 | 8 | 10 | 1 | 2 | 1 |
| 2×2 | 24 | 36 | 3 | 8 | 3 |

  A Quantum Rack takes three Thermonuclear, four Liquid Cooling and six Box Fans together. If a save has more on a rack than fits, repair keeps the strongest and returns the rest to the inventory. (This replaces the spec's top, side and back spots and some of its sizes.)

  Each cooler is drawn from its voxel template, scaled to its spot, and the glowing ones get a light.
- **Heat is checked per rack:** a rack's servers' heat against its own coolers' output. A cooler gives half as much cooling for each tier the rack is above it (`Config.CoolerOutput`). An under-cooled rack runs at cooling ÷ heat, never below `Config.MinEfficiency`, and its servers glow red. A rack with servers and no cooler runs at the minimum.
- **Overheating looks:** a hot rack pulses red, faster and stronger the hotter it is (`Config.HeatLevel`, 0 to 1). From halfway (running at 60% or less) it also burns, with flames and smoke growing up to the minimum. Everyone sees it (`HeatController`).
- **Cooler tiers:**

| Cooler | Tier | Cost | Cooling |
| --- | --- | --- | --- |
| Box Fan | 1 | $15 | 5 |
| Air Conditioner | 2 | $400 | 50 |
| Immersion Tank | 3 | $6,000 | 200 |
| Liquid Cooling | 4 | $100,000 | 4,000 |
| Thermonuclear Cooling | 5 | $1,500,000 | 16,000 |

## Models

The racks, servers and coolers are voxel models from Blender ([[Voxel Models]]). A placed rack's prompts show on the prompt card in the bottom-left corner: its icon and name, Open rack (E) and Hold to pick up (F) ([[UI and Style]]). Opening a rack shows the purple Rack panel: a heat-versus-cooling bar, the coolers, then each bay as a box with "N of M slots free", a Place button, and its servers as small tier cards with Take out ([[UI and Style]]).

Related: [[Economy]], [[Plots and Slots]]
