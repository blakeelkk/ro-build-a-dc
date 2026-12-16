---
type: decision
status: decided
decided: 2026-12-15
stage: draft
affects:
  - "[[Racks and Servers]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: racks and servers are separate, tiered purchases

From v0.1. The original design doc's five "racks" become servers; racks are a new item that hold them. Both have tiers.

**Why:** separates floor space from earning units, so filling a slot is a choice and racks give an upgrade path.

**Rejected:**
- One-piece server racks, as in the original doc (Alternative S)
- One server per rack, or racks without tiers (Alternative T)

Refined on 2026-12-16 by [[Decision - Tier match bonus]], [[Decision - Fifth rack tier]] and [[Decision - Four bays per rack]].
