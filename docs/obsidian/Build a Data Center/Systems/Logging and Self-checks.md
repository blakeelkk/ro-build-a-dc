---
type: system
status: designed
version: v0.0
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Logging and Self-checks

## Logging

- Lines look like `[DC][Data] load failed user=123 version=1 err=...`.
- Warnings: load failures, session lock taken over, upgrade steps run, repairs, handler errors, Studio mock-store fallback.
- Refusal counts per reason printed once a minute (spam can't flood the log).
- Live logs come from the Creator Dashboard; no outside service.
- Analytics (v0.4): tutorial funnel; economy events (to be trimmed, C22).

## Self-checks

Run on every Studio playtest, before anything is tested by hand. No test framework ([[Decision - Accept the eight open-decision defaults]]). They cover:

- config, `ComputeStats`, the 20% efficiency floor
- offline earnings with 0 s, −100 s, 3 h and 3-day gaps
- buy/sell with forged arguments
- inventory: buying, placing, taking out, match bonus, selling a rack
- the repair rule
- (v0.4) every save upgrade step against stored example saves

Output must show `[DC][SelfChecks] all passed`.

> [!danger] Blocker C1
> The buy/sell functions need a live player, so the self-checks have nothing they can call. Fix: a data-only module (e.g. `Inventory.luau`) whose functions take a save table. See [[Design Review]].
