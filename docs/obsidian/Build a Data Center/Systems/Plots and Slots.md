---
type: system
status: built
version: v0.0
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Plots and Slots

- **8 plots per server**, one per player, in a 4 × 2 layout, **touching** (`Config.MaxPlots`, `Config.PlotSpacing` = plot size). Plots 1–4 are on the river's north bank and 5–8 on the south bank ([[Map and Terrain]]). A joining player gets the first free plot, and it's freed on leave. If none is free: "This server is full." Max Players must be set to 8 in Studio's Game Settings ([[Decision - Eight large forest plots]]).
- Each plot is a **15 × 15 grid of 12-stud tiles**, 180 studs a side (`Config.GridSize`, `Config.TileSize`). It's all forest at the start except the middle tile, `8,8` ([[Forest and Wood]], [[Decision - 15 x 15 plots and save version 2]]).
- **Plots face the river.** Each plot has a frame, `Config.PlotFrames[i]`: its centre at ground level, turned so local +Z is the plot's front. The south bank's frames are turned half round. Everything on a plot is placed in its frame on the server and in the placement preview, so tile keys, rack facings and saves mean the same on both banks. Use the frame, not `Config.PlotOrigins`, for anything that depends on direction.
- **Hidden floors:** each plot's `Floor` part is invisible, with its top flush with the terrain (y = 1). It's still solid, and it's still what the placement preview aims at.
- **Free plots** grow a scenery forest (`WildForest`, seeded by the plot). It's swapped for the owner's own forest when the plot is claimed, and back when they leave.
- Generators: slots `p1`–`p12` along the plot's back wall, facing into the plot, each drawn from its model ([[Voxel Models]]). Coolers fit onto racks ([[Racks and Servers]]).
- **Rack slots:** one rack per cleared tile, keyed `"x,y"`. Long racks take 2 tiles and the Quantum Rack 2 × 2 ([[Racks and Servers#Placing racks]]).
- Everything is built by code, because anything hand-built in Studio is wiped by the next Argon sync ([[Repo and Tooling]]). The exception is the rack, server, cooler, generator, wood stand and tree meshes: they're imported templates in `ServerStorage` ([[Voxel Models]]).
- **Spawning:** there's no `SpawnLocation`. The character is moved onto their own plot, just outside its front edge (`PlotService`, on `CharacterAdded`).
