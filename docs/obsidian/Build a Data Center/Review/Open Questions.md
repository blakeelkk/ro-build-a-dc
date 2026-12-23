---
type: review
status: open
updated: 2026-12-24
tags:
  - build-a-data-center
  - review
---

# Open Questions

## Needs your decision

- [x] **Floor-space expansions (C5):** dropped; forest tiles only, since v0.3.
- [ ] **Placeholder balance:** rack name "Open Frame Rack", rack costs, 1.5× match bonus ([[Decision - Fifth rack tier]], [[Decision - Tier match bonus]]).
- [x] **Selling a server** takes one from the inventory first. Sell now asks first, and warns when it would come out of a rack (2026-12-23).

## Needs checking against reality

- [x] ProfileStore's Wally name, version and function names: `lm-loleris/profilestore` 1.0.3 ([[Decision - Use ProfileStore]])
- [x] Whether ProfileStore can read a save without locking it: no longer needed, the version is checked after locking
- [x] Whether Argon fails when the project file names a `Packages` folder that doesn't exist yet: the project file no longer names one
- [ ] Tutorial step order with a real new player (C12, [[Tutorial]]). The heat step probably comes with the first server, and tells the player to buy cooling while the starting fan sits in their inventory.

## Map (2026-12-21)

- [ ] **Performance:** the terrain, about 10,000 forest parts on a full server and about 1,100 scenery trees. Check frame rate and memory on a phone ([[Map and Terrain]]).
- [ ] **Waterfall close up:** it uses Roblox's built-in smoke texture. A custom water texture would look sharper up close, but it means an upload (the owner's call).
- [x] **The hub:** a town square with a top earner's statue and a notice board (2026-12-24, [[Map and Terrain]]). Still open: a leaderboard across all servers.
- [x] **Speed paths:** bridges count, and the lanes run one way round a loop with moving arrows (2026-12-21). The boost is now 3.25×; still open: is that right?

## Wildlife and sound (2026-12-21)

- [ ] **Performance on a phone, again:** about 55 animated animals, 16 owls at night, and about 1,000 more arrow parts moving every frame ([[Map and Terrain]]).
- [ ] **The new UI on a real phone:** only Studio's simulator so far, at five sizes. Check taps, text size and that the hotbar (now with the tools in it) clears the thumbstick and the jump button ([[UI and Style]]).
- [ ] **An owl close up:** owl perches are checked by rays, but nobody has looked at one perched at night since the last fix. Check one in a playtest.
- [ ] **Sound mix:** the ambience levels (day 0.45, night 0.4) and the animal calls haven't been listened to ([[Settings and Sound]]).
- [ ] **Arrow tips:** with the arrows see-through, the square where the two arms cross looks a little brighter.

## Before publishing (2026-12-24)

- [ ] **Two or more real players** at once: building, the top earner's statue changing, and milestones showing for everyone.
- [ ] **A real floor upgrade** (Wood → Stone) on a fresh save, with its banner and the rich guy's hat tip.
- [ ] **The new prompt card** with a real rack: holding F to pick up, and a real wood sale at the new stand.
- [ ] **How the UI sounds sound**, next to the axe and the ambience ([[Settings and Sound]]).
- [ ] **The README's release checklist**, and v0.4's "done when" list ([[v0.4 Tutorial and Shared Zone]]).

## Ideas set aside

- **Server-wide events** (a thunderstorm, a heatwave, a meteor shower). The first step would be looks only, with no effect on earnings. The owner will say when.

## Watch in playtests

- Rack and server balance: all starting values are guesses.
- Does placing every server by hand feel like a chore?
