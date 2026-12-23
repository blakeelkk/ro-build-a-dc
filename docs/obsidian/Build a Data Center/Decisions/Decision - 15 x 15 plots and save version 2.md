---
type: decision
status: decided
decided: 2026-12-21
stage: build
affects:
  - "[[Plots and Slots]]"
  - "[[Forest and Wood]]"
  - "[[Save System]]"
updated: 2026-12-24
tags:
  - build-a-data-center
  - decision
---

# Decision: 15 × 15 plots that touch, and save version 2

Plots grow from 11 × 11 tiles (132 studs) to **15 × 15 (180 studs)** and touch, with no gaps, so the forest runs right up to the hills. The owner chose 15 × 15 over 13 × 13 and over keeping 11 × 11.

- **Free plots grow a forest too**, so the whole valley is woods even when the server isn't full.
- **Plot floors are hidden.** The ground is level with them, so trees seem to grow out of the ground.
- **A new player's starting tile** moves to the new middle, `8,8`.
- **Save version 2:** a growing grid would have pushed existing bases off-centre. Upgrade step `to = 2` in `src/Server/Services/Migrations.luau` moves every tile key (cleared tiles and racks) two tiles in on each axis. Wall slots (`p1`, …) stay as they are. A self-check covers it, and the owner's Studio save has already upgraded.

> [!warning] A break from the house rule
> The earlier rule was "v0.4 isn't published, so change the save layout in place and keep `SaveVersion = 1`". This change used an upgrade step instead, because the owner's Studio save already held racks and would have shifted. Going back to version 1 now would make the server refuse that save (it's newer than the code). From here on, upgrade steps are never edited. (Version 3 followed with [[Building]]; see [[Save System]].)

Cost: about 650 trees on each free plot's forest, plus the owner's forests: roughly 10,000 tree parts on a full server, plus about 1,100 scenery trees. Check performance on a phone before publishing.
