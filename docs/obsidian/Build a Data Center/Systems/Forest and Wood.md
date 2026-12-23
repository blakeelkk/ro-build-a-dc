---
type: system
status: built
version: v0.3
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Forest and Wood

## Tiles and trees

- The plot is a 15 × 15 grid of 12-stud tiles (180 studs a side). One rack per cleared tile ([[Plots and Slots]]).
- New players start with only the middle tile (`8,8`) cleared.
- Trees get tougher further out:

| Ring | Trees per tile | Hits per tree | Wood per tree |
| --- | --- | --- | --- |
| 1 | 1–2 | 3 | 2 |
| 2 | 2 | 5 | 4 |
| 3+ (out to ring 7) | 3 | 8 | 8 |

Plus **1–2 filler trees** per uncleared tile: smaller trees that thicken the forest. They're chopped like the rest, for half the tile's hits and wood.

## How the forest looks

- **Models:** ten voxel trees built in Blender ([[Voxel Models]]), in `ServerStorage.TreeModels`. Each is picked at random, turned at random and scaled to its height.
- **Heights:** about 30 studs at the middle, 6 more per ring out, each tree ×0.6–1.4. Fillers are 0.35–0.75 of their ring's height. The outer rings feel like a real forest.
- **Seeded:** each tile's trees come from `Random.new(UserId * 64 + tile index)`, so a player's forest looks the same every join (review item C17, fixed).
- **Spacing:** every trunk keeps 2 studs of floor around its roots (`ForestService.hasRoom`, tested by a self-check). Main trees try a few spots near their own and keep their own spot if none is free; fillers with no room are skipped. A full plot has about 650 trees.
- **Walking:** players walk through leaves and branches; an invisible `Trunk` collider stops them at the trunk.
- **Free plots** are forested too (`WildForest`, seeded by the plot), so the valley is woods end to end. That forest is scenery: nobody can chop it, and it's swapped for the owner's own when the plot is claimed ([[Plots and Slots]]).
- **Hills and lake:** about 1,100 more trees cover the hills round the valley ([[Map and Terrain]]). They're scenery only.

## Chopping

The tools you own are tiles in the hotbar ([[UI and Style#Screens]]). Click or tap with one in hand. The axe's `Activated` fires on the server, which picks the nearest standing tree on your own plot within range, so a client can't name a tree to cheat. Every hit plays the hit effect (review item C15, fixed). When a tile's last tree falls, the tile is cleared and a rack can go there.

| Axe | Cost | Damage | Cooldown |
| --- | --- | --- | --- |
| Hand Axe | free | 1 | 0.4 s |
| Steel Axe | $500 | 2 | 0.35 s |
| Chainsaw | $5,000 | 4 | 0.25 s |

## Trees and rack placement

A cleared tile can still have a neighbour's canopy hanging over it. A rack can't be placed where any part of a standing tree is inside the rack's own box (0.5 studs smaller on each side), tested against the trees' real shapes with `GetPartsInPart`. The server refuses with "A tree is in the way"; the placement preview turns red for the same reason.

## Selling wood

Wood is kept and sold at a stand on your plot, a market stall just outside its front edge that works from both sides ([[Voxel Models]]): $5 per wood ([[Decision - Sell wood at a stand]]). The first rack and server ($35) cost about four ring-1 trees.
