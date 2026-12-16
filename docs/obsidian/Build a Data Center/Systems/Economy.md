---
type: system
status: designed
version: v0.1
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Economy

## Stats

`ComputeStats(items, placements)` works out income, power used/available, heat, cooling and efficiency. **Only placed items count**; each placed server's income includes the tier match bonus ([[Racks and Servers]]).

## Efficiency (v0.2)

- 1 when heat ≤ cooling.
- Otherwise cooling ÷ heat, never below 20% (`Config.MinEfficiency`).

## Every second

`cash += income × efficiency`, the same goes into `lifetimeEarned`, then `StateUpdate` goes to the player.

## Money in

- Placed servers
- [[Offline Earnings]]
- Selling wood at the stand ([[Forest and Wood]])
- Selling items: 50% refund

## Money out

Racks, servers, generators, cooling, axes.

## Starting state

| Version | Cash | Items | Room |
| --- | --- | --- | --- |
| v0.1–v0.2 | $40 | Diesel Generator, Box Fan | 8 rack slots + bought floor space |
| v0.3+ | $0 | Diesel Generator, Box Fan, Hand Axe | 1 cleared tile |

## Leaderboard

Cash during v0.1–v0.3, then lifetime earnings from v0.4 ([[Decision - Lifetime earnings leaderboard]]).
