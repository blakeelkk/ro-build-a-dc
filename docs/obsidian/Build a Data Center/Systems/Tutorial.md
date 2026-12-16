---
type: system
status: designed
version: v0.4
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Tutorial

Follows the gameplay loop in the order the player meets it ([[Decision - Tutorial follows the gameplay loop]]). The server decides when each step fires; each step fires once and is saved in `tutorialDone`. Skip ends the whole tutorial.

| # | Step | Fires when | Shows |
| --- | --- | --- | --- |
| 1 | `chop` | Joins with no racks, servers or wood | "Chop these trees to earn wood" + arrow to nearest tree |
| 2 | `sellWood` | First wood | "Sell your wood at the stand" + arrow to stand |
| 3 | `buyRack` | First wood sale, no rack | "Buy a rack to hold your servers" + Shop highlighted |
| 4 | `buyServer` | First rack, no server | "Buy a server to start earning" + Shop highlighted |
| 5 | `placeServer` | First server bought, none placed | "Place your server in your rack…" + Inventory highlighted |
| — | — | — | Player repeats chop → sell → buy → place |
| 6 | `power` | First placement refused for power | "Your servers need power" |
| 7 | `heat` | Efficiency drops below 1 | "It's getting hot! Heat slows your servers" |
| 8 | `expand` | First rack refused for no free slot | "Clear more forest to make room for racks" |

> [!bug] Order doesn't match the numbers (C12)
> The start rack holds 2 servers, so the 3rd server needs a new rack (and a cleared tile) long before power runs out. `expand` will usually fire before `power`. Needs re-checking against the new [[Server Inventory]] rules. See [[Design Review]].

> [!danger] Blocker C2
> The client can't currently find tutorial text, arrow targets or the stand. See [[Design Review]].
