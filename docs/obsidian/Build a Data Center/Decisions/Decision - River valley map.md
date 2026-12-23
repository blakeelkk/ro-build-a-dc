---
type: decision
status: decided
decided: 2026-12-21
stage: build
affects:
  - "[[Map and Terrain]]"
  - "[[Plots and Slots]]"
updated: 2026-12-24
tags:
  - build-a-data-center
  - decision
---

# Decision: a river valley instead of a baseplate

The baseplate is replaced by a generated terrain valley, modelled on an aerial photo of a forest river. The details are in [[Map and Terrain]].

- **Plots on both banks of a river**, fronts facing the water. The south bank's plots are turned half round rather than mirrored, so handedness, tile keys and rack facings mean the same on both banks.
- **Bridges** between the banks: two between plot columns, and one from the south bank straight to the hub, so plots 5–8 don't have to walk back to a bridge.
- **A landing for a hub.** It became the town square on 2026-12-24.
- **Swimming is allowed.**
- **Dirt speed paths** along each bank (2.5× walk speed at first, 3.25× now) to get between plots quickly.
- **Impassable hills** on every side, held by invisible walls, with the camera's zoom capped so the map's edge never shows.
- **A waterfall** where the river begins and **a lake** where it ends, so neither end of the river shows the edge of the world.
- **Look:** Roblox's own `Grass` texture with the blades off, tinted to suit the voxel trees, like a reference the owner picked from another game. Rock only on true cliffs.
- **The default spawn is removed:** players always start on their own plot.
