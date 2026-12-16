---
type: decision
status: decided
decided: 2026-12-16
stage: built
affects:
  - "[[Racks and Servers]]"
  - "[[Server Inventory]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: racks have 4 bays of tier slots

Every rack has 4 bays side by side, each one slot per tier tall, so a tier-N rack has **4 × N slots**: Open Frame 4, Small 8, Standard 12, High-Density 16, Quantum 20. A tier-N server still fills N slots, and **no server spans two bays**, so each rack holds four servers of its own tier.

**Why:** the Quantum Rack should hold 20 Basic Servers or 4 Quantum Cores. Using the same rule for every tier keeps "four of your own tier" true for every rack.

**Rejected:**
- Only the Quantum Rack grows to 20; the others keep 1 slot per tier.
- One tall stack per rack: 20 slots in the Quantum Rack would make a Basic Server about 0.5 studs tall, and the meshes would need new shelves.

**Built:** `feat/rack-bays`, merged into `dev` on 2026-12-16. Old saves still load unchanged, because their servers all sit in bay 1. The same change sized the High-Density Rack's collider to its mesh (5.83 × 10 × 15.83).

Refines [[Decision - Separate tiered racks and servers]].
