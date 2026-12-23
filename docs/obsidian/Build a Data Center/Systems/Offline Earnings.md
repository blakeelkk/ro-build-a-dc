---
type: system
status: built
version: v0.1
updated: 2026-12-24
tags:
  - build-a-data-center
  - system
---

# Offline Earnings

On join:

$$
\text{earned} = \min(\text{time away},\ 8\text{h}) \times \text{income} \times \text{efficiency} \times 20\%
$$

- `Config.OfflineRate = 0.2`, `Config.OfflineMaxHours = 8`.
- The plan is for skills to raise both later ([[Decision - Offline earnings 20 percent for 8 hours]]).
- A gold "Welcome back" popup on join shows how long you were away and counts up to what was earned; Collect closes it ([[UI and Style]]). A quick rejoin earns too little to show one.
- `income` is already slowed rack by rack for heat, so efficiency is only counted once ([[Economy]]).
- Uses `lastSeen` from the [[Save System]].

Example: $100/s income, away 3 hours → 10,800 s × 100 × 0.2 = **$216,000**.

`lastSeen` is written every second as well as on leaving, so a server crash doesn't leave it stale (review C10).
