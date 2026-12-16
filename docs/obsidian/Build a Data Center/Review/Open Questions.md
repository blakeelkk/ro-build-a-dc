---
type: review
status: open
updated: 2026-12-16
tags:
  - build-a-data-center
  - review
---

# Open Questions

## Needs your decision

- [ ] **Floor-space expansions (C5):** drop bought floor space in v0.1–v0.2 and use forest tiles from the start?
- [ ] **Placeholder balance:** rack name "Open Frame Rack", rack costs, 1.5× match bonus ([[Decision - Fifth rack tier]], [[Decision - Tier match bonus]]).
- [ ] **Selling a server** takes one from the inventory first. Is that what you want?

## Needs checking against reality

- [ ] ProfileStore's Wally name, version and function names ([[Decision - Use ProfileStore]])
- [ ] Whether ProfileStore can read a save without locking it (`GetAsync`)
- [ ] Whether Argon fails when the project file names a `Packages` folder that doesn't exist yet
- [ ] Tutorial step order with the real starting numbers (C12, [[Tutorial]])

## Watch in playtests

- Rack and server balance: all starting values are guesses.
- Does placing every server by hand feel like a chore?
