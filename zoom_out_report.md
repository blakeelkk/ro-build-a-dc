# Goldfish Review Report: Stage 5, Initial Zoom Out Review

**Target:** `C:\Users\Dee\BuildADataCentre\docs\designs\build-a-data-center-v0.4.md` (full file)
**Mode:** REVIEW

## Reviewer Status

| Reviewer | Status |
| --- | --- |
| `egm-zoom-out` | completed |
| `egm-inventive-catalyst` | completed |

**Severity breakdown (after removing duplicates):** 0 Blocker, 6 Major, 6 Nit.

The zoom-out reviewer found that the document passes Context Sufficiency. Its goal, its motivation and its root problems (save safety, keeping the repo as the only source, and supporting several plots from the start) are clear and pitched at the right level. The repo holds only template files, so no existing code could replace the proposed modules.

The inventive catalyst found four false compromises, so the line "No false compromise detected" does not apply to this review.

Both reviewers agreed on two issues, and each was merged into one finding below: the version check before the lock (finding 3) and saving both counts and placements (finding 1).

---

## Prioritized Findings (Blockers -> Major -> Nits)

### 1. Two saved records of owned items, plus repair code to keep them in step - Severity: Major
* **Reviewer Lens:** `egm-inventive-catalyst` (Major), `egm-zoom-out` (Nit). Merged.
* **Affected Scope:** "Saved data" (`placements`, "Repair rule for `items` and `placements`"), and Alternative F: "Rejected by author: both records are kept, with counts winning when they disagree and a repair step on load."
* **Discrepancy Description:** The save stores both `items` (counts) and `placements`. Because they can disagree, the plan needs a two-branch repair step on load. It also accepts a bad state in which an item "stays counted (still earns) but isn't shown". The stated reason for rejecting a single record is that positions might be chosen by players later. In this design, however, players never choose a position:
  * Racks, generators and cooling go to "the lowest free slots".
  * Servers go to "the lowest-numbered rack that has a free space".

  So one record can always be worked out from the other. The `placements` layout also becomes frozen at v0.4.
* **Rationale & Recommendation:** The concepts brief (item 10) asked for one source of truth. The reviewers suggest different ways to get there:
  * **Inventive catalyst (preferred):** Save only `items`. Write one pure PlotService function that works out the layout from `items`, `clearedTiles` and config. Call it on load and after every add or remove. The repair rule and its self-checks are then removed. If players are ever allowed to choose positions, add `placements` back through an upgrade step.
  * **Zoom-out:** Work out rack and server counts from `placements` instead.

  At minimum, Alternative F needs a real reason for keeping both records. Its current text only restates the choice.

  There are costs. Selling an item in the middle of a row shifts the later items to new slots, so parts move on screen. The function must also give the same layout every time, which means keeping the slot order fixed.

### 2. Rack upgrades are a dead end, and the frozen save layout makes that permanent - Severity: Major
* **Reviewer Lens:** `egm-inventive-catalyst`
* **Affected Scope:** Open Questions, "Upgrading a rack" ("no way to move servers into it except selling them (50% back)"); "Racks and servers"; `addServer` (file entry), which appends to a rack's `servers` list.
* **Discrepancy Description:** Because the save records which servers sit in which rack (`servers = { ... }` inside `placements`), buying a better rack means selling servers at a 50% loss. That nested list is frozen at v0.4, so the limit cannot easily be removed later.
* **Rationale & Recommendation:** This builds on finding 1. Re-pack the servers automatically after every change:
  1. Sort racks by `maxTier`, highest first.
  2. Sort servers by tier, highest first.
  3. Fill the racks in that order.

  This always finds an arrangement if a valid one exists. With it, a better rack is used straight away. Nothing has to be sold, and the save no longer needs to record which server is in which rack. The two refusals "No rack space" and "Needs a better rack" become one check: does the re-pack still fit with the new server added?

  There are costs. Server panels may jump between racks on screen. The packing function needs a self-check. Selling a rack needs a rule for which servers are sold with it.

### 3. The version check reads the save before locking it, which is redundant and leaves a gap - Severity: Major
* **Reviewer Lens:** `egm-zoom-out`, `egm-inventive-catalyst`. Merged; both rated it Major.
* **Affected Scope:** "Load order" step 1: "Read the player's save without locking it, and check `version`." Also the Open Question "Reading a save without locking it" (`ProfileStore:GetAsync`).
* **Discrepancy Description:** Another server can upgrade the save in the time between the unlocked read and `StartSessionAsync`, and the version is not checked again after that. An old server can then lock a newer save and run its upgrade steps and `Reconcile` on it, which is the exact case CUJ 5 is meant to prevent. The check also costs an extra DataStore read on every join, and it relies on a `GetAsync` API that nobody has confirmed exists.
* **Rationale & Recommendation:** Remove the pre-lock read. Start the session, then check `version` before any upgrade step, `Reconcile` or other change. If the save is too new, kick the player and end the session without changing the data.

  Task 0.0-T2 must confirm how ProfileStore ends a session. Either it can end one without saving, or writing back data that has not changed is harmless. If neither holds, add a guard, such as a flag that turns saving off for that profile. Add a self-check or assert that the data is untouched before the version check runs.

### 4. "Older code refuses newer saves" kicks players and blocks rollback, even for changes that only add keys - Severity: Major
* **Reviewer Lens:** `egm-inventive-catalyst`
* **Affected Scope:** "Load order" step 1, CUJ 5, and NFR "Rollout and rollback": "a rollback that crosses a save-layout change needs a hotfix ... players would be kicked until the fix ships."
* **Discrepancy Description:** Any save with a higher `version` causes a kick. The planned later upgrades, such as prestige and skills in v0.6 and v0.7, only add keys. Older code can load and save those saves safely, because ProfileStore keeps keys it does not know about and `Reconcile` only adds keys.
* **Rationale & Recommendation:** Add a saved `minReader` number:
  * Upgrade steps that only add keys leave `minReader` unchanged.
  * Steps that rename a field, remove one or change its meaning raise `minReader` to their own version number.
  * A server refuses a save only when `minReader` is higher than its own `SaveVersion`.

  Add self-checks that steps which only add keys do not raise `minReader`. There are costs. Every upgrade step must be classed correctly, and a wrong class can quietly corrupt data. Old code must also never rebuild the save table from scratch.

### 5. Keeping zero counts forever works around a template problem instead of fixing it - Severity: Major
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** Saved data, `items`: "A count that drops to zero stays as `0`, never removed, so `Reconcile` can't put the free starting items back." The same rule appears again under Data safety.
* **Discrepancy Description:** The real cause is that the starting kit sits inside the `items` template. The workaround is a rule that is not written into the code: nothing may ever delete a key from `items`. Every path has to remember it, including the repair step, `/resetplot`, `/loadsave` fixtures and every future upgrade step. A single `items[id] = nil` anywhere would hand out free items again.
* **Rationale & Recommendation:** Make the template's `items` and placements empty. Give the player `Config.StartingItems` once, when the profile is new (for example when `lastSeen == 0`, or on ProfileStore's first-session signal). Zero counts can then be deleted normally, and the rule is no longer needed.

### 6. The floor-space expansion system for v0.1 to v0.2 is built only to be thrown away at v0.3 - Severity: Major
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** "Plots and slots": "a plot has `Config.BaseRackSlots` (8) rack slots plus 8 per bought expansion, up to 3 expansions". The Config entry "**Remove at v0.3**: `BaseRackSlots`, `SlotsPerExpansion`, `MaxExpansions`, ...". Also the slot-key format change at v0.3 and the `expansions` save field.
* **Discrepancy Description:** Two private-test versions get all of the following, and all of it is deleted at v0.3:
  * a save field
  * a `buyExpansion` shop action
  * five config values and two helpers
  * a UI button
  * an `r1..rN` slot-key scheme
  * the matching self-checks

  The change of slot-key format at v0.3 also depends on the repair step to re-place racks. None of this reaches the public release.
* **Rationale & Recommendation:** Do one of the following:
  * Use a fixed number of rack slots in v0.1 and v0.2, with no expansions.
  * Use `"x,y"` tile keys from v0.1, with a block of tiles already cleared in config.

  Either way, the expansion code is never written, and the key-format change at v0.3 goes away.

### 7. Caching ComputeStats is premature and ties the services together - Severity: Nit
* **Reviewer Lens:** `egm-zoom-out` (rated Major; downgraded to Nit here because the cost is small and easy to undo)
* **Affected Scope:** Economy: "Results are cached per player and recalculated only when items change". File 12: "cached and cleared by every `PlotService` add and remove function."
* **Discrepancy Description:** The game has at most 6 players, each owning about 20 item ids, so recalculating every tick costs almost nothing. The cache, though, has to be cleared from PlotService and from the repair step, `/loadsave`, `/resetplot` and future resets. If any of them forgets, the player sees wrong income.
* **Rationale & Recommendation:** Call `Config.ComputeStats(data.items)` directly each tick and in every buy or sell check. Add a cache only if profiling shows a real cost.

### 8. Live debug commands, including /loadsave, go beyond what v0.4 needs - Severity: Nit
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** NFR Security: "Debug commands work in live servers only for the place owner (`game.CreatorId`) and UserIds on the allowlist". Also the debug command file entry, "Who can use them".
* **Discrepancy Description:** On a live server, `/loadsave` and `/givecash` write into the real `DataCenter_live` save and into `lifetimeEarned`, which feeds the leaderboard. Nothing in the v0.4 "done when" list needs debug access on live servers. The reviewer reported that the Components table mentions only the allowlist. Check that table's wording against the NFR.
* **Rationale & Recommendation:** Allow debug commands in Studio only through v0.4. Add live access back when a real incident needs it.

### 9. Players' data is loaded before a plot is claimed - Severity: Nit
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** File 17, "On `PlayerAdded`": "1. `DataService.load` 2. `PlotService.claim`".
* **Discrepancy Description:** When the server is full, the plan locks a session, then kicks the player and releases the session. That wastes a round-trip to the DataStore, and the release can race the player rejoining on another server.
* **Rationale & Recommendation:** Claim the plot first, because that step is local and costs nothing, then load the data. Update the "Load order" list to match.

### 10. Rules are written out twice, and the copies have started to differ - Severity: Nit
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** Alternative R says "four tutorial steps", but the Tutorial table lists seven. The debug access wording also differs between sections (see finding 8).
* **Discrepancy Description:** The Technical Plan and the Detailed Implementation Plan both spell out the load order, the repair rule, the buy refusals and the tutorial triggers.
* **Rationale & Recommendation:** Keep each rule only in the Technical Plan, and have the file entries refer to it. Fix the tutorial step count.

### 11. Splitting racks and servers adds a lot to v0.1 - Severity: Nit
* **Reviewer Lens:** `egm-zoom-out`
* **Affected Scope:** "Where this document changes the design doc": "Racks and servers are separate purchases ... This is in the game from v0.1."
* **Discrepancy Description:** The split adds all of the following:
  * tier gating
  * servers stored inside placements
  * selling a rack also selling its servers
  * two new refusal reasons
  * the open question about rack upgrades

  That is a lot for a first private test, given the design pillar of small, frequent updates. Alternatives S and T record that this was a deliberate choice.
* **Rationale & Recommendation:** Keep the decision. Consider shipping only `rack_small` and `rack_standard`, with servers up to tier 3, in v0.1, and adding the higher tiers once playtests show the split is fun.

### 12. Gameplay services call the tutorial and analytics directly - Severity: Nit
* **Reviewer Lens:** `egm-inventive-catalyst`
* **Affected Scope:** EconomyService "Tutorial hooks (v0.4)", ForestService step 5 and `sellWood`, and the analytics calls in both.
* **Discrepancy Description:** Every gameplay service has to know tutorial step ids and analytics event names. Each later feature, such as leaks or prestige, adds more of these calls between services.
* **Rationale & Recommendation:** Optional with only seven services. Have each service fire plain gameplay signals, such as `woodSold`, `rackBought` and `refused(reason)`, and let TutorialService and analytics subscribe to them. The cost is one small signal module and call paths that are less direct.

---

## Already sound (no change needed)

* The server, not the client, chooses which tree is chopped (Alternative L).
* Studio and live use separate store names.
* The plan uses ProfileStore instead of writing its own session locking.
* Every part is built from code.
* The data wipe is planned for before v0.4.

## Caveats

* Neither reviewer could check ProfileStore's actual API, because the package is not installed. Findings 3, 4 and 5 depend on how it behaves: whether `GetAsync` exists, whether a session can end without saving, whether it keeps keys it does not know about, and whether it has a first-session signal. Task 0.0-T2 should confirm all four.
* Findings 1, 2 and 4 affect save fields that become frozen at v0.4, so they should be decided before the public release.
