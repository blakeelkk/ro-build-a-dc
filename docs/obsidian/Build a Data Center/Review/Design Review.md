---
type: review
status: mostly done
updated: 2026-12-24
blockers: 3
majors: 26
nits: 9
tags:
  - build-a-data-center
  - review
---

# Design Review

Full EGM review (stages 5–9) of the design doc, consolidated on 2026-12-16. Full text: `consolidated_review_report.md` (repo root).

**Verdict then: not ready to implement.** The game has since been built, so the list below was checked against the code on 2026-12-24. A tick means the code does it. What's left is about the design document, not the game.

## Blockers

- [x] **C1** Self-checks have nothing to call → `Inventory.luau` and `Construction.luau` work on plain save tables ([[Logging and Self-checks]])
- [x] **C2** Client can't find tutorial text, arrow targets or the stand → the server sends each step's text and target, and the client finds it ([[Tutorial]])
- [x] **C3** No spawn point or plot coordinates → `Config.PlotFrames`; players start on their own plot ([[Plots and Slots]])

## Majors: save layout decisions

- [x] **C4** Save only counts → **rejected**; both records kept, with an inventory ([[Decision - Keep items and placements]], [[Decision - Server inventory and manual placing]])
- [x] **C5** Drop the v0.1–v0.2 floor-space expansion system → gone; forest tiles since v0.3 ([[Plots and Slots]])

## Majors: correctness

- [x] **C6** Check save version after locking ([[Save System]])
- [x] **C7** Define DataService contract and join/leave edge cases
- [ ] **C8** Restate the "second session" test to match ProfileStore: the code handles it (the first server kicks the player), but it hasn't been tested live
- [x] **C9** Give starting items once instead of keeping zero counts
- [x] **C10** Write `lastSeen` every second ([[Offline Earnings]])
- [x] **C11** Heat already cuts income in v0.1 ([[v0.2 Power and Heat]])
- [ ] **C12** Tutorial order doesn't match the starting numbers: steps now fire on events, so any order works, but watch a new player ([[Tutorial]])
- [x] **C13** Define slot-key sort order → grid order (`Config.TileKeys`)
- [x] **C14** Rules for buying tools → only a better axe than yours; axes can't be sold
- [x] **C15** Chopping: effects every hit, one cooldown owner ([[Forest and Wood]])
- [x] **C16** Remove circular requires → `Main` passes the save to each service
- [x] **C17** Repeatable forest generation
- [ ] **C18** Settle the part budget: a building has one (1,200 parts), but the whole map hasn't been measured on a phone
- [x] **C19** Remove empty folder mappings ([[Repo and Tooling]])
- [x] **C20** Pin ProfileStore (1.0.3)
- [x] **C21** Debug commands Studio-only ([[Remotes and Security]])
- [x] **C22** Trim analytics → income is sent once a minute

## Majors: plan and document

These are about the v0.4 design document. They haven't been gone through again; the only ones known to be open are C25 (it has no Risks section) and C29.

- [ ] **C23** Per-version build checklists
- [ ] **C24** Runnable verification with pass conditions
- [ ] **C25** Add a Risks section
- [ ] **C26** Fix alternatives' rejection reasons (F done)
- [ ] **C27** Fix version-scope claims and components diagram
- [ ] **C28** "game server" vs "server" (the item)
- [ ] **C29** Don't delete `concepts_brief.md`; move it to `docs/designs/` (still in the repo root)

## Rejected or deferred

- Saved `minReader` number: deferred
- Gameplay signals between services: rejected
- Blocking sale of starting items: rejected
- "Upgrade rack in place" action: deferred, now mostly unnecessary thanks to the inventory

## What's left

1. Test C8, C12 and C18 before publishing ([[Open Questions]]).
2. Decide whether the design document is still worth fixing (C23–C29, and the nits).
