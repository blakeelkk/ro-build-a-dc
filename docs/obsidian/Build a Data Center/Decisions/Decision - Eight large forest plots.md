---
type: decision
status: decided
decided: 2026-12-18
stage: build
affects:
  - "[[Plots and Slots]]"
  - "[[Forest and Wood]]"
updated: 2026-12-24
tags:
  - build-a-data-center
  - decision
---

# Decision: eight large, walk-through forest plots

Servers hold **8 players**, each with an **11 × 11-tile plot** (132 studs), up from 6 plots of 7 × 7. Every player should have a large, dense forest of their own.

- The forest should feel real: tall trees, players walk through leaves and branches, and only trunks block them.
- Trunks keep 2 studs of floor between their roots so the forest floor doesn't turn into a wall of bark.
- Cost: about 270 trees per plot, about 2,200 per full server. Streaming is on, so each player loads what's near them. Test with several players before publishing.
- Plots have since grown to 15 × 15: [[Decision - 15 x 15 plots and save version 2]].
- The save layout didn't change (tile keys are still `"x,y"`), so `SaveVersion` stays 1. Old saves' racks now sit off-centre.
