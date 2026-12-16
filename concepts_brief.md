# Build a Data Center: implementation plan (v0.1 to v0.4 in detail)

* **Author:** Dee
* **Date:** 2026-12-15
* **Source:** `docs/Build a Data Center Game Design Doc.pdf` (Rollout plan, p.8)

## Overview

This brief turns the design doc's Rollout plan into build tasks for the Roblox tycoon "Build a Data Center". Versions v0.1 (core loop) to v0.4 (first public release) are broken into tasks with test steps. v0.5 to v1.0 stay as outlines, because the numbers for land, trees and prestige are only set during the v0.2 to v0.4 playtests.

Fixed inputs from the author:

* All code lives in the repo (`src/`) and is synced into Studio by Argon/Rojo. Studio is for playtesting and reading Output, not for writing scripts.
* Player data is saved with ProfileStore.
* All eight open decisions in the design doc use their recommended defaults (see the Decisions table).

## Analysis

Seven review lenses looked at the plan. Five of them could not read the PDF's page images and worked from the hypothesis text; their findings were then checked against the doc text. The main problems they found:

**1. The save layout in the doc is not ready for v0.1.** Every later version inherits the v0.1 save layout, and after v0.4 real players' saves depend on it. Problems:

* There is no field for how many floor expansions the player bought, but the config's `GetExpansionCost` and `GetMaxRacks` need one.
* `placements` uses number keys with gaps (`[slotIndex]`). DataStores store data as JSON, and tables like that can lose entries. Use string keys.
* `clearedTiles` is a list. A set (`{ ["3,4"] = true }`) avoids duplicates and is faster to check.
* Positions must be stored relative to the plot, never as world positions, because a player who rejoins usually gets a different plot.
* An item the player sold down to zero must be stored as `0`, never removed. Otherwise ProfileStore's `Reconcile` (which fills in missing keys from the template) gives back the free starting generator and fan after every sell.

**2. Upgrading saves needs a fixed order.** On load: load the profile, run each upgrade step in order (version 1 to 2, 2 to 3, and so on), then `Reconcile`. An upgrade step that has shipped is never edited; fixes go in a new step. The template only ever gains keys.

**3. Old servers can damage newer saves.** During an update, a player whose save was upgraded on a new server can join an old server, which then saves the data in the old layout. Rule: if a save's version is newer than the code knows, do not save it, and ask the player to rejoin. Publish save-layout changes with "Migrate to latest update".

**4. Studio and the live game share one DataStore.** Once the game is public, a Studio playtest with test cash or a broken upgrade step writes to real player data. Use a separate store name in Studio (checked with `RunService:IsStudio()`).

**5. The project file only holds scripts.** `default.project.json` maps only ReplicatedStorage, ServerScriptService and StarterPlayerScripts. The axe tools, plot model, tree model and rack model have nowhere to live, and anything built by hand in Studio is lost on the next sync. Fix: map `ServerStorage` to an `assets/` folder of committed model files, and have code build the plot layout from config. A fresh clone plus a sync must rebuild the whole place.

**6. Nothing can check a "done when".** The repo has no tests. A simple option is self-check scripts that run on server start in Studio and stop with an error if a check fails. They would cover the money and heat maths, each save-upgrade step (using one stored example save per version), and request checks (cost, distance, ownership, rate limit).

**7. Plots must be assigned from v0.1, not v0.4.** If v0.1 builds one plot in a fixed place, every server handler has to be rewritten for the shared map in v0.4. From v0.1, PlotService should give each joining player the first free plot, free it on leave, and do all ownership checks through it.

**8. The doc disagrees with itself on the leaderboard.** Page 2 ranks by cash; page 4 ranks by "total compute", which is not defined anywhere. Cash is a poor ranking: spending lowers it and prestige resets it.

**9. ProfileStore already does some of what the doc asks for.** It saves automatically, locks sessions and saves on shutdown. The doc's 60-second autosave setting and "handle BindToClose yourself" become dead code. ProfileStore should be a server-only package, so clients never receive it.

**10. Racks are stored twice.** Racks are counted in `items` and placed in `placements`. A sell that updates one and not the other makes income differ from what is on the plot. Pick one source of truth.

**11. Some "done when" checks cannot fail or cannot be checked.** With the doc's numbers, the starting Diesel Generator powers 5 Basic Racks, so the power wall arrives at the 6th rack, under a minute in. "Within 5 minutes" always passes. The useful question is whether players *understand* the wall. v0.4, the public release, has no "done when" at all.

**12. Nobody can see bugs in live servers.** Studio only shows local Output. The plan needs labelled log lines, warnings for load failures and save upgrades, counts of rejected requests, and debug commands limited to the owner.

**The main trade-off the plan accepts:** the doc wants small, frequent updates, but the save layout has to be stable from the first public release. The plan resolves this by allowing free save wipes before v0.4 (private tests only) and adding an upgrade step for every change after it.

## Goals vs. Non-Goals

* **In-Scope Goals:**
  * Foundations (v0.0), then v0.1 to v0.4 broken into tasks, each with a save-layout change and test steps.
  * A save layout and upgrade chain that is safe for public players from v0.4.
  * Self-checks and logging good enough to find bugs in live servers.
  * v0.5 to v1.0 as outlines with "done when" checks and expected save-layout changes.
* **Out-of-Scope Non-Goals:**
  * Detailed tasks for v0.5 to v1.0.
  * Final numbers for land, trees, wood or prestige (set in playtests).
  * A full test framework (TestEZ or Jest-Lua). Self-check scripts come first.
  * Frameworks such as Knit, Fusion or React, a quest engine, or a big-number library.
  * Developer products and daily rewards.

## Alternatives Weighed

* **Plain DataStoreService with our own session locking, or DataStore2:** rejected by author. ProfileStore already handles locking, autosave and shutdown saves.
* **Our own autosave loop or BindToClose save alongside ProfileStore:** rejected. ProfileStore does both, and doing them twice risks overwriting data.
* **Writing scripts directly in Studio through MCP (the doc's suggested first prompt):** rejected by author. The repo is the only source, synced by Argon/Rojo.
* **Detailed tasks for every version up to v1.0:** rejected by author. Later numbers depend on playtests.
* **Paying wood out as cash the moment a tree falls:** rejected by author. Wood is kept and sold at a stand, which leaves room for wood as a building material later.
* **Cross-server leaderboard (OrderedDataStore) at v0.4, and ranking by cash or income per second:** rejected by author. Ranking is by lifetime earnings in the in-game player list.
* **Converting bought floor-space expansions into cleared tiles at v0.3:** rejected by author. Only private testers would have such saves; they are wiped before v0.4 instead.
* **Saving calculated values (income, rates, prices):** rejected. Save counts only, and calculate the rest.
* **Number keys with gaps in `placements`, and a list for `clearedTiles`:** rejected. They can lose entries or hold duplicates.
* **Renaming the DataStore to change the save layout after v0.4:** rejected. It wipes every player's progress.
* **Freezing the save layout before v0.4:** rejected. It blocks tuning during private playtests.
* **Trusting the client for prices, chopping or tree choice:** rejected. The server owns every number.
* **One remote for every action:** rejected. It makes checks per action harder. Keep the doc's five remotes.
* **One part per tile, or trees built from many parts:** rejected. Part count matters on mobile.
* **A timer per tree for regrowth:** rejected. The default is no regrowth.
* **Maps saved only inside the place file:** rejected. A sync from the repo would delete them.
* **A single tutorial step number:** rejected. Tutorial steps fire on events (power runs out, first overheat), not in order, so keep one flag per step as the doc says.

## Key Decisions & Staging for Next Steps

### Decisions table (defaults accepted by author)

| Decision | Choice |
| --- | --- |
| Shared zone layout | Fixed plots that border each other in one forest |
| Chopping others' trees | Own plot only |
| How chopping works | Click-to-swing axe tool. One server `ChopRequest`; the server picks the nearest tree on the player's own plot. Prompt fallback for mobile only if playtests show it's needed (a tap already triggers the tool). |
| Wood use | Kept, then sold for cash at a stand on the player's plot |
| Trees regrow | No, until prestige |
| Server size | 6 players |
| Prestige threshold | $1M × 3^prestige |
| Monetisation | Game passes only at v1.0 |
| Code source | Repo `src/`, synced by Argon/Rojo |
| Player data | ProfileStore, server-only package |

### Open questions for the author

* **A. (Decided) Wipe tester saves before v0.4.** v0.1 to v0.3 are private tests, so no public save will ever contain bought expansions. The store is renamed once before v0.4, and the upgrade chain starts at the first public save layout. The save layout needs no expansions field beyond what v0.1 to v0.2 use.
* **B. (Decided) Leaderboard ranks lifetime earnings, in the in-game player list only.** No cross-server board at v0.4, so no extra DataStore load. `lifetimeEarned` is an all-time total that prestige never resets; v0.6 decides whether the prestige threshold counts all-time earnings or earnings since the last prestige (which would need its own field).
* **C. (Decided) Offline earnings at a reduced rate, upgradable through skills.** On join, the player gets `Config.OfflineRate` (starting at 20%) of their income per second, with heat efficiency applied, for each second they were away. Only the first `Config.OfflineMaxHours` (starting at 8) hours away count. Revenue-branch skill nodes raise both the rate and the hour limit (v0.7). Time away comes from the server clock only (`os.time()`); a negative gap counts as zero. Offline earnings count toward `lifetimeEarned`.
* **D. (Decided) Wood is kept and sold at a stand.** Felled trees add to a saved `wood` count; the player sells it at a stand on their own plot. The server checks the sale (own plot, within reach of the stand, amount ≤ wood held). This keeps the door open for wood as a building material later.

### Plan

Every version uses the same headings: Tasks, Save-layout change, Done when.

#### v0.0 Foundations (before any gameplay)

Tasks:
* 0.0-T1 Publish the place, turn on Studio access to API services, set the place's max players to 6 (a Studio setting outside the repo; add it to the release checklist).
* 0.0-T2 Add ProfileStore under `[server-dependencies]` in `wally.toml` and run `wally install`. If it is not on the Wally index, copy its source into `src/Server`. Commit `wally.lock`.
* 0.0-T3 Project file: map `ServerStorage` to `assets/`, set Workspace streaming explicitly, and confirm a sync works with the package folders present.
* 0.0-T4 Delete `src/Shared/Hello.luau`. Add `src/Shared/DataCenterConfig.luau` from the doc's appendix, with load-time checks (every item has an id, category and cost; no duplicate ids). Remove `AutosaveInterval`.
* 0.0-T5 DataService on ProfileStore: separate Studio store name; load, upgrade steps in order, then `Reconcile`; refuse to save a save that is newer than the code; kick with "please rejoin" on load failure; loud warning when Studio falls back to ProfileStore's mock store.
* 0.0-T6 Save layout v1, settled now: `version`, `cash`, `lifetimeEarned`, `items` (counts, never removed), `placements` (string slot keys relative to the plot), `clearedTiles` (set), `tool`, `prestige`, `skillPoints`, `skills`, `tutorialDone`, `lastSeen` (server time in seconds, written on every save) for offline earnings.
* 0.0-T7 Remotes declared in one place; every handler checks argument types and item ids first, has a per-player rate limit, and runs inside `pcall`. Never call the client and wait for an answer.
* 0.0-T8 Logging: a label per service (`[DC][Data]`), warnings with UserId and save version, rejected-request counts printed once a minute.
* 0.0-T9 Self-check scripts that run on server start in Studio, and debug commands (give cash, load example save, reset plot, skip tutorial) limited to the owner's UserId.

Done when: a fresh clone plus a sync rebuilds a running place, and the self-checks pass.

#### v0.1 Core loop (private test)

Tasks:
* 0.1-T1 PlotService: assign the first free plot of `Config.MaxPlots` on join, free it on leave, all positions relative to the plot origin, rebuild the plot from saved data. A message for a 7th player when no plot is free.
* 0.1-T2 Placeholder parts for racks; racks auto-placed in the lowest free slot.
* 0.1-T3 EconomyService: income every second (efficiency fixed at 1 until v0.2), `lifetimeEarned`, cash shown in the HUD (leaderstats switches to lifetime earnings in v0.4).
* 0.1-T3b Offline earnings on join: min(seconds away, `Config.OfflineMaxHours` × 3600) × income per second × `Config.OfflineRate`, shown in a "While you were away you earned $X" popup. Self-check covers a zero gap, a negative gap and a gap longer than the hour limit.
* 0.1-T4 `ShopRequest` buy and sell (sell removes the most recently placed unit of that item); `placements` is the one source of truth for racks.
* 0.1-T5 `StateUpdate` every second; HUD with cash and income (one decimal when under $10/s).
* 0.1-T6 Shop UI with tap targets of at least 44 px and a clear message for each refusal ("Not enough cash", "No free slot").
* 0.1-T7 Self-checks: income maths, buy/sell, forged requests.

Save-layout change: none (v1 from Foundations).

Done when: cash goes up; leave and rejoin and the values match; stopping the server right after a purchase loses nothing; a second session for the same player is refused; forged requests (wrong type, unknown item, too expensive) are refused and logged.

#### v0.2 Power and heat

Tasks:
* 0.2-T1 Generators and cooling placed along the plot walls, 12 per category.
* 0.2-T2 Hard power check on buying a rack; refuse with "Not enough power".
* 0.2-T3 Block selling a generator if the racks would need more power than is left ("Racks need this power").
* 0.2-T4 Overheat: income × cooling ÷ heat, floor 20% (already in `ComputeStats`).
* 0.2-T5 Red rack lights and a HUD warning that always shows the text "running at 63%", not only the colour.
* 0.2-T6 Selling refunds 50%.
* 0.2-T7 Self-checks for the efficiency floor and the power checks.

Save-layout change: none (counts already cover generators and cooling).

Done when: 2 or 3 testers who are given no instructions each say, at the power wall and at the first overheat, what they need to buy next.

#### v0.3 Forest and deforesting

Tasks:
* 0.3-T1 Tile grid built by code from config with a fixed seed; starting clearing of at least 6 to 8 rack slots, so players hit the power and heat walls before running out of slots.
* 0.3-T2 Trees as one model each, from committed model files; tougher trees on outer tiles.
* 0.3-T3 ForestService: tree health, `ChopRequest` checked for distance, cooldown, plot ownership and tool tier.
* 0.3-T4 Axe tools (Hand Axe, Steel Axe, Chainsaw) added to config as a Tool category with cost, damage and cooldown; Harvester left for later.
* 0.3-T5 Wood: felled trees add to `wood` (shown in the HUD); a sell stand on each plot built by code, with a `ShopRequest("sellWood")` checked for plot ownership, distance to the stand and amount held; wood value per tree in config.
* 0.3-T6 Cleared floor built as one part per plot or per row, not one per tile.
* 0.3-T7 Remove bought floor-space expansions from config and the shop.
* 0.3-T8 Chopping feel: hit sound, wood chips, tree tipping over, "tile cleared" pop.

Save-layout change: `clearedTiles` starts being used; `wood = 0` added to the template (`Reconcile` fills it in for existing tester saves). No upgrade step from bought expansions: tester saves are wiped before v0.4 (0.4-T7).

Done when: every feel item in 0.3-T8 is present; the first tile clears in about 20 seconds or less with the Hand Axe; testers keep chopping after they have the slots they need.

#### v0.4 Tutorial and shared zone (first public release)

Tasks:
* 0.4-T1 Shared forest map of 6 fixed plots built by code.
* 0.4-T2 Refuse and log any chop or build on another player's plot.
* 0.4-T3 Tutorial: step 1 is "Place your first server" (the plot starts with a clearing, so chopping first only delays income); highlight the Shop button rather than opening the shop over a phone screen; steps 3 to 5 fire on events; "Skip" skips the whole tutorial; one flag per step in `tutorialDone`.
* 0.4-T4 Leaderboard: lifetime earnings shown in `leaderstats` (whole numbers, formatted). Fix the design doc's p.2 and p.4 to match.
* 0.4-T5 `AnalyticsService` events for each tutorial step and for where cash comes from and goes.
* 0.4-T6 Mobile pass: HUD clear of the Roblox top bar, every tap target at least 44 px.
* 0.4-T7 Rename the store once to wipe tester saves, then freeze the live store name; from now on, save-layout changes need upgrade steps.
* 0.4-T8 Release checklist: publish with "Migrate to latest update", max players set to 6, tag `v0.4.0`, add the tag and place version to `docs/CHANGELOG.md`.

Save-layout change: first public layout. Store one example save for the upgrade self-checks.

Done when: the tutorial completes on a phone and on PC; a local test with 2 to 6 players shows no errors; a cross-plot chop is refused and logged; rejoining lands on a different plot with the base intact; a forced shutdown loses no data; every tap target is at least 44 px on a small-phone emulator.

#### v0.5 to v1.0 (outlines)

| Version | Scope | Done when | Expected save-layout change |
| --- | --- | --- | --- |
| v0.5 Water leaks | Leak timer per plot, fix prompt, cash reward; no leaks while away from the plot or idle (`Player.Idled` plus distance check) | A leak can be noticed and fixed by a tester without help, and never fires while idle | None expected |
| v0.6 Prestige | Reset for a lasting income boost and skill points; threshold $1M × 3^prestige | A tester who prestiges reaches their old income faster than the first time | List which fields survive prestige (tutorial flags, skills, stats) |
| v0.7 Skill tree | Three branches, UI, respec; Revenue branch includes nodes that raise the offline earnings rate and the offline hour limit | Testers pick different builds | `skills` keys per node |
| v1.0 Polish and passes | Sounds, particles, mobile pass, game passes (2x cash, faster axe, extra auto-chopper), badges | To be set at the v0.4 review | None for passes (checked with `UserOwnsGamePassAsync`) |

### Unverified

Reviewers stated these from memory; check them before relying on them: the ProfileStore package name on the Wally index, ProfileStore's current API and autosave interval, whether Argon fails on a `$path` that doesn't exist yet, and current DataStore limits.
