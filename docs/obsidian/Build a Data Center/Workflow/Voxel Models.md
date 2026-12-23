---
type: workflow
status: active
updated: 2026-12-24
tags:
  - build-a-data-center
  - workflow
---

# Voxel Models

Racks, servers, coolers, generators, trees, animals, tools and walls are voxel models built by Python scripts in Blender, then imported into Studio as templates. The wood stand, some building details and the UI's icons use a second style, **faceted studs** (the faceted stud models skill), and come out as `.glb` files or pictures. Full how-to: `docs/voxel-models.md` in the repo.

## Pipeline

1. **Build:** `tools/blender/voxel.py` holds the helpers (`box`, `line`, `fill`, `finish`, `export_all`). Each model set has a script in `tools/blender/models/`: `racks.py`, `servers.py`, `trees.py`, `coolers.py`, `power.py`, `animals.py`, `tools.py`, `walls.py`; the faceted ones are in `models/building/` and `models/icons/`. A model is a grid of voxels, each a palette key; one palette image (1 pixel per colour) means one material per model.
2. **Export:** `export_all` writes an `.fbx` and a palette `.png` per model to `assets/models/`. Roblox allows 20,000 triangles per mesh.
3. **Upload:** Open Cloud `POST /assets/v1/assets` (Studio MCP `open_cloud_invoke`, scopes `asset:read` and `asset:write`), then poll the operation for the asset ID. Uploads are permanent assets on the account, so **ask the owner first**.
4. **Template:** insert into `ServerStorage`, remove the `PackageLink`, stand it up (Blender is Z-up, Roblox is Y-up), square it to the axes, put the pivot at its base, and move it into the template folder.

## Template folders

| Folder | Holds | Notes |
| --- | --- | --- |
| `ServerStorage.RackModels` | 5 racks | `Slot<n>` attachments on each shelf top; `ServerSize` attribute. Copied to `ReplicatedStorage` at runtime so the placement preview can draw them. |
| `ServerStorage.ServerModels` | 5 servers | Stretched to fill a bay cell, one model per shelf. |
| `ServerStorage.CoolerModels` | 5 coolers | Scaled to their spot on the rack's back; glowing parts are Neon. Named by item id. |
| `ServerStorage.PowerModels` | 4 generators | Pivot at the base, front −Z, box collision; `Glow` parts are Neon. Named by item id. |
| `ServerStorage.WoodStand` | the wood stand | One Model, not a folder: a studded market stall ([[Forest and Wood]]). |
| `ServerStorage.ToolModels` | 3 tools | Hand Axe, Steel Axe, Chainsaw. A `Hold` attribute and grip attachments say how they're held. |
| `ServerStorage.BuildingModels` | 12 walls, and details | Walls named `wall_<tier>_<kind>`; also window and door frames, the truss, the beam and the lamp ([[Building]]). |
| `ServerStorage.TreeModels` | 10 trees | Pivot at the trunk's foot. Meshes don't collide (`CanCollide` off, `CanQuery` on). |
| `ServerStorage.AnimalModels` | 10 animals | Moose, bear, deer, boar, wolf, owl, squirrel, fox, raccoon, rabbit. Jointed: a Body plus legs, head, tail, wings, each moving part with a `Joint` attachment. Pivot at the feet, front −Z; body and head collide. Asset IDs in `docs/voxel-models.md`. Placed by `WildlifeService`, animated by `WildlifeController` ([[Map and Terrain]]). |

## Trees

Three sets on one palette (four leaf greens, three bark browns): Basic (cube clusters), Bushy (rounded, bumpy) and Voxel (round). Trunks and branches are 1 voxel thick with a small root cross or one-step base, so they stay slim once scaled up to 30–80 studs.

> [!tip] Text filter
> Roblox's filter blanks asset descriptions containing "Bushy". Upload those trees with a "RoundTree_" display name; template names don't matter.
