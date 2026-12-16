---
type: system
status: designed
version: v0.1
updated: 2026-12-16
tags:
  - build-a-data-center
  - system
---

# Racks and Servers

The original design doc's five "racks" became **servers**. **Racks** are a new item that take a floor slot and hold servers ([[Decision - Separate tiered racks and servers]]).

## Racks

| Rack | Tier | Cost ($) | Server spaces |
| --- | --- | --- | --- |
| Open Frame Rack | 1 | 10 | 2 |
| Small Rack | 2 | 100 | 3 |
| Standard Rack | 3 | 1,000 | 4 |
| High-Density Rack | 4 | 12,000 | 6 |
| Quantum Rack | 5 | 150,000 | 8 |

Open Frame Rack was added so each server tier has a matching rack ([[Decision - Fifth rack tier]]). Names and costs are starting values.

## Servers

| Server | Tier | Cost ($) | Income ($/s) | Power | Heat |
| --- | --- | --- | --- | --- | --- |
| Basic Server | 1 | 25 | 1 | 1 | 1 |
| Blade Server | 2 | 250 | 8 | 5 | 6 |
| GPU Cluster | 3 | 2,500 | 60 | 30 | 40 |
| AI Supercomputer | 4 | 30,000 | 500 | 200 | 260 |
| Quantum Core | 5 | 400,000 | 5,000 | 1,500 | 1,800 |

Racks draw no power and make no heat.

## Tier match

Any server fits in any rack. A server in a rack of **its own tier** earns **1.5×** (`Config.MatchBonus`); anywhere else it earns its listed income. A tier 4 rack full of tier 1 servers earns less than one full of tier 4 servers, so players gain most by upgrading both together ([[Decision - Tier match bonus]]).

## Buying and selling

- **Buy a rack:** goes in the lowest free rack slot, empty.
- **Buy a server:** goes to the [[Server Inventory]]. Never placed automatically.
- **Place / take out:** see [[Server Inventory]].
- **Sell a server:** from the inventory first, otherwise from the highest-numbered rack.
- **Sell a rack:** 50% refund for the rack; its servers go to the inventory.

Related: [[Economy]], [[Plots and Slots]]
