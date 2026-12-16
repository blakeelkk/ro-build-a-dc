# Goldfish Review Report: Implementation Readiness (Stage 9)

**Target:** `C:\Users\Dee\BuildADataCentre\docs\designs\build-a-data-center-v0.4.md` (lines 480-820: "Detailed Implementation Plan" and "Verification Plan")

**Verdict: Not ready to implement.** After removing duplicates there are 3 Blockers, 20 Majors and 7 Nits. Most of the gaps are decisions the plan leaves to whoever builds it: how modules connect, how the client finds things in the world, and how the tests run.

## Reviewer Status

| Reviewer | Status | Raw counts (before deduplication) |
| --- | --- | --- |
| `egm-implementation-readiness` | completed | 3 Blocker, 11 Major, 8 Nit |
| `egm-codebase-details` | completed | 0 Blocker, 19 Major, 8 Nit |
| `egm-style` | completed | 0 Blocker, 3 Major, 14 Nit |

**Not verified by any reviewer:** ProfileStore's real Wally package name, version and API names (`GetAsync`, `StartSessionAsync`, `OnSessionEnd`, the before-save hook, how `Reconcile` handles nested tables, how mock mode is detected), and how Wally and Argon treat empty package folders. Findings that depend on these are marked "(unverified API)".

---

## Blockers

### B1. The self-checks have nothing they can call
* **Reviewer lens:** implementation-readiness, codebase-details
* **Where:** File 16 (L678-701): "buy and sell on a fake save table", "never touch the DataStore", "(v0.4) each fixture ... passes `Reconcile` and `repair`". Compare file 11 (L601-606), file 12 (L620-634) and file 10 (L582).
* **Problem:**
  * Every buy, sell and repair function takes a `player`.
  * Each one reads the save through `DataService.get(player)` and creates or destroys Workspace parts.
  * The buy path lives inside a remote handler.
  * No function takes a plain data table, so the "fake save table" checks have nothing to call.
  * `Reconcile` is a method on a ProfileStore profile, so it can't run on a fixture table (unverified API).
* **Fix:**
  * Name a data-only layer with its file path and signatures, for example `Inventory.buy(data, itemId) -> (ok, reason)`, `Inventory.sell(data, itemId)`, `Inventory.repair(data)` and `Inventory.reconcile(data, template)`.
  * Have PlotService and EconomyService call that layer and then update parts.
  * State that SelfChecks calls only this layer.
  * Also state in file 16 that it prints `[DC][SelfChecks] all passed`. L797 waits for that line, but no file says it is printed.

### B2. The client has no contract for finding its tutorial text, tutorial targets or stand
* **Reviewer lens:** implementation-readiness, codebase-details
* **Where:**
  * File 14 (L667): "The seven step ids, in order, with their popup text, live in this file"
  * File 22 (L763): "shows that step's popup text", "the arrow points at the nearest tree on the player's plot ... at their stand"
  * File 20 (L748): "'Sell wood' button appears when the player is near their stand"
  * File 20 (L749): "reads only `StateUpdate`, never parts in the Workspace"
  * File 3 (L501): StreamingEnabled
* **Problem:**
  * The popup text lives in a module under ServerScriptService, which is never sent to clients. `TutorialStep` sends only the step id.
  * To point the arrow, or to show the Sell button near the stand, the client has to search the Workspace. L749 forbids that.
  * With StreamingEnabled on, the tree or stand may not have streamed to the client at all.
  * No instance names, attributes or `StateUpdate` fields say where the player's plot, stand or trees are.
* **Fix:**
  * Move the step table (id, text, target kind) into `DataCenterConfig`, or send `{ id, text, targetPosition }` in `TutorialStep`.
  * Add the plot index and the stand position to `StateUpdate`, or use a ProximityPrompt on the stand.
  * Specify the Workspace tree, for example `Workspace.Plots.Plot<n>` with an `OwnerUserId` attribute, `Trees/<x,y>_<i>` and `Stand`.

### B3. Nothing puts players on their plot, and the plot layout has no coordinates
* **Reviewer lens:** implementation-readiness, codebase-details
* **Where:** File 6 (L530): "`PlotOrigins` (6 positions in a 3 × 2 layout)". File 11 (`claim`/`build`). File 17 (L712-719). Verification build (L796) syncs into an empty place.
* **Problem:**
  * There is no SpawnLocation, no ground outside the plots and no `CharacterAdded` handler.
  * Players spawn at the default point and can't reach their trees (`ChopRange` 10) or their stand (`StandRange` 12) without being told where to walk.
  * ForestService "gives the axe on each spawn" also needs a `CharacterAdded` hook, and Main doesn't list one.
  * These values are missing:
    * the `PlotOrigins` coordinates;
    * the plot spacing;
    * the positions of the wall slots (`p1`-`p12`, `c1`-`c12`);
    * the v0.1 positions of the rack slots (`r1`-`r32`);
    * the stand position.
* **Fix:**
  * Give exact origin coordinates, plus formulas for each slot's position relative to the plot.
  * Add a per-plot spawn, for example `PlotService.claim` sets `player.RespawnLocation`, or a `CharacterAdded` handler moves the character.
  * Say what ground exists outside the plots.

---

## Major

### M1. In v0.1, heat already lowers income, though the plan says v0.1 has no heat
* **Lens:** implementation-readiness
* **Where:** File 6 (L528) gives servers the design doc's heat values. File 6 (L542): "`ComputeStats` ... unchanged maths". File 12 (L618): "adds income × efficiency". This contradicts L264: "v0.1 has no heat, so efficiency is always 1".
* **Problem:** The Box Fan gives 5 cooling. Six Basic Servers make 6 heat, so v0.1 income drops.
* **Fix:** Add a switch such as `Config.HeatEnabled = false` until v0.2 and say where it is read, or fix efficiency at 1 in EconomyService until v0.2.

### M2. Modules require each other in loops, and startup is undefined
* **Lens:** implementation-readiness, codebase-details
* **Where:**
  * File 12 (L617): the stats cache is "cleared by every `PlotService` add and remove function"
  * File 12 (L633) calls ForestService, and file 13 (L649) calls PlotService
  * File 17 (L711): "Start each service"; L716 and L718 call `EconomyService.join` and `TutorialService.join`
* **Problem:**
  * PlotService and EconomyService require each other, and so do ForestService and PlotService. In Luau, requiring a module that is still loading raises an error.
  * No service defines `init`, `start` or `join` signatures.
  * ForestService is missing from both the join order and the leave order.
  * These also change data outside add/remove, so the stats cache goes stale after them: `repair`, `clearTile`, `/loadsave`, `/resetplot`, tool purchases and offline earnings.
* **Fix:**
  * Give every service the same interface: `init()`, `start()`, `join(player, data)`, `leave(player)`.
  * Fix the start order.
  * Set one rule for calls that go the other way, for example PlotService fires a `Changed` BindableEvent that EconomyService listens to. Or drop the cache, since the per-second recompute is cheap.

### M3. The `DataService.load` return value and the edge cases on join are missing
* **Lens:** implementation-readiness, codebase-details
* **Where:** File 10 (L576-589), file 17 (L712-719).
* **Problem:**
  * It doesn't say what `load` returns after it kicks a player, or that Main must stop the join steps when it does.
  * A player can leave while `StartSessionAsync` is still running. The session that starts afterwards is never ended, so it stays locked, and `claim` runs for a player who has gone.
  * `PlayerRemoving` can fire before join finishes.
  * It doesn't say that a nil result from `GetAsync` means a new player.
  * In Studio the fallback "returns an unsaved table", but `get` returns `profile.Data` and `release` ends a session that doesn't exist.
  * It doesn't say whether a too-new save in Studio also falls back.
  * `profile:AddUserId` is never called (unverified API).
* **Fix:**
  * Write the signature as `load(player) -> profile?`.
  * Pass a cancel callback that returns true once the player has left, and end the session if the player left during the wait.
  * Main stops the join steps when `load` returns nil.
  * `release` copes with a player who only partly loaded.
  * Give the Studio branch for each failure case.

### M4. `lastSeen` is only set when the player leaves
* **Lens:** codebase-details, implementation-readiness
* **Where:** File 10 (L588) vs Technical Plan L268 ("set on every save and on leave"). File 6 `OfflineEarnings` (L543).
* **Problem:**
  * A crash that skips `release` leaves `lastSeen` stale.
  * No rule covers `lastSeen == 0`. A repaired save or a fixture with items would be paid a full 8 hours.
* **Fix:** Also set `lastSeen` in the profile's before-save hook (unverified API). State that `lastSeen == 0` means no offline earnings.

### M5. Slot order is undefined for tile keys
* **Lens:** implementation-readiness, codebase-details
* **Where:** File 11 (L599-604): "lowest free slot", "highest slot", "lowest-numbered rack".
* **Problem:** In v0.3 the keys become `"x,y"` strings. Sorted as text, `"10,1"` comes before `"2,1"`, and no row or ring rule is given. Placing, selling and repair all depend on this order.
* **Fix:** Define one sort, for example by ring distance from `"4,4"`, then y, then x, as numbers, with numeric suffixes for `r`, `p` and `c` keys. State that `slotsFor` returns keys in that order.

### M6. The repair rule leaves cases open
* **Lens:** implementation-readiness
* **Where:** File 11 (L606): "`repair(player)`: the counts-win rule from the Technical Plan".
* **Problem:**
  * It doesn't cover placement keys that are no longer valid slots, such as `"r1"` keys after the v0.3 key change (L225 relies on repair for this) or racks on tiles that aren't cleared.
  * It doesn't say what happens to the servers in a rack that repair drops.
  * The template's `placements` value isn't given. If the template pre-places the starting generator and fan, `Reconcile` could put them back after the player sells them (unverified API).
* **Fix:**
  * The template's `placements` is `{}`, and repair places the starting items.
  * Delete keys that aren't in `slotsFor` first, and put their servers back into the server-placement pass.

### M7. Selling a rack can remove servers from the wrong rack
* **Lens:** codebase-details
* **Where:** File 11 (L602): "`removeItem` for a rack first removes every server in it". L604 defines `removeServer`.
* **Problem:** If this goes through `removeServer`, it takes servers from the highest-numbered rack that holds that id, which may not be the rack being sold. It also doesn't say whether the server counts in `items` go down.
* **Fix:** `removeItem(rack)` empties that slot's `servers` directly, subtracts each server from `items`, and returns the ids.

### M8. Buying and swapping tools is underspecified
* **Lens:** implementation-readiness, codebase-details
* **Where:** File 12 (L625-626): "checks the player doesn't already own a better tool, then sets `tool`". File 13 (L644). File 20 (L745): "Each item has a Buy and a Sell button".
* **Problem:**
  * "Better" isn't defined.
  * It doesn't say whether rebuying the same tool is refused, or whether tools can be sold.
  * It doesn't say that tools skip `addItem`.
  * It doesn't say how the old Tool instance is removed from the Backpack or Character.
  * `axe_hand` costs 0 but appears in the shop.
  * The load-time asserts (L545) don't check tools for `damage` and `cooldown`.
* **Fix:**
  * Add a `tier` field to tools and refuse with "Already owned" when `tier <= current`.
  * Tools have no Sell button.
  * Write out the swap steps.
  * Add the tool asserts.

### M9. Chopping: effects, refusals and the sequence are wrong or missing
* **Lens:** implementation-readiness, codebase-details
* **Where:** File 13 (L646-656): "At zero: removes the tree ... and plays the hit sound and chip particles". Compare L277 ("Effects only play for plots near the player") and L323 ("checked on the client"). Verification L811.
* **Problem:**
  * Hit effects play only when the tree falls, not on every hit, which breaks the chopping-feel goal.
  * The server plays the effects, but the plan says the client decides distance. No client code shows effects, and no remote carries them.
  * The server only searches the player's own plot, so `chop.notOwner` can never fire. A cross-plot chop returns `chop.noTree`, yet Goals L53 and L811 expect a cross-plot chop to be refused as not-owned.
  * `sellWood` has no refusal when wood is 0.
* **Fix:**
  * On every hit, fire a `ChopFx` remote (tree, felled, tileCleared) and register it in Net.setup.
  * The client plays the effects within N studs.
  * Decide whether `chop.notOwner` is reachable (nearest tree in range is on another plot) or drop it and update L811.
  * Add a `wood.none` refusal.

### M10. Remote rate limits can't express the axe cooldown, and dropped calls return nothing
* **Lens:** codebase-details, implementation-readiness
* **Where:** File 8 (L559-563): `Net.handle(remoteName, limitPerSecond, handler)`, "drops calls over the rate limit". File 13 (L645).
* **Problem:**
  * `ChopRequest` is limited by the tool's cooldown, which changes when the axe is upgraded, but `Net.handle` takes a fixed rate. Nobody is assigned to enforce the cooldown.
  * A dropped `ShopRequest`, a RemoteFunction, returns nil to the client's toast.
* **Fix:** Give ChopRequest a loose Net limit (for example 10/s). Have ForestService check `os.clock()` against `tool.cooldown` and refuse with `chop.cooldown`. Rate-limited RemoteFunction calls return `false, "Too fast"`.

### M11. Forest generation and tree ownership are left to the implementer
* **Lens:** implementation-readiness, codebase-details
* **Where:** File 6 (L531-534): "ring 1: 1 to 2 trees". File 11 (L610): `build` creates the trees. File 13 (L643): health "keyed by tile and index".
* **Problem:**
  * It doesn't say whether the tree count is random or seeded, so the count can change on every rejoin.
  * The distance used for rings isn't named.
  * Tree positions inside a tile aren't given.
  * PlotService builds the trees and ForestService owns their health. Nothing says how ForestService finds the parts, or that tree state is cleared on release and claim.
* **Fix:**
  * Use a fixed rule, for example `Random.new(hash(x, y))`.
  * Use Chebyshev distance from `"4,4"`.
  * Give the offsets of trees inside a tile.
  * Let ForestService build and clear the trees: `ForestService.buildTrees(player, origin)` and `ForestService.release(player)`.

### M12. Cleared ground can't be "one part per row"
* **Lens:** codebase-details
* **Where:** File 11 (L610-611): cleared ground is built "one row at a time", yet `clearTile` "removes its ground cover".
* **Problem:** The cleared tiles in a row can have gaps between them, and a single part per row can't show that.
* **Fix:** Use one part per tile on a base plate per plot, or rebuild a row's merged parts on each clear.

### M13. Analytics calls are underspecified and would exceed the rate limits
* **Lens:** codebase-details, implementation-readiness
* **Where:** File 12 (L636), file 14 (L665).
* **Problem:**
  * No AnalyticsService method, flow type, currency name, transaction type or ending balance is given.
  * Logging an economy event for each source on the 1-second tick floods Roblox's limits.
  * Funnel steps must be logged in order, but `power`, `heat` and `expand` fire out of order and have no step numbers.
  * The value type of the `Earned` leaderstat isn't given.
* **Fix:**
  * Name the calls (`LogEconomyEvent`, `LogOnboardingFunnelStepEvent` or a custom funnel).
  * Batch income into one event per minute or one on leave.
  * Give each step a fixed number.
  * Choose IntValue or NumberValue for `Earned`.

### M14. The ProfileStore dependency isn't pinned, and its API check points to a task that doesn't exist
* **Lens:** codebase-details, implementation-readiness
* **Where:** L482: "Task 0.0-T2 confirms them against the installed package". File 1 (L489): "Add ProfileStore under `[server-dependencies]`". L508 requires `ServerScriptService.ServerPackages.ProfileStore`.
* **Problem:**
  * Task ids exist only in `concepts_brief.md`, which file 25 deletes.
  * No package name, version or alias is given, and the alias sets the module name that L508 relies on.
* **Fix:**
  * Write the exact `wally.toml` line (believed to be `ProfileStore = "lm-loleris/profilestore@<x.y.z>"`; check it).
  * Make the API name check a numbered step inside file 1 or file 10, and say what to do if a name differs.

### M15. Package folder mappings may point at folders that are never created
* **Lens:** codebase-details
* **Where:** File 3 (L503) and `default.project.json` (`Packages`, `ServerPackages` mappings). `wally.toml` has an empty `[dependencies]`. `.gitignore` lines 5-6.
* **Problem:**
  * Wally may not create `Packages/` when there are no shared dependencies.
  * Under fallback 3b, `ServerPackages/` may not be created either.
  * Both folders are git-ignored, so they can't be committed as placeholders.
* **Fix:** Remove the `Packages` mapping, since no shared packages are planned, and remove `ServerPackages` under 3b. Or state the Wally/Argon behaviour after checking it.

### M16. There are no per-version build steps
* **Lens:** implementation-readiness
* **Where:** The whole Detailed Implementation Plan (L480-792). File headers mix versions, for example "(Create v0.0, changed in ...)".
* **Problem:** No step list per version (v0.0 to v0.4) says which file changes land and what must build and pass before the next version starts.
* **Fix:** Add a checklist per version that lists the exact file changes. End each version with a build and self-check gate.

### M17. Verification v0.1 step 4 (same-account second session) contradicts ProfileStore and can't be run
* **Lens:** implementation-readiness, codebase-details, style
* **Where:** L804: "Join from a second Studio client with the same account: the second session is refused". Compare L586: "`OnSessionEnd` ... kicks the player with 'Your data was opened on another server'".
* **Problem:**
  * In ProfileStore the newer session takes over and the older one is kicked (unverified API).
  * Studio test clients are separate test players, so "the same account" can't happen in Studio.
* **Fix:** Expect "the older session is kicked with 'Your data was opened on another server' and no data is lost". Move this check to the published-place test (L816).

### M18. Verification v0.1 step 6 (offline earnings) can't be run
* **Lens:** all three
* **Where:** L806: "Rejoin after changing `lastSeen` with `/loadsave`". File 15 (L674), file 18 (created at v0.4, L722), file 10 (L588).
* **Problem:**
  * `/loadsave` loads fixtures that don't exist until v0.4.
  * `release` overwrites `lastSeen` on leave.
  * `/loadsave` doesn't say whether it re-runs repair, clears the cache and rebuilds the plot.
  * Allowlisted users in live servers could overwrite a real save with a fixture.
* **Fix:**
  * Add `/setlastseen <secondsAgo>` at v0.1, or create a v1 fixture at v0.1.
  * Define what `/loadsave` re-runs afterwards.
  * Make `/loadsave` and `/resetplot` Studio-only.

### M19. Manual checks have no pass condition, and self-checks have no expected values
* **Lens:** style, implementation-readiness
* **Where:**
  * Manual checks: L803 ("nothing is lost"), L811 ("Try a cross-plot chop ..."), L812, L813 ("Shut down the server during play."), L815 ("Check every tap target.")
  * Self-checks, file 16 (L683-700): "`ComputeStats` totals", "the repair rule", "efficiency and its 20% floor"
* **Problem:** The steps say what to do, not what result counts as a pass. The pass conditions already exist in Goals L53.
* **Fix:**
  * Manual checks: state each result, for example "rejoin: cash, items, cleared tiles and wood match the values before shutdown" and "every tap target is at least 44 px on the small-phone emulator".
  * Self-checks: give input and output pairs, for example:
    * `{srv_basic=6, cool_fan=1}` gives efficiency 5/6;
    * heat 100 with cooling 10 gives 0.2;
    * income 100 with a 3-hour gap pays 216,000;
    * a 3-day gap is capped at 28,800 s.

### M20. File 25 deletes `concepts_brief.md`, which the document still cites
* **Lens:** all three
* **Where:** File 25 (L789-792). L23 and Additional Resources (L470) cite `concepts_brief.md`.
* **Problem:**
  * The reason given, "only one copy of the plan", fits `design_draft.md` but not the brief.
  * The other working files in the repo root aren't listed: `critic_report.md`, `comprehension_report.md`, `zoom_out_report.md`, `intermediate_zoom_out_report.md`.
* **Fix:** Keep the brief (move it to `docs/`) or remove the citations. List every working file that is deleted, with its own reason.

---

## Nits

1. **Template gaps** (file 10, L577; file 6, L530-531):
   * `expansions` is missing (v0.1-v0.2).
   * The starting values of `tool` (`"axe_hand"`) and `clearedTiles` (`{["4,4"]=true}`) aren't given.
   * `StartingTiles` is a list but `clearedTiles` is a set; say how one becomes the other.
2. **`buyExpansion`** (L632) lists only `GetExpansionCost`. It also needs the cash check, the `MaxExpansions` cap and its refusal reason, `expansions += 1`, and a rebuild.
3. **Net order and cleanup** (file 8, L559-563 vs L110):
   * Net checks the rate before types, but rule 1 checks types first.
   * Clearing rate windows on leave needs a `PlayerRemoving` hook.
   * Main's leave order (L719) leaves out EconomyService and ForestService.
4. **Debug commands** (file 15, L674-675):
   * `game.CreatorId` is a group id when a group owns the game.
   * `/givecash n` doesn't check n.
   * `/resetplot` doesn't say what it resets.
5. **Server panels** (L609) "turn red while efficiency is below 1", but `build` runs only on join. Name the function that updates them during play and who calls it.
6. **Verification steps missing preconditions:**
   * v0.1 step 1 needs `/givecash` first.
   * L805's command bar must be in Client context.
   * v0.3's "new save" doesn't say how to get one.
   * v0.4 step 3 needs another player holding plot 1.
   * There is no check for the too-new-save kick or the Studio mock-store warning.
7. **Wording** (style):
   * L482 "come from memory": write "unverified; checked by step X".
   * L585 "loud warning": give the `Log.warn` text.
   * L605 "these four functions": name them.
   * L622-625: make the `buy` check order one sentence.
   * L637: write `"power"` as "triggers step `power`".
   * L743: write "Running at <efficiency>%".
   * L726: drop "realistic".
   * L776: the README bullet "Debug commands" is empty.
   * L778: fix "done ... done".
   * L801: write "cash rises by the displayed income each second".
   * L807-808: "uncoached tester sessions" and "chopping-feel checklist" are undefined, and "about 2 minutes or less" is hedged; use hard thresholds.
   * Headings mix "(Create v0.0, ...)" and "(Create, v0.0, ...)".
