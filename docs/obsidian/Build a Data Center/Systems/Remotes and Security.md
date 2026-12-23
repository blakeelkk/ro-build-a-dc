---
type: system
status: built
version: v0.0
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Remotes and Security

**The server owns every number.** Every request is checked on the server for type, cost, distance, plot ownership and rate. A forged request changes nothing, and refusals are counted in the log.

| Remote | Kind | Direction | Arguments | Limit |
| --- | --- | --- | --- | --- |
| `StateUpdate` | RemoteEvent | server → client | state table | — |
| `ShopRequest` | RemoteFunction | client → server | `action, itemId, a, b`; see below | 10/s |
| `TutorialStep` | RemoteEvent | server → client | `{ id, target, text }` | — |
| `TutorialSkip` | RemoteFunction | client → server | none | 2/s |
| `BuildingTierUp` | RemoteEvent | server → client | new tier, banner text ([[Building]]) | — |
| `Milestone` | RemoteEvent | server → every client | user id, display name, what they did ([[Map and Terrain#The skyline]]) | — |
| `SaveSettings` | RemoteFunction | client → server | animals, ambience and effects volumes; each must be a real number, clamped to 0–1, else refused | 4/s |

## `ShopRequest` actions

| Action | Arguments | You must be |
| --- | --- | --- |
| `buy`, `sell` | item id | anywhere |
| `placeRack` | rack id, tile, facing 0–3 | on your own plot |
| `place` | server id, rack's tile, start slot | within `Config.RackRange` (12 studs) of the rack |
| `unplace` | rack's tile, start slot | near the rack |
| `fitCooler` | cooler id, rack's tile | near the rack |
| `removeCooler` | rack's tile, cooler's number | near the rack |
| `floor`, `removeFloor` | tile | on your own plot |
| `upgradeFloors` | none | on your own plot |
| `placeWall` | wall id, edge, facing | on your own plot |
| `placeRoof` | roof id, tile, `{ height, facing }` | on your own plot |
| `placeEdge` | gable or eave id, edge | on your own plot |
| `pickUpPiece` | `"wall"`, `"roof"` or `"edge"`, its key | on your own plot |

Three things need no remote, because Roblox already tells the server: chopping (the axe's `Activated`), selling wood, and picking up a rack (both `ProximityPrompt`s). The server checks the owner itself.

## Rules

- Every handler runs in `pcall`; errors are logged and the request refused.
- ProfileStore lives in `ServerPackages`, so clients never receive it.

> [!info] Debug commands are Studio-only (C21)
> `/givecash n`, `/resetplot`, `/away hours`, `/loadsave name`, `/skiptutorial`, `/plot n` and `/milestone` (`DebugService`). They change the save you're playing on, so be careful with `/resetplot` and `/loadsave`. The README says what each does.

Related: [[Logging and Self-checks]], [[Server Inventory]]
