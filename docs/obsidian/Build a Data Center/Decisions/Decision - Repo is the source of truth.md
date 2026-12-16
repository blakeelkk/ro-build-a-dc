---
type: decision
status: decided
decided: 2026-12-15
stage: brainstorm
affects:
  - "[[Repo and Tooling]]"
  - "[[Plots and Slots]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: the repo is the source of truth

All code lives in the repo's `src/` and is synced into Studio by Argon/Rojo. Nothing is written directly in Studio.

**Why:** a fresh clone must rebuild the whole game, and anything hand-built in Studio is wiped by the next sync.

**Consequence:** plots, trees, racks, axes and the wood stand are all built by code.

**Rejected:** writing scripts directly in Studio through MCP (Alternative A).
