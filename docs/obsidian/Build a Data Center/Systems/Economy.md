---
type: system
status: built
version: v0.1
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Economy

## Stats

`Config.ComputeStats(placements)` works out income, power used and available, heat, cooling and efficiency, for each rack and for the whole plot. **Only placed items count**; each placed server's income includes the tier match bonus ([[Racks and Servers]]).

## Efficiency (v0.2)

Worked out **per rack**, from its own servers' heat and its own coolers ([[Racks and Servers#Cooling on racks]]):

- 1 when heat ≤ cooling.
- Otherwise cooling ÷ heat, never below 20% (`Config.MinEfficiency`).
- The plot's efficiency, shown on the HUD, is what it earns ÷ what it would earn with every rack cool.

## Every second

`cash += income` (already slowed rack by rack), the same goes into `lifetimeEarned`, then `StateUpdate` goes to the player.

## Money in

- Placed servers
- [[Offline Earnings]]
- Selling wood at the stand ([[Forest and Wood]])
- Selling items: 50% refund (`Config.SellRefund`); axes can't be sold

## Money out

Racks, servers, generators, cooling, axes, floors, floor upgrades, walls and roofing ([[Building]]). Wood-tier building pieces cost wood instead of cash.

## Generators

| Generator | Cost | Power |
| --- | --- | --- |
| Diesel Generator | $20 | 5 |
| Solar Array | $400 | 40 |
| Gas Turbine | $5,000 | 400 |
| Mini Reactor | $80,000 | 5,000 |

Up to 12 in all (`Config.MaxPerSupportCategory`). One can't be sold while the servers need its power. Racks, servers and coolers are in [[Racks and Servers]], axes in [[Forest and Wood]].

## Starting state

| Version | Cash | Items | Room |
| --- | --- | --- | --- |
| v0.1–v0.2 | $40 | Diesel Generator, Box Fan | 8 rack slots + bought floor space |
| v0.3+ | $0 | Diesel Generator, Box Fan, Hand Axe | 1 cleared tile |

## Leaderboard

Cash during v0.1–v0.3, then lifetime earnings from v0.4 ([[Decision - Lifetime earnings leaderboard]]).
