---
type: system
status: designed
version: v0.0
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Plots and Slots

- 6 plots per server; a joining player gets the first free one, and it's freed on leave. If none is free: "This server is full." Max players is set to 6 in Studio.
- Generators: slots `p1`–`p12` along the walls. Cooling: `c1`–`c12`.
- **Rack slots:**
  - v0.1–v0.2: `r1`, `r2`, …; 8 slots, plus 8 per bought expansion (up to 3).
  - v0.3+: one per cleared forest tile, keyed `"x,y"` ([[Forest and Wood]]).
- Everything is built by code as placeholder parts, because anything hand-built in Studio is wiped by the next Argon sync ([[Repo and Tooling]]).

> [!danger] Blocker C3
> No spawn point, `CharacterAdded` handler or plot coordinates yet. See [[Design Review]].

> [!warning] Also open
> - **C5:** drop the bought-floor-space system and use tiles from v0.1.
> - **C13:** define the sort order of `"x,y"` keys (as text, `"10,1"` sorts before `"2,1"`).
> - **C18:** settle the part budget.
