---
type: decision
status: decided
decided: 2026-12-15
stage: brainstorm
affects:
  - "[[Save System]]"
updated: 2026-12-24
tags:
  - build-a-data-center
  - decision
---

# Decision: use ProfileStore for saving

**Why:** it already handles session locking, autosave and saving on shutdown. Writing our own autosave or shutdown save alongside it risks one overwriting the other.

**Rejected:** plain DataStoreService with our own locking, or DataStore2 (Alternative B).

> [!success] Checked
> The package is `lm-loleris/profilestore`, pinned to 1.0.3, and `DataService` runs on it.
