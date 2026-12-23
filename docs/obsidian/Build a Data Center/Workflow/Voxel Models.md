---
type: workflow
status: active
updated: 2026-12-24
tags:
  - build-a-data-center
  - workflow
---

# Voxel Models

Racks, servers and trees are voxel models built by Python scripts in Blender, then imported into Studio as templates. Full how-to: `docs/voxel-models.md` in the repo.

## Pipeline

1. **Build:** `tools/blender/voxel.py` holds the helpers (`box`, `line`, `fill`, `finish`, `export_all`). Each model set has a script in `tools/blender/models/`: `racks.py`, `servers.py`, `trees.py`, `coolers.py`, `power.py`, `animals.py`. A model is a grid of voxels, each a palette key; one palette image (1 pixel per colour) means one material per model.
2. **Export:** `export_all` writes an `.fbx` and a palette `.png` per model to `assets/models/`. Roblox allows 20,000 triangles per mesh.
3. **Upload:** Open Cloud `POST /assets/v1/assets` (Studio MCP `open_cloud_invoke`, scopes `asset:read` and `asset:write`), then poll the operation for the asset ID. Uploads are permanent assets on the account.
4. **Template:** insert into `ServerStorage`, remove the `PackageLink`, stand it up (Blender is Z-up, Roblox is Y-up), square it to the axes, put the pivot at its base, and move it into the template folder.

## Template folders

| Folder | Holds | Notes |
| --- | --- | --- |
| `ServerStorage.RackModels` | 5 racks | `Slot<n>` attachments on each shelf top; `ServerSize` attribute. Copied to `ReplicatedStorage` at runtime so the placement preview can draw them. |
| `ServerStorage.ServerModels` | 5 servers | Stretched to fill a bay cell, one model per shelf. |
| `ServerStorage.PowerModels` | 4 generators | Pivot at the base, front −Z, box collision; `Glow` parts are Neon. Named by item id. |
| `ServerStorage.WoodStand` | the wood stand | One Model, not a folder: a studded market stall ([[Forest and Wood]]). |
| `ServerStorage.TreeModels` | 10 trees | Pivot at the trunk's foot. Meshes don't collide (`CanCollide` off, `CanQuery` on). |
| `ServerStorage.AnimalModels` | 10 animals | Moose, bear, deer, boar, wolf, owl, squirrel, fox, raccoon, rabbit. Jointed: a Body plus legs, head, tail, wings, each moving part with a `Joint` attachment. Pivot at the feet, front −Z; body and head collide. Asset IDs in `docs/voxel-models.md`. Placed by `WildlifeService`, animated by `WildlifeController` ([[Map and Terrain]]). |

## Trees

Three sets on one palette (four leaf greens, three bark browns): Basic (cube clusters), Bushy (rounded, bumpy) and Voxel (round). Trunks and branches are 1 voxel thick with a small root cross or one-step base, so they stay slim once scaled up to 30–80 studs.

> [!tip] Text filter
> Roblox's filter blanks asset descriptions containing "Bushy". Upload those trees with a "RoundTree_" display name; template names don't matter.
