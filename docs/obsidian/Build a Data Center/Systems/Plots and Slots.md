---
type: system
status: built
version: v0.0
updated: 2026-12-18
tags:
  - build-a-data-center
  - system
---

# Plots and Slots

- **8 plots per server**, one per player, in a 4 × 2 layout with 16-stud paths between them (`Config.MaxPlots`, `Config.PlotOrigins`). A joining player gets the first free plot, and it's freed on leave. If none is free: "This server is full." Max Players must be set to 8 in Studio's Game Settings ([[Decision - Eight large forest plots]]).
- Each plot is an **11 × 11 grid of 12-stud tiles** (`Config.GridSize`, `Config.TileSize`), all forest at the start except the middle tile ([[Forest and Wood]]).
- Generators: slots `p1`–`p12` along the walls. Cooling: `c1`–`c12`.
- **Rack slots:** one rack per cleared tile, keyed `"x,y"`. Long racks take 2 tiles and the Quantum Rack 2 × 2 ([[Racks and Servers#Placing racks]]).
- Everything is built by code, because anything hand-built in Studio is wiped by the next Argon sync ([[Repo and Tooling]]). Rack, server and tree meshes are the exception: they're imported templates in `ServerStorage` ([[Voxel Models]]).
- The character spawns on their own plot (`PlotService`, on `CharacterAdded`).
