---
type: decision
status: decided
decided: 2026-12-16
stage: review
affects:
  - "[[Save System]]"
  - "[[Server Inventory]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: keep both `items` and `placements` in the save

The review (C4) suggested saving only counts and working out the layout on load. **Rejected by you.**

**Why it holds up now:** the player chooses which rack each server goes in, and the tier match bonus depends on that choice, so placements can't be worked out from counts. The gap between the two records *is* the [[Server Inventory]].

**Cost:** a repair step on load (counts win).
