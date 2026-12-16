---
type: decision
status: decided
decided: 2026-12-16
stage: review
affects:
  - "[[Racks and Servers]]"
  - "[[Economy]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: matching tiers earn a bonus

A server in a rack of its own tier earns **1.5×** (starting value). Mismatched servers earn their listed income.

> Your example: a t4 rack with lots of t1 servers is not efficient; a t4 rack with t4 servers is more efficient.

**Why:** pushes players to spread upgrades across racks and servers instead of upgrading only one.

**Chosen over:** a per-tier-gap penalty. Same incentive, framed as a reward.

**Replaces:** the earlier rule where each rack had a highest server tier it accepted.

> [!note] Fit since 2026-12-16
> Not every server fits every rack: a server needs slots in one bay, and a bay is as tall as the rack's tier, so a server only fits a rack of its tier or higher. See [[Decision - Four bays per rack]].
