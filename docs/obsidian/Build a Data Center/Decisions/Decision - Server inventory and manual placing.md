---
type: decision
status: decided
decided: 2026-12-16
stage: review
affects:
  - "[[Server Inventory]]"
  - "[[Racks and Servers]]"
  - "[[Tutorial]]"
updated: 2026-12-16
tags:
  - build-a-data-center
  - decision
---

# Decision: servers go to an inventory; the player places them

- Selling a rack puts its servers in your inventory, not auto-placed elsewhere.
- Buying a server puts it in your inventory too.
- You place servers into racks yourself.

**Why:** consistent rule, and it makes the [[Decision - Tier match bonus|tier match]] a choice. Also means upgrading a rack no longer costs the servers inside it.

**Rejected:** racks that refuse higher-tier servers, with automatic placement (Alternative V).

**Cost:** an extra step per purchase, a new `place`/`unplace` request, an Inventory panel, and a `placeServer` tutorial step.
