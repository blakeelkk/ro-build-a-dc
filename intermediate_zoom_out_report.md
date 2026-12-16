# Stage 8: Intermediate Zoom-Out Review

* **Target:** `docs/designs/build-a-data-center-v0.4.md` (all 820 lines)
* **Reviewer:** egm-zoom-out, against `zoom-out-standard.md`
* **Read:** the target, the design doc PDF (text layer), `concepts_brief.md`, `default.project.json`, `wally.toml`, and the Stage 5–7 reports. The review is complete.

**Verdict:** The document has enough context. The goal, the reasons behind it and the version scopes are all clear. But none of the six Major simplifications from Stage 5 has been applied. Several Stage 6 and 7 findings are symptoms of those, and some of the fixes they suggest would add code to prop up structure that Stage 5 said to delete. Apply Stage 5 first.

**Totals:** 0 Blocker, 9 Major, 10 Nit.

## A. Stage 5 simplifications still open, in priority order

### A1. Remove the v0.1–v0.2 floor-space expansion system (Major, highest priority)

* **Where:** "Plots and slots": "a plot has `Config.BaseRackSlots` (8) rack slots plus 8 per bought expansion". The same system also appears as:
  * the `expansions` save field
  * the "Remove at v0.3" config list
  * the `"buyExpansion"` shop action
  * the "Buy floor space" button
* **Why:** It's built for two private test versions and deleted at v0.3. It also causes the slot-key format change at v0.3, which is the only reason Critic Major 4 (repair can't handle the old keys) exists. Comprehension 14 and Critic Nit 9 (the expansion cost is never given) come from it too.
* **Fix:** Use `"x,y"` tile keys from v0.1, with a fixed block of tiles already cleared in config for v0.1–v0.2 (for example 16). At v0.3, change that value to one tile. Drop Alternative C.

### A2. Store owned items one way only, and work out the layout from it (Major)

* **Where:** Saved data `placements`, the "Repair rule for `items` and `placements`", and Alternative F.
* **Why:** Players never choose where things go ("lowest free slot", "lowest-numbered rack that has a free space"). So `placements` can always be worked out from `items` and `clearedTiles`. Saving both creates three problems:
  * a repair system with two branches
  * a state where an item "stays counted (still earns) but isn't shown"
  * a nested `servers` list that is frozen at v0.4
* **Fix:** Save only `items`. Give PlotService one pure function, `layout(items, clearedTiles) -> slots`, called on load and after every change. The repair rule, its self-checks and its warnings go away.

### A3. Re-pack servers by tier instead of saving which rack holds which server (Major)

* **Where:** Open Questions, "Upgrading a rack"; `addServer`.
* **Why:** This follows from A2. Placing servers into the best racks each time removes the dead end of selling at 50%, makes "No rack space" and "Needs a better rack" a single fit check, and removes Critic Nit 16.
* **Fix:** In `layout()`, sort racks by `maxTier` and servers by tier, highest first, and fill in that order.

### A4. Remove the version check that reads the save before locking it (Major)

* **Where:** Load order step 1: "Read the player's save without locking it". File 10, step 1. The Open Question about `GetAsync`.
* **Why:** Another server can upgrade the save between that read and the lock. The read also depends on an API nobody has confirmed, and costs an extra DataStore read on every join.
* **Fix:** Lock the save first, then check `version` before any upgrade step or `Reconcile`. If the save is too new, kick the player without changing anything.

### A5. Give the starting items once to new players instead of putting them in the template (Major)

* **Where:** `items`: "A count that drops to zero stays as `0`, never removed, so `Reconcile` can't put the free starting items back". The same rule appears under Data safety.
* **Why:** Nothing in the code enforces this rule, so every write path has to remember it.
* **Fix:** Leave the template's `items` empty. Give the player `Config.StartingItems` once, when `lastSeen == 0`.

### A6. Make debug commands Studio-only through v0.4 (Major)

* **Where:** NFR Security, Logging, the Components table and file 15. The three permission statements disagree.
* **Why:** In a live server, `/givecash` and `/loadsave` write into `DataCenter_live` and `lifetimeEarned`, which feeds the leaderboard. No v0.4 "done when" check needs them live. Studio-only means no allowlist and no `CreatorId` problem for group-owned games.

### A7. Lower-priority Stage 5 items, still open (Nits)

* **ComputeStats cache:** remove it; recalculating every tick costs almost nothing with 6 players.
* **Plot before data:** claim the plot before loading data, so a full server doesn't lock a save only to kick the player.
* **Stale text:** Alternative R still says "four tutorial steps".
* **Optional:** ship only `rack_small` and `rack_standard` until playtests show the rack and server split is fun.

## B. Audit of Stage 6 and 7 suggestions

### B1. Suggestions that A1–A3 make unnecessary (Major)

* **Critic Major 4:** both fixes for the v0.3 key change are workarounds. A1 and A2 remove the problem.
* **Critic Nit 16, Critic Nit 9 and Comprehension 14:** disappear with A1 and A2.
* **Critic Major 7, an "upgrade rack in place" shop action:** don't add it. A3 fixes the friction in v0.1–v0.2. For v0.3+, keep it as the Open Question and decide after playtests.
* **Critic Major 13, rewrite Alternative F:** adopting A2 reverses Alternative F, so rewrite it once, after that.

### B2. Critic Major 6, check the version again after locking: do A4 instead

A4 keeps only the check under the lock. Keep Critic Major 6's wording change from "doesn't save over it" to "doesn't modify it".

### B3. Stage 5's saved `minReader` number: defer it (Nit)

`Migrations` is empty at v0.4. Revisit this when the first upgrade step is written. "Refuse newer saves" is simpler and safe.

### B4. Critic Major 1, a new Risks & Mitigations section: keep it short (Nit)

Write one line per risk that points to the section that already covers it. Leave out the risks that A1, A2, A4 and A6 remove.

### B5. StreamingEnabled versus client part lookups (Major; Critic Major 10, Comprehension 11)

* **Where:** Performance: "`StreamingEnabled` is set on in the project file". The tutorial arrows to a tree and the stand, and effects for nearby plots, need parts that streaming can hide.
* **Why:** At about 900 trees plus items, streaming looks premature, and it creates a failure mode on phones.
* **Fix:** Set `StreamingEnabled = false` explicitly, and remove the client distance checks. If the author keeps streaming on, sending a position with `TutorialStep` is the cheaper fix.

### B6. Critic Major 11, empty `assets` and `Packages` mappings: remove both (Nit)

Both exist only for things that are out of scope. Real art goes back on the list under Future Improvements.

### B7. Accept these, in their smallest form

* **Tutorial order (Major; Critic Major 8, Comprehension 3):**
  * The problem: one tile and a Small Rack (2 spaces) means the third server gets "No rack space", which triggers no step. Power only runs out at the 6th server.
  * The fix: fire `expand` on the first "No rack space" or "No free slot" refusal, and move it to step 5 in the table, CUJ 1 and Verification. Add one worked line of numbers.
* **Order of `"x,y"` keys (Major; Comprehension 4):**
  * Sort by ring distance from the starting tile, then by row.
  * Note that `GridSize` is frozen from v0.4.
  * Don't add an adjacency rule.
* **"Second session refused" (Critic Major 5, Comprehension 1):**
  * Restate the test only: the newer session wins, and the older server kicks the player.
  * No new code is needed.
* **Ownership refusals that can't happen (Critic Major 9):** drop `chop.notOwner`, `PlotService.owns`, and the "build on another player's plot" test.
* **`lastSeen` (Critic Nit 12, Comprehension 6):** set it in the one-second tick, and autosave writes it.
* **`/loadsave` at v0.1 (Comprehension 2):** replace v0.1 manual step 6 with "leave, wait 2 minutes, rejoin, the popup shows". The self-checks already cover the maths.
* **Tools (Comprehension 5, Critic Nit 13):**
  * Tools can't be sold and aren't counted in `items`.
  * "Better" means a later position in config order, and you can only buy a higher-ranked tool.
  * Remove the Sell button on the Tools tab.
* **Cooldown (Comprehension 8):** a fixed flood limit in `Net` (for example 10 per second); the axe cooldown lives only in ForestService.
* **Wording-only fixes:** Critic Majors 3, 12, 14, 15 and 16, and Critic Nits 1–8, 10, 11 and 17–20. Do these after A1–A6.

### B8. Reject

* **Critic Nit 15** (block selling starting items): selling them punishes itself.
* **Stage 5 #12** (gameplay signals for tutorial and analytics): with six services, the direct calls are fine.

## C. New findings on the current text

* **C1 (Nit): `PlotService.owns` has no caller.** Remove it, and say which checks apply to each request.
* **C2 (Nit): analytics.** Keep the tutorial funnel at v0.4 and add economy events when tuning needs them. Fix the source names, which say "racks" in one place and `servers` in another.
* **C3 (Nit):** the rate limiter only needs "a per-player limit per second", not a sliding window.
* **C4 (Nit, informational):** A2 and A3 shrink the frozen v0.4 save layout to plain fields, which makes "refuse newer saves" safer.

## Recommended order of work

1. A1, A2 and A3. Decide these before v0.4, because they fix the frozen save layout.
2. A4, A5 and A6.
3. B7's correctness fixes:
   * the tutorial `expand` trigger and order
   * the tile key order
   * the tool rule
   * `lastSeen` set in the tick
   * the cooldown in one place
4. B5 (turn streaming off) and B6 (remove the empty mappings).
5. Wording fixes, then a short Risks section.

**Not checked:**

* ProfileStore's actual API.
* Whether Wally creates `Packages` when there are no shared dependencies.

A4, A5 and B6 depend on those, so task 0.0-T2 still has to confirm them. Whether Studio-only debug commands are enough after launch is the author's call.
