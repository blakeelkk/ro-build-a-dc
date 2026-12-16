# Consolidated Review: Build a Data Center v0.0 to v0.4

* **Target:** `docs/designs/build-a-data-center-v0.4.md` (820 lines; FeatureRange 1–479, DetailedRange 480–820)
* **Mode:** uninterrupted, all stages (5 → 6 → 7 → 8 → 9)
* **Context given to reviewers:**
  * the design doc PDF (text only; page images were unavailable)
  * `concepts_brief.md`
  * `default.project.json`
  * `wally.toml`
* **Stage reports:** `zoom_out_report.md` (S5), `comprehension_report.md` (S6), `critic_report.md` (S7), `intermediate_zoom_out_report.md` (S8), `implementation_readiness_report.md` (S9)
* **Failed reviewers:** none

**Verdict: not ready to implement.**

* The design part (FeatureRange) passes the context check. Its goals and version scopes are clear.
* The implementation plan (DetailedRange) leaves too many decisions to the builder. Three of them block work outright: how self-checks call the code, how the client finds things in the world, and where players spawn.
* Several Stage 5 simplifications would remove whole groups of later findings, so apply them first (see "Order of work").

**Totals after consolidation:** 3 🔴 Blocker, 26 🟡 Major, 9 🟢 Nit (grouped).

**Not verified by any reviewer:** ProfileStore's real Wally name, version and API (`GetAsync`, `StartSessionAsync`, `OnSessionEnd`, `Reconcile`, its before-save hook, mock-store detection), and how Wally and Argon handle empty package folders. Actions that depend on these are marked *(unverified API)*.

---

## 🔴 Blockers

### C1. The self-checks have nothing they can call

* **Citation:** file 16, "buy and sell on a fake save table"; file 11/12 functions take a `player`.
* **Problem:**
  * Every buy, sell and repair function takes a player, reads through `DataService.get`, and builds parts.
  * `Reconcile` is a ProfileStore profile method, so it can't run on a fixture table *(unverified API)*.
  * Nothing prints the `[DC][SelfChecks] all passed` line that the Verification Plan waits for.
* **Action:**
  * Add a data-only module (for example `src/Server/Inventory.luau`) whose functions take a save table: `buy(data, id)`, `sell(data, id)`, `layout(data)` and `applyTemplate(data)`.
  * PlotService and EconomyService call it, then update parts.
  * SelfChecks call only it, and print the pass line.

### C2. The client can't find tutorial text, tutorial targets or the stand

* **Citation:** file 20, "reads only `StateUpdate`, never parts in the Workspace"; file 14, "with their popup text, live in this file"; Performance, "`StreamingEnabled` is set on".
* **Problem:**
  * The popup text lives in a server-only module, and `TutorialStep` sends only the step id.
  * Pointing the arrow at a tree or the stand, and showing the "Sell wood" button near the stand, means searching the Workspace, which the plan forbids.
  * With streaming on, those parts may not be on the client at all.
* **Action:**
  * Move the step table (id, text, target kind) into `DataCenterConfig`.
  * Have `TutorialStep` carry a server-chosen target position.
  * Use a ProximityPrompt on the stand for selling.
  * Name the Workspace layout (`Workspace.Plots.Plot<n>`, an `OwnerUserId` attribute).
  * Set `StreamingEnabled = false` explicitly. At this part count it isn't needed (S8 B5).

### C3. Nothing puts players on their plot, and the plot has no coordinates

* **Citation:** file 6, "`PlotOrigins` (6 positions in a 3 × 2 layout)"; file 17's join steps.
* **Problem:**
  * There is no spawn and no `CharacterAdded` handler, and the axe "given on each spawn" has no hook either.
  * These values are missing:
    * plot origins
    * plot spacing
    * wall-slot positions
    * stand position
    * ground outside the plots
* **Action:**
  * Give exact origin coordinates, plus a formula for each slot's position relative to the plot.
  * `claim` sets the player's respawn location to their plot.
  * One `CharacterAdded` handler places the character and gives the axe.

---

## 🟡 Major: decisions for the author (they change the frozen v0.4 save layout)

### C4. Save owned items once, work out the layout, and re-pack servers by tier

* **Citation:** "Repair rule for `items` and `placements`"; Alternative F, "Rejected by author: both records are kept"; Open Questions, "Upgrading a rack".
* **Problem:**
  * Players never choose positions, so `placements` can always be worked out from `items` and `clearedTiles`.
  * Saving both brings:
    * a two-branch repair rule
    * servers that are "counted but not shown"
    * a nested `servers` list that is frozen at v0.4
    * a sell path that can empty the wrong rack
  * Re-packing servers into the best racks on every change also removes the rack-upgrade dead end (selling at 50%).
* **Suggested action:** Save only `items`. Add `layout(items, clearedTiles)`, which fills racks highest tier first, and call it on load and after every change. Delete the repair rule.
* **Decision (2026-12-16): rejected by the author. Both `items` and `placements` stay saved.** The author also changed the rack/server rules, and those changes are now in the doc:
  * **Server inventory:** owned servers that aren't in a rack (`items` minus placed). Bought servers go there; the player places them through a new `place`/`unplace` request. Inventory servers earn nothing and draw no power.
  * **No tier cap:** any server fits any rack. A server in a rack of its own tier earns `MatchBonus` (1.5×).
  * **Five rack tiers:** a new tier 1 Open Frame Rack; Small to Quantum become tiers 2 to 5. The costs are starting values.
  * **Selling a rack** refunds the rack and moves its servers to the inventory.
  * The tutorial gains a `placeServer` step (now 8 steps).

  Resolved by this: S9 M6 (unplaceable servers simply stay in the inventory; a rack on uncleared land counts as unplaced), S9 M7 (no servers are lost or auto-placed), S7 M7 (upgrading a rack no longer costs its servers), and the Alternative F reason (the player chooses placements, so they can't be worked out from counts). The new Alternative V records the rejected tier-cap design.

  Still open: C12's tutorial numbers need re-checking, because the start rack now holds 2 servers and placing replaces buying as the power trigger.

### C5. Remove the v0.1–v0.2 floor-space expansion system

* **Citation:** "plus 8 per bought expansion, up to 3 expansions"; `"buyExpansion"`; "Remove at v0.3".
* **Problem:**
  * It is built for two private versions and deleted at v0.3.
  * It forces a slot-key change that repair can't handle (S7 M4).
  * Its cost values are never given.
* **Action:**
  * Use `"x,y"` tile keys from v0.1, with a fixed block already cleared in config (for example 16 tiles) for v0.1–v0.2. Change that block to 1 tile at v0.3.
  * Drop the `expansions` field, `buyExpansion`, the "Buy floor space" button and Alternative C.

---

## 🟡 Major: correctness

### C6. Check the save version after locking, not before

* **Citation:** Load order step 1, "Read the player's save without locking it"; Open Question "Reading a save without locking it".
* **Problem:**
  * Another server can upgrade the save between the read and the lock.
  * The plan depends on an unconfirmed `GetAsync`, and costs an extra read per join.
* **Action:**
  * Start the session, then check `version` before any upgrade or `Reconcile`.
  * If the save is too new, kick without changing anything, and change the wording to "doesn't modify it".
  * Defer the `minReader` idea (S5 #4) until the first upgrade step is written.

### C7. Define the DataService contract and the join and leave edge cases

* **Citation:** file 10, `DataService.load`; file 17, "On `PlayerAdded`".
* **Problem:**
  * It doesn't say what `load` returns after a kick.
  * It doesn't say what happens when a player leaves while the session is starting, or when leave fires before join finishes.
  * The Studio fallback with `get` and `release` is undefined.
  * `AddUserId` is never called *(unverified API)*.
* **Action:**
  * Write `load(player) -> profile?`, with a cancel callback that returns true once the player has left.
  * Main stops the join steps on nil.
  * `release` copes with a partly loaded player.
  * Claim the plot before loading data.

### C8. Restate the "second session" test to match ProfileStore

* **Citation:** Goals v0.1, "a second session for the same player is refused"; file 10, `OnSessionEnd` kicks.
* **Problem:** The newer session takes over and the older one is kicked *(unverified API)*. Studio also can't join twice as the same account.
* **Action:** Expect "the older session is kicked with 'Your data was opened on another server' and no data is lost". Move this test to the published-place check.

### C9. Give starting items once, instead of keeping zero counts

* **Citation:** `items`, "A count that drops to zero stays as `0`, never removed, so `Reconcile` can't put the free starting items back".
* **Problem:** Nothing enforces this rule, so every write path has to remember it.
* **Action:** Leave the template's `items` empty. Give `Config.StartingItems` once, to new players only.

### C10. Set `lastSeen` in the one-second tick

* **Citation:** Economy, "`lastSeen` is set on every save and on leave"; file 10 sets it only in `release`.
* **Problem:** A crash leaves `lastSeen` stale, and nothing says what `lastSeen == 0` means.
* **Action:**
  * Set `data.lastSeen = os.time()` every tick, so autosave writes it.
  * State that 0 means a new player, with no offline earnings.

### C11. Heat already cuts income in v0.1

* **Citation:** Economy, "v0.1 has no heat, so efficiency is always 1"; file 6, servers keep the design doc's heat values.
* **Problem:** Starting with a Box Fan (5 cooling), the 6th Basic Server takes income down to 5/6.
* **Action:** Fix efficiency at 1 in EconomyService until v0.2, and say where that is done.

### C12. The tutorial order doesn't match the starting numbers

* **Citation:** Tutorial table, "`expand` | First rack purchase refused for no free slot".
* **Problem:**
  * Start: 1 tile, a Small Rack with 2 spaces, and 5 power.
  * The 3rd server gets "No rack space", which triggers no step.
  * Power only runs out at the 6th server, so the stated order "… power, heat, expand" is wrong.
* **Action:**
  * Fire `expand` on the first "No rack space" or "No free slot" refusal.
  * Move `expand` to step 5 in the table, CUJ 1 and Verification.
  * Add one worked line of numbers.

### C13. Define the order of slot keys

* **Citation:** file 11, "lowest free slot", "highest slot", "lowest-numbered rack".
* **Problem:** Sorted as text, `"10,1"` comes before `"2,1"`, and no order is given at all.
* **Action:**
  * Sort numerically by ring distance (Chebyshev) from the starting tile, then y, then x.
  * State that `GridSize` is frozen from v0.4.

### C14. Define the rules for buying tools

* **Citation:** file 12, "checks the player doesn't already own a better tool"; file 20, "Each item has a Buy and a Sell button".
* **Action:**
  * Tools have a `tier`.
  * A tool can be bought only if its tier is higher than the current one.
  * Tools are never sold and never counted in `items`.
  * There is no Sell button on the Tools tab.
  * Write out the steps for swapping the Tool instance.
  * Add asserts that every tool has `damage` and `cooldown`.

### C15. Fix chopping: effects, cooldown and refusals

* **Citation:** file 13, "At zero: removes the tree … and plays the hit sound and chip particles"; Logging, "`chop.notOwner`".
* **Problem:**
  * Hit effects play only when the tree falls, which breaks the chopping-feel goal.
  * Nothing gets the effects to the client.
  * `chop.notOwner` can never fire.
  * The axe cooldown has no single owner.
  * `sellWood` doesn't refuse when the player has no wood.
* **Action:**
  * Fire a `ChopFx` remote on every hit, and have the client play the effects.
  * Give `ChopRequest` a fixed flood limit in `Net` (10/s), and keep the cooldown only in ForestService (`chop.cooldown`).
  * Drop `chop.notOwner` and `PlotService.owns`. Redefine the v0.4 cross-plot test as "a neighbour's trees take no damage".
  * Add a `wood.none` refusal.
  * When a RemoteFunction call is rate-limited, return `false, "Too fast"`.

### C16. Remove circular requires, and define the service interface

* **Citation:** file 12, stats cache "cleared by every `PlotService` add and remove function"; file 17, "Start each service".
* **Problem:**
  * PlotService and EconomyService require each other, and so do ForestService and PlotService.
  * No service defines `init`, `start` or `join`.
  * ForestService is missing from the join and leave order.
* **Action:**
  * Give every service `init()`, `start()`, `join(player, data)` and `leave(player)`.
  * Fix the start order.
  * Drop the stats cache; recalculating every tick is cheap. That removes the reverse dependency.

### C17. Make forest generation repeatable, and give trees one owner

* **Citation:** file 6, "ring 1: 1 to 2 trees"; file 13, health "keyed by tile and index".
* **Problem:** It isn't said whether tree counts are random or fixed, so they could change on every rejoin. Tree positions aren't given. Nothing says how ForestService finds the parts that PlotService builds.
* **Action:**
  * Seed tree counts from the tile key.
  * Give the offsets of trees inside a tile.
  * ForestService builds and clears its own trees (`buildTrees`, `release`).

### C18. Settle the part budget

* **Citation:** Performance, "a single part, or 3 at most"; file 11, "cleared ground one row at a time"; "Each rack shows one panel per server space".
* **Problem:** The three statements contradict each other. A row of cleared tiles can have gaps, so it can't be one part.
* **Action:**
  * State one budget once, for example "rack: 1 part + 1 per server space; ground: 1 part per tile on a base plate".
  * Add a ceiling number: plots × tiles × trees.

### C19. Remove the empty folder mappings

* **Citation:** "Where the code lives": `assets` is "empty in v0.0 to v0.4"; `wally.toml` `[dependencies]` is empty.
* **Problem:** Git doesn't store empty folders. `Packages/` may never be created, and both package folders are git-ignored.
* **Action:**
  * Drop the `assets` and `Packages` mappings until something needs them. Drop `assets/.gitkeep`.
  * Keep `ServerPackages` only when ProfileStore comes from Wally.

### C20. Pin ProfileStore and make the API check a real step

* **Citation:** "Task 0.0-T2 confirms them against the installed package"; file 1.
* **Problem:** The task ids exist only in `concepts_brief.md`. No package name, version or alias is given.
* **Action:**
  * Write the exact `wally.toml` line *(name unverified)*.
  * Make "check the API names; if one differs, update file 10" a numbered step in file 1.

### C21. Make debug commands Studio-only, with one rule stated once

* **Citation:** Components, "UserIds on an allowlist"; NFR Security, "the place owner (`game.CreatorId`) and UserIds on the allowlist".
* **Problem:**
  * Three rules disagree.
  * `CreatorId` is a group id when a group owns the game.
  * In a live server, `/givecash` and `/loadsave` would write into `DataCenter_live` and the leaderboard.
* **Action:**
  * Debug commands work in Studio only, through v0.4.
  * Validate `/givecash`'s number.
  * Define what `/resetplot` and `/loadsave` re-run afterwards.

### C22. Trim and specify analytics

* **Citation:** file 12, "economy events for each source (`servers`, `offline`, `wood`)"; Logging, "(racks, offline, wood)".
* **Problem:**
  * No method names are given.
  * Logging an event per tick would exceed Roblox's limits.
  * Funnel steps must be logged in order, but `power`, `heat` and `expand` can fire out of order.
* **Action:**
  * At v0.4, keep only the tutorial funnel, with fixed step numbers and the exact method name.
  * Add economy events when tuning needs them.
  * Choose IntValue or NumberValue for `Earned`.

---

## 🟡 Major: plan and document structure

### C23. Add per-version build steps

* **Citation:** "Files are listed in build order. Each entry says which version adds or changes it."
* **Action:** For each of v0.0 to v0.4, give a checklist of the exact file changes. Each checklist ends with a gate: build, self-checks pass, and the "done when" is met.

### C24. Make verification runnable, with pass conditions

* **Citation:** Verification v0.1, "Rejoin after changing `lastSeen` with `/loadsave`"; "Shut down the server during play."; v0.3 "testers keep chopping after they have the slots they need".
* **Problem:**
  * `/loadsave` fixtures don't exist until v0.4.
  * Many steps have no pass condition.
  * The self-checks have no expected values.
  * Two v0.3 criteria can't be measured.
* **Action:**
  * v0.1 offline check: leave, wait 2 minutes, rejoin, and the popup shows. The maths is covered by the self-checks.
  * State the result for every manual step.
  * Give self-check input and output pairs. For example, `{srv_basic=6, cool_fan=1}` gives an efficiency of 5/6, and a 3-hour gap at $100/s pays $216,000.
  * Set thresholds, for example "2 of 3 testers clear an extra tile without being told".

### C25. Add a short Risks & Mitigations section

* **Citation:** unverified (the section is missing). The risks are currently spread across "Open Questions" and "## Non-Functional Requirements".
* **Action:** Add one line per remaining risk, each pointing to the section that covers it: ProfileStore availability, part count on phones, rollback across a save change, rack-upgrade friction. Leave out the risks that C4–C6 and C21 remove.

### C26. Fix the alternatives' rejection reasons

* **Citation:** "Reason for Rejection: Rejected by author: both records are kept…" (F); T, S, J, I, N, U.
* **Problem:** Several reasons only restate the decision. The alternatives are lettered out of order. F uses a different layout from the rest.
* **Action:**
  * Name the cost that decided each one.
  * Re-letter A–U in order.
  * Split F into two alternatives.
  * Rewrite F after C4 is decided.

### C27. Fix version-scope claims and stale structure

* **Citation:** "without changing those foundations"; "CUJ 1: First session (v0.1 to v0.4)"; the Components diagram.
* **Action:**
  * Qualify the foundations claim with "after v0.4".
  * Retitle CUJ 1 "(v0.4)".
  * Add `Net`, `Migrations`, `ChopController` and the client `Main` to the components diagram and table, and fix its borders.
  * Promote "Additional Resources" and "Future Improvements" to H2.

### C28. Separate the two meanings of "server"

* **Citation:** Goals v0.1, "a server stopped right after a purchase loses nothing".
* **Action:** Write "game server" for the Roblox server everywhere, and keep "server" for the item. Rewrite the v0.1 criterion.

### C29. Don't delete a file the document cites

* **Citation:** file 25, "`design_draft.md` and `concepts_brief.md` (Delete after finalizing)"; Overview, "Sources: … `concepts_brief.md`".
* **Action:**
  * Keep the brief: move it to `docs/designs/`.
  * Delete only `design_draft.md`.
  * List the review report files as working files to delete once the doc is fixed.

---

## 🟢 Nits (grouped)

1. **Wording:**
   * Overstated or vague phrases: "Progress is never lost", "if it hurts", "harmless leftover key", "only invites mistakes", "can't be automated anyway", "about 2 minutes or less".
   * Unclear phrasing: "1 until v0.4; v0.4 publishes as 1", and "slightly longer" payback (give the number).
2. **Stale counts:** Alternative R says "four tutorial steps" and "seven services". The Overview's tutorial summary leaves out `expand`.
3. **Alternative U** says it "Matches the design doc", but the large clearing came from the brainstorm.
4. **Request checks:** rule 1 lists the rate limit third, but `Net` applies it first. Say which checks apply to each request.
5. **Store names** mix `Config.DataStoreName .. "_Studio"` with literal names.
6. **Server panels** "turn red" only on `build`. Name the function that updates them during play.
7. **Verification preconditions:**
   * v0.1 step 1 needs cash first.
   * The command bar must be in Client context.
   * "New save" isn't defined.
   * Add checks for the too-new-save kick and for the mock-store warning.
8. **Format:**
   * Headings mix "(Create v0.0, …)" and "(Create, v0.0, …)".
   * Horizontal rules are used unevenly.
   * Source paths are written as code, not links.
   * Open Questions comes before the design it questions.
9. **Rate limiter:** "a per-player limit per second" is enough; the plan doesn't need to describe the sliding window.

## Recommended but rejected or deferred

* **Saved `minReader` number** (S5 #4): deferred until the first upgrade step (S8 B3).
* **Gameplay signals between services** (S5 #12): rejected; with six services, direct calls are fine (S8 B8).
* **Blocking the sale of starting items** (S7 Nit 15): rejected; selling them punishes itself (S8 B8).
* **An "upgrade rack in place" shop action** (S7 M7): deferred. C4 removes most of the friction; decide after playtests (S8 B1).
* **An on-session-end rule with new code** (S7 M5): rejected; kicking already frees the plot (S8 B7).

---

## Order of work

1. **Decide C5 first** (C4 is decided: both records stay). It changes the frozen v0.4 save layout, and clears S7 M4 and Nit 9 and S9 Nits 1–2. Then fix the remaining C4 gaps (S9 M6, M7).
2. **Blockers:**
   * C1: the data-only layer
   * C2: client contract, streaming off
   * C3: spawn and coordinates
3. **Data and session:** C6, C7, C8, C9 and C10.
4. **Gameplay correctness:** C11 to C18.
5. **Setup:** C19, C20, C21 and C22.
6. **Plan and document:** C23 to C29, then the Nits.

---

## Traceability matrix

| Raw finding | Stage | Action |
| --- | --- | --- |
| Two saved records of owned items | S5 #1 | C4 |
| Rack upgrades are a dead end | S5 #2 | C4 |
| Version check before the lock | S5 #3 | C6 |
| `minReader` number | S5 #4 | Deferred |
| Zero counts kept as `0` | S5 #5 | C9 |
| Expansion system | S5 #6 | C5 |
| Stats cache | S5 Nit | C16 |
| Live debug commands | S5 Nit | C21 |
| Plot claimed after data load | S5 Nit | C7 |
| Rules written out twice | S5 Nit | Nit 2 |
| Rack/server split scope in v0.1 | S5 Nit | (optional, in C4 discussion) |
| Gameplay signals for tutorial and analytics | S5 Nit | Rejected |
| Second session refused | S6 #1 | C8 |
| `/loadsave` at v0.1 | S6 #2 | C24 |
| Tutorial order vs numbers | S6 #3 | C12 |
| `"x,y"` key order | S6 #4 | C13 |
| Tool buy and sell rules | S6 #5 | C14 |
| `lastSeen` on every save | S6 #6 | C10 |
| Debug permissions stated three ways | S6 #7 | C21 |
| Request-check order and cooldown | S6 #8 | C15, Nit 4 |
| Components list missing modules | S6 #9 | C27 |
| CUJ 1 version label | S6 #10 | C27 |
| Client parts vs StateUpdate rule | S6 #11 | C2 |
| Analytics source names | S6 #12 | C22 |
| Loose forest details | S6 #13 | C17 |
| Expansion cost missing | S6 #14 | C5 |
| No Risks section | S7 M1 | C25 |
| Debug permissions | S7 M2 | C21 |
| Part budget | S7 M3 | C18 |
| Repair vs v0.3 key change | S7 M4 | C5, C4 |
| Second session vs ProfileStore | S7 M5 | C8 |
| Version check / end without saving | S7 M6 | C6 |
| Rack-upgrade friction | S7 M7 | C4 (upgrade action deferred) |
| Tutorial order | S7 M8 | C12 |
| Ownership tests can't be observed | S7 M9 | C15 |
| Streaming vs arrows | S7 M10 | C2 |
| Empty `assets` mapping | S7 M11 | C19 |
| "Server" means two things | S7 M12 | C28 |
| Rejection reasons | S7 M13 | C26 |
| Heading nesting | S7 M14 | C27 |
| Version-scope claims | S7 M15 | C27 |
| Unmeasurable v0.3 criteria | S7 M16 | C24 |
| Alternatives lettering / layout / labels | S7 Nits 1, 4, 20 | C26 |
| Alternative R counts | S7 Nit 2 | Nit 2 |
| Alternative U wording | S7 Nit 3 | Nit 3 |
| Components diagram | S7 Nit 5 | C27 |
| Open Questions placement / horizontal rules / links | S7 Nits 6–8 | Nit 8 |
| `buyExpansion` rule | S7 Nit 9 | C5 |
| Store naming | S7 Nit 10 | Nit 5 |
| Check order | S7 Nit 11 | Nit 4 |
| `lastSeen` mechanism | S7 Nit 12 | C10 |
| Axes | S7 Nit 13 | C14 |
| Starting clearing / adjacency | S7 Nit 14 | C13, C9 |
| Selling starting items | S7 Nit 15 | Rejected |
| Counted-but-unplaced servers | S7 Nit 16 | C4 |
| Vague wording / misreadable phrasing | S7 Nits 17–18 | Nit 1 |
| Tutorial summary | S7 Nit 19 | Nit 2 |
| Apply Stage 5 first (A1–A6) | S8 A1–A6 | C5, C4, C6, C9, C21 |
| Stage 5 Nits still open | S8 A7 | C16, C7, Nit 2 |
| Streaming off | S8 B5 | C2 |
| Remove empty mappings | S8 B6 | C19 |
| Smallest-form fixes | S8 B7 | C8, C10, C12–C15, C24 |
| `owns` has no caller | S8 C1 | C15 |
| Analytics trim | S8 C2 | C22 |
| Rate limiter detail | S8 C3 | Nit 9 |
| Self-checks have nothing to call | S9 B1 | C1 |
| Client contract | S9 B2 | C2 |
| Spawn and coordinates | S9 B3 | C3 |
| v0.1 heat | S9 M1 | C11 |
| Circular requires | S9 M2 | C16 |
| `load` edge cases | S9 M3 | C7 |
| `lastSeen` | S9 M4 | C10 |
| Slot order | S9 M5 | C13 |
| Repair cases | S9 M6 | C4, C9 |
| Selling rack, wrong servers | S9 M7 | C4 |
| Tools | S9 M8 | C14 |
| Chopping | S9 M9 | C15 |
| Rate limits / cooldown | S9 M10 | C15 |
| Forest generation | S9 M11 | C17 |
| Ground per row | S9 M12 | C18 |
| Analytics | S9 M13 | C22 |
| ProfileStore pin | S9 M14 | C20 |
| Package mappings | S9 M15 | C19 |
| Per-version steps | S9 M16 | C23 |
| Verification step 4 | S9 M17 | C8 |
| Verification step 6 | S9 M18 | C24, C21 |
| Pass conditions | S9 M19 | C24 |
| Deleting the brief | S9 M20 | C29 |
| Template gaps | S9 Nit 1 | C5, C9 |
| `buyExpansion` | S9 Nit 2 | C5 |
| Net order / cleanup | S9 Nit 3 | Nit 4, C16 |
| Debug details | S9 Nit 4 | C21 |
| Server panels | S9 Nit 5 | Nit 6 |
| Verification preconditions | S9 Nit 6 | Nit 7 |
| Wording | S9 Nit 7 | Nit 1, Nit 8 |
