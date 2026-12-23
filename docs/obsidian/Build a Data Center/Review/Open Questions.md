---
type: review
status: open
updated: 2026-12-22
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

## Map (2026-12-21)

- [ ] **Performance:** the terrain, about 10,000 forest parts on a full server and about 1,100 scenery trees. Check frame rate and memory on a phone ([[Map and Terrain]]).
- [ ] **Waterfall close up:** it uses Roblox's built-in smoke texture. A custom water texture would look sharper up close, but it means an upload (the owner's call).
- [x] **The hub:** a town square with a top earner's statue and a notice board (2026-12-24, [[Map and Terrain]]). Still open: a leaderboard across all servers.
- [x] **Speed paths:** bridges count, and the lanes run one way round a loop with moving arrows (2026-12-21). Still open: is 2.5× right?

## Wildlife and sound (2026-12-21)

- [ ] **Performance on a phone, again:** about 55 animated animals, 16 owls at night, and about 1,000 more arrow parts moving every frame ([[Map and Terrain]]).
- [ ] **The new UI on a real phone:** only Studio's simulator so far, at five sizes. Check taps, text size and that the hotbar (now with the tools in it) clears the thumbstick and the jump button ([[UI and Style]]).
- [ ] **An owl close up:** owl perches are checked by rays, but nobody has looked at one perched at night since the last fix. Check one in a playtest.
- [ ] **Sound mix:** the ambience levels (day 0.45, night 0.4) and the animal calls haven't been listened to ([[Settings and Sound]]).
- [ ] **Arrow tips:** with the arrows see-through, the square where the two arms cross looks a little brighter.

## Watch in playtests

- Rack and server balance: all starting values are guesses.
- Does placing every server by hand feel like a chore?
