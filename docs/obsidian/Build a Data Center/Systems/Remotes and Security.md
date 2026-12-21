---
type: system
status: built
version: v0.0
updated: 2026-12-21
tags:
  - build-a-data-center
  - system
---

# Remotes and Security

**The server owns every number.** Every request is checked on the server for type, cost, distance, plot ownership and rate. A forged request changes nothing and is logged.

| Remote | Kind | Direction | Arguments | Limit |
| --- | --- | --- | --- | --- |
| `StateUpdate` | RemoteEvent | server → client | state table | — |
| `ShopRequest` | RemoteFunction | client → server | `buy`, `sell`, `place`, `unplace`, `buyExpansion` (v0.1–0.2), `sellWood` (v0.3); `itemId`, `slot`, `index` | 10/s |
| `ChopRequest` | RemoteEvent | client → server | none | axe cooldown |
| `TutorialStep` | RemoteEvent | both | step id / `"skip"` | 2/s |
| `SaveSettings` | RemoteFunction | client → server | animals and ambience volumes; each must be a real number, clamped to 0–1, else refused | 4/s |

- Every handler runs in `pcall`; errors are logged and the request refused.
- ProfileStore lives in `ServerPackages`, so clients never receive it.

> [!warning] Debug commands (C21)
> `/givecash`, `/loadsave`, `/resetplot`, `/skiptutorial`. The doc states three different permission rules; the review recommends **Studio-only** through v0.4. See [[Design Review]].

Related: [[Logging and Self-checks]], [[Server Inventory]]
