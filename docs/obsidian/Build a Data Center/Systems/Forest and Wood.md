---
type: system
status: designed
version: v0.3
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Forest and Wood

## Tiles and trees

- The plot is a 7 × 7 grid of 12-stud tiles. One rack per cleared tile ([[Plots and Slots]]).
- New players start with only the middle tile cleared.
- Trees get tougher further out:

| Ring | Trees per tile | Hits per tree | Wood per tree |
| --- | --- | --- | --- |
| 1 | 1–2 | 3 | 2 |
| 2 | 2 | 5 | 4 |
| 3+ | 3 | 8 | 8 |

## Chopping

Click or tap with the axe → `ChopRequest` (no arguments). The **server** picks the nearest standing tree on your own plot within range, so a client can't name a tree to cheat. When a tile's last tree falls, the tile is cleared and a rack slot opens.

| Axe | Cost | Damage | Cooldown |
| --- | --- | --- | --- |
| Hand Axe | free | 1 | 0.4 s |
| Steel Axe | $500 | 2 | 0.35 s |
| Chainsaw | $5,000 | 4 | 0.25 s |

## Selling wood

Wood is kept and sold at a stand on your plot: $5 per wood ([[Decision - Sell wood at a stand]]). The first rack and server ($35) cost about four ring-1 trees.

> [!warning] Open review items
> - **C15:** hit effects only play when the tree falls; they should play every hit.
> - **C17:** tree counts must be repeatable (seeded by tile), not re-rolled each join.
>
> See [[Design Review]].
