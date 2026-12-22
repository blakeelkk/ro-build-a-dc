---
type: system
status: built
version: v0.1
updated: 2026-12-22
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
- Both get raised by skills in v0.7 ([[Decision - Offline earnings 20 percent for 8 hours]]).
- A gold "Welcome back" popup on join shows how long you were away and counts up to what was earned; Collect closes it ([[UI and Style]]). A quick rejoin earns too little to show one.
- Uses `lastSeen` from the [[Save System]].

Example: $100/s income, away 3 hours → 10,800 s × 100 × 0.2 = **$216,000**.

> [!warning] Review C10
> `lastSeen` is only written on leave, so a server crash leaves it stale. Fix: update it every second. See [[Design Review]].
