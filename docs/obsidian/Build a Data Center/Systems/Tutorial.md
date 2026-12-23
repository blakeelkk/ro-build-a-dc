---
type: system
status: built
version: v0.4
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Tutorial

Follows the gameplay loop in the order the player meets it ([[Decision - Tutorial follows the gameplay loop]]). The server decides when each step fires; each step fires once and is saved in `tutorialDone`. Skip ends the whole tutorial.

Each step shows as a small steel "Next step" card above the hotbar with Skip tutorial and Got it (Got it hides the card but keeps pointing). A hotbar tile it points at gets a pulsing white outline; things in the world get a gold highlight and a bouncing arrow ([[UI and Style]]).

| # | Step | Fires when | Shows |
| --- | --- | --- | --- |
| 1 | `chop` | Joins with no racks, servers or wood | "Chop these trees to earn wood" + arrow to nearest tree |
| 2 | `sellWood` | First wood | "Sell your wood at the stand" + arrow to stand |
| 3 | `buyRack` | A wood sale with no rack owned | "Buy a rack to hold your servers" + Shop tile highlighted |
| 4 | `placeRack` | First rack bought, none placed | "Place your rack on cleared ground…" + Inventory tile highlighted |
| 5 | `buyServer` | Rack placed, no server | "Buy a server to start earning" + Shop tile highlighted |
| 6 | `placeServer` | Server bought, none placed | "Walk to your rack and open it…" + the rack highlighted |
| — | — | — | Player repeats chop → sell → buy → place |
| 7 | `power` | First placement refused for power | "Your servers need power…" + Shop tile highlighted |
| 8 | `heat` | Efficiency drops below 1 | "It's getting hot!…" + Shop tile highlighted |
| 9 | `expand` | A rack refused because of trees, or because the spot is taken | "Clear more forest to make room for racks" + arrow to a tree |

> [!question] The last three can come in any order (C12)
> Going by the numbers, not yet watched with a new player:
> - `heat` comes first, with the very first server: a rack with no cooler counts as overheating, and the starting Box Fan is still in the inventory. The step says to **buy** cooling, though the player already has a fan to fit.
> - The first rack holds four Basic Servers and the starting generator powers five, so a second rack (and `expand`) comes before `power`.
>
> See [[Open Questions]].

## Code

`src/Server/Services/TutorialService.luau` holds the steps, their text and targets (`STEPS`) and sends each one with `TutorialStep`; `EconomyService` and `ForestService` call `trigger`. `src/Client/TutorialController.luau` finds what to point at and draws the card. Skip goes through `TutorialSkip`. Each step is also logged as an onboarding funnel step ([[Logging and Self-checks]]). That settles blocker C2.
