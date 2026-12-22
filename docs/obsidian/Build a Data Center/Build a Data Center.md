---
type: hub
status: built, v0.4 not published
updated: 2026-12-21
tags:
  - build-a-data-center
aliases:
  - BADC
---

# Build a Data Center

A Roblox tycoon. You spawn on a forest plot in a river valley, chop trees and sell the wood, buy racks and fill them with servers that earn money every second, then spend that money on generators and cooling so you can add more. Chopping also clears floor space for more racks.

> [!info] Source of truth
> The repo is the source of truth; this vault is a map of it, last updated 2026-12-21. If the two disagree, the repo wins. Paths are from the repo root.
> - Design doc: `docs/designs/build-a-data-center-v0.4.md`
> - Original game design doc: `docs/Build a Data Center Game Design Doc.pdf`
> - Review: `consolidated_review_report.md`
> - Latest handover for a new teammate (or their Claude): `docs/handovers/` (newest file)

Visual map: [[Build a Data Center Map.canvas|Build a Data Center Map]] · Tables: ![[BuildADataCentre.base#Everything]]

## The gameplay loop

```mermaid
graph LR
    A[Chop trees] --> B[Sell wood at stand]
    B --> C[Buy rack]
    C --> D[Buy server]
    D --> E[Place server from inventory]
    E --> F[Earn $/s]
    F --> C
    F --> G[Power runs out: buy generators]
    F --> H[Heat rises: buy cooling]
    A --> I[Cleared tile = room for another rack]
```

## Versions (rollout)

| Version | Adds | Players |
| --- | --- | --- |
| [[v0.0 Foundations]] | Setup, saving, plots, request checks, logging, self-checks | Nobody |
| [[v0.1 Core Loop]] | Racks + servers, $/s, inventory, offline earnings | Private testers |
| [[v0.2 Power and Heat]] | Generators, cooling, overheat slowdown, selling | Private testers |
| [[v0.3 Forest]] | Tiles, trees, chopping, axes, wood stand, $0 start | Private testers |
| [[v0.4 Tutorial and Shared Zone]] | Tutorial, 8-player server, leaderboard | **Public** (built, not published yet) |

v0.0–v0.4 are built and merged into `dev`. So are manual rack placement, voxel models for racks, servers, coolers and trees, coolers fitted onto racks, a day and night cycle, and the river valley map. v0.5–v1.0 (leaks, prestige, skill tree, polish) are out of scope for now.

## Systems

- [[Save System]]
- [[Racks and Servers]] and [[Server Inventory]]
- [[Economy]] and [[Offline Earnings]]
- [[Forest and Wood]]
- [[Plots and Slots]]
- [[Map and Terrain]]: the river valley, bridges, one-way speed lanes, hills, waterfall, lake and wildlife
- [[Lighting and Sky]]
- [[Settings and Sound]]: the gear by the chat button, volume sliders, forest ambience and animal calls
- [[Building]]: floors, walls and roofs in three tiers (Wood, Stone, Industrial), the rack gates and the Build panel (v0.5)
- [[Tutorial]]
- [[Remotes and Security]]
- [[Logging and Self-checks]]
- [[UI and Style]]: one style for every screen, the shared `UIKit` and `Theme` modules, the hotbar and HUD, phone layouts, and the icons and sprites (v0.5). The full spec is the [UI style guide](../../ui-style-guide.md)

## Decisions and review

- All decisions: ![[BuildADataCentre.base#Decisions]]
- [[Design Review]]: 3 blockers, 26 majors, 9 nits; what's fixed and what's open
- [[Open Questions]]

## How we got here

- [[EGM Workflow]]: brainstorm → draft → review
- [[Repo and Tooling]]: Argon, Wally, ProfileStore, branches, Studio MCP
- [[Voxel Models]]: Blender → FBX → Roblox templates for racks, servers and trees
