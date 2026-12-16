---
type: decision
status: decided
decided: 2026-12-15
stage: brainstorm
affects:
  - "[[Save System]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: wipe tester saves at v0.4

v0.1–v0.3 save to `DataCenter_test`; v0.4 switches to `DataCenter_live`. Testers start fresh.

**Why:** the save layout can change freely during private tests with no upgrade code; upgrade steps start at the first public layout.

**Rejected:** converting old bought floor space into tiles at v0.3 (Alternative C).
