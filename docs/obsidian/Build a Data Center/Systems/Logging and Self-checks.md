---
type: system
status: built
version: v0.0
updated: 2026-12-24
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
- **Analytics** (`src/Server/Analytics.luau`): the tutorial funnel, and cash earned and spent. Server income is sent as one event a minute, not one a second (C22). Events only send from a published place.

## Self-checks

Run on every Studio playtest, before anything is tested by hand. No test framework ([[Decision - Accept the eight open-decision defaults]]). They're in `src/Server/SelfChecks.luau`, use made-up save data and never touch the DataStore. They cover:

- config, `ComputeStats`, the 20% efficiency floor
- offline earnings with 0 s, −100 s, 3 h and 3-day gaps
- the shop with forged arguments, and the rate limit
- racks, servers, coolers and generators: placing, taking out, limits, match bonus, selling
- the repair rule
- every save upgrade step, and the stored example saves
- the forest: tiles, trees, axes, wood, and the room between trunks
- the map: plots and paths flat, river under the bridges, the one-way loop
- animals on dry land, owls only at night
- [[Building]]: the rules, refusals, roof support, and that only changed pieces are redrawn
- milestones, the top earner's plinth, and the settings' volumes

Output must show `[DC][SelfChecks] all passed`.

The first failure stops the server, with the check's name in Output. Until it's fixed no UI loads.

> [!tip] Adding a rule
> Put the rule in `src/Server/Inventory.luau` or `src/Server/Construction.luau`, whose functions take a plain save table and need no player, then add a check for it. That split is what settled blocker C1.
