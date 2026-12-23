---
type: decision
status: decided
decided: 2026-12-15
stage: brainstorm
affects:
  - "[[Forest and Wood]]"
  - "[[Plots and Slots]]"
updated: 2026-12-24
tags:
  - build-a-data-center
  - decision
---

# Decision: accept the eight open-decision defaults

The original design doc left eight decisions open, each with a recommended default. All defaults were accepted:

| Decision | Choice |
| --- | --- |
| Shared zone layout | Fixed plots that border each other in one forest |
| Chopping others' trees | Own plot only |
| How chopping works | Click-to-swing axe; the server picks the nearest tree on your own plot |
| Wood use | Kept, sold at a stand ([[Decision - Sell wood at a stand]]) |
| Trees regrow | No, until prestige |
| Server size | 6 players (now 8: [[Decision - Eight large forest plots]]) |
| Prestige threshold | $1M × 3^prestige |
| Monetisation | Game passes only, at v1.0 |

Also no test framework (self-checks in Studio first) and no frameworks besides ProfileStore (no Knit, Fusion, React).
