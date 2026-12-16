---
type: review
status: open
updated: 2026-12-16
blockers: 3
majors: 26
nits: 9
tags:
  - build-a-data-center
  - review
---

# Design Review

Full EGM review (stages 5–9) of the design doc, consolidated on 2026-12-16. Full text: [consolidated_review_report.md](file:///C:/Users/Dee/BuildADataCentre/consolidated_review_report.md).

**Verdict: not ready to implement.** The game design holds up; the implementation plan leaves too many decisions to the builder.

## Blockers

- [ ] **C1** Self-checks have nothing to call → add a data-only module ([[Logging and Self-checks]])
- [ ] **C2** Client can't find tutorial text, arrow targets or the stand → move step table to shared config, server sends target positions, streaming off ([[Tutorial]])
- [ ] **C3** No spawn point or plot coordinates ([[Plots and Slots]])

## Majors: save layout decisions

- [x] **C4** Save only counts → **rejected**; both records kept, with an inventory ([[Decision - Keep items and placements]], [[Decision - Server inventory and manual placing]])
- [ ] **C5** Drop the v0.1–v0.2 floor-space expansion system ([[Plots and Slots]]) ← **next decision**

## Majors: correctness

- [ ] **C6** Check save version after locking ([[Save System]])
- [ ] **C7** Define DataService contract and join/leave edge cases
- [ ] **C8** Restate the "second session" test to match ProfileStore
- [ ] **C9** Give starting items once instead of keeping zero counts
- [ ] **C10** Write `lastSeen` every second ([[Offline Earnings]])
- [ ] **C11** Heat already cuts income in v0.1 ([[v0.2 Power and Heat]])
- [ ] **C12** Tutorial order doesn't match the starting numbers ([[Tutorial]])
- [ ] **C13** Define slot-key sort order
- [ ] **C14** Rules for buying tools
- [ ] **C15** Chopping: effects every hit, one cooldown owner ([[Forest and Wood]])
- [ ] **C16** Remove circular requires; define service interface
- [ ] **C17** Repeatable forest generation
- [ ] **C18** Settle the part budget
- [ ] **C19** Remove empty folder mappings ([[Repo and Tooling]])
- [ ] **C20** Pin ProfileStore; make the API check a real step
- [ ] **C21** Debug commands Studio-only ([[Remotes and Security]])
- [ ] **C22** Trim analytics

## Majors: plan and document

- [ ] **C23** Per-version build checklists
- [ ] **C24** Runnable verification with pass conditions
- [ ] **C25** Add a Risks section
- [ ] **C26** Fix alternatives' rejection reasons (F done)
- [ ] **C27** Fix version-scope claims and components diagram
- [ ] **C28** "game server" vs "server" (the item)
- [ ] **C29** Don't delete `concepts_brief.md`; move it to `docs/designs/`

## Rejected or deferred

- Saved `minReader` number: deferred
- Gameplay signals between services: rejected
- Blocking sale of starting items: rejected
- "Upgrade rack in place" action: deferred, now mostly unnecessary thanks to the inventory

## Order of work

1. Decide C5
2. Blockers C1–C3
3. Save/session C6–C10
4. Gameplay C11–C18
5. Setup C19–C22
6. Doc C23–C29, then nits
