---
type: system
status: built
version: v0.0
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Save System

One save per player, keyed by UserId, stored through **ProfileStore** ([[Decision - Use ProfileStore]]). ProfileStore handles locking (one server writes at a time), autosave and saving on shutdown, so we write none of those ourselves.

## Where saves live

| Where | Store |
| --- | --- |
| Studio | `…_Studio` (testing never touches real saves) |
| Live, v0.1–v0.3 | `DataCenter_test` |
| Live, v0.4+ | `DataCenter_live`, frozen: renaming it wipes everyone |

Switching stores at v0.4 is the tester wipe: [[Decision - Wipe tester saves at v0.4]].

## What's in a save

| Field | Holds | From |
| --- | --- | --- |
| `version` | Save layout version | v0.0 |
| `cash` | Current money | v0.0 |
| `lifetimeEarned` | All-time earnings, never reset | v0.0 |
| `lastSeen` | Last time online, for [[Offline Earnings]] | v0.0 |
| `items` | How many of each item owned, placed or not | v0.0 |
| `placements` | What sits in each slot, and which servers are in each rack | v0.0 |
| `clearedTiles` | Forest tiles cleared | v0.3 |
| `wood` | Unsold wood | v0.3 |
| `tool` | Best axe | v0.3 |
| `tutorialDone` | Tutorial steps seen | v0.4 |
| `settings` | `{ animals, ambience, effects }` volumes, 0–1; Reconcile gives older saves full volume, so no version bump ([[Settings and Sound]]) | v0.4 |
| `building` | The floor tier, and each storey's floors, walls, wall facings, edge pieces and roofs ([[Building#Save]]) | v0.5 |

Only facts the player earned are saved. Income, power and heat are recalculated from config, so a balance change reaches everyone at once.

Both `items` and `placements` are kept: [[Decision - Keep items and placements]]. The difference between them is the [[Server Inventory]].

## Load order (every join)

1. Start the ProfileStore session (locks the save). If it fails, kick with "Couldn't load your data, please rejoin." In Studio, play on with unsaved data.
2. Check the save's `version`; if newer than this server's code, end the session without changing the save and kick with "The game is updating, please rejoin."
3. Run upgrade steps from the save's version up to the current one.
4. `Reconcile`: add missing fields with defaults.
5. A new player (`lastSeen` is 0) gets the starting items, once.
6. Repair: if `items` and `placements` disagree, counts win; extra placed servers are removed, missing ones are simply in the inventory. It also takes off what no longer fits, such as extra coolers.
7. Pay [[Offline Earnings]].
8. Build the plot.

## Upgrade steps so far

| To | Does |
| --- | --- |
| 2 | Plots grew from 11 × 11 to 15 × 15: every tile key in `clearedTiles` and `placements` moves two tiles in on each axis, so old bases stay centred ([[Decision - 15 x 15 plots and save version 2]]) |
| 3 | Building: floors every tile under a placed rack, and starts the floor tier at the highest one any owned rack needs, so no old rack stops working ([[Building]]) |

`Config.SaveVersion` is **3**. The next layout change is `to = 4`.

## After launch (v0.4+)

- Layout changes ship as new, numbered upgrade steps. A shipped step is never edited.
- Each shipped save version should get a stored example save (`src/Server/Fixtures`) that the self-checks upgrade on every Studio run. Only `save_v1` exists so far; versions 2 and 3 are covered by their own self-checks.
- Rolling back across a layout change needs a hotfix: older code refuses newer saves.

> [!success] Review items, all done
> The version is checked after locking (C6), starting items are given once (C9), `lastSeen` is written every second (C10), and `expansions` is gone (C5). See [[Design Review]].
