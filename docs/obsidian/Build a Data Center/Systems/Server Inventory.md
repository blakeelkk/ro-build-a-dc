---
type: system
status: built
version: v0.1
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Server Inventory

Owned servers that aren't in any rack.

**Inventory = `items` − what's in `placements`.** It isn't a separate saved field; it falls out of keeping both records ([[Decision - Keep items and placements]]).

## What goes in

- Every server you buy.
- Every server in a rack you sell.
- A server you take out of a rack.

## What it does

- Inventory servers earn nothing, draw no power and make no heat.
- You place them yourself: open a rack → pick a bay's Place button → pick a server from the list, which shows each one's icon. Each bay shows "N of M slots free" and its servers as small tier cards. Servers of the rack's tier are marked "+50%" on their card and "Match +50%" in the list.
- The blue Inventory panel shows waiting racks and servers as cards with their count; racks have Place, servers say "Open a rack to place" ([[UI and Style]]).
- A server needs enough free slots below the one you pick, all in the same bay ([[Racks and Servers#Bays and slots]]).
- Refusals: "None in inventory", "Doesn't fit there", "No rack there", "Not enough power" (v0.2).

## Why

[[Decision - Server inventory and manual placing]]: the player chooses which rack each server goes in, which is what makes the [[Racks and Servers#Tier match|tier match bonus]] a real choice.

## Code

- The rules are in `src/Server/Inventory.luau`: `placeServer`, `unplaceServer` and `unplaced(data)`, which works out the inventory.
- The client asks with `ShopRequest`'s `place` and `unplace`, standing near the rack ([[Remotes and Security]]).
- `StateUpdate` carries the inventory and each rack's servers.
- Racks, coolers, walls and roof pieces waiting to be placed are counted the same way.
