# Stage 6: Comprehension Test

Target: `docs/designs/build-a-data-center-v0.4.md` (FeatureRange 1–479, DetailedRange 480–820). Reviewer: egm-comprehension, with no context beyond the target.

## What this proposes

**FeatureRange (1–479):** The document plans the code for a Roblox tycoon from v0.0 to v0.4, the first public release.

* **v0.0** is a foundations step with no gameplay. It fixes the save layout (string slot keys, `lastSeen`, zero counts that are kept, a version number and upgrade steps), assigns each player one of 6 plots, checks every client request on the server, adds labelled logging and refusal counts, and adds self-checks that run only in Studio.
* **v0.1** adds the core loop. Racks and servers are bought separately, and tiered racks limit how many servers they hold and the highest server tier they accept. It also adds income every second and 20%/8-hour offline earnings.
* **v0.2** adds generators, cooling and the overheat slowdown.
* **v0.3** replaces bought floor space with a 7×7 forest grid. You chop trees for wood and sell it at a stand, and each cleared tile opens one rack slot. The $0 start begins here.
* **v0.4** adds a 7-step tutorial run by the server, a 6-player shared server and a lifetime-earnings leaderboard. It also wipes tester saves once by switching to the frozen `DataCenter_live` store.

**DetailedRange (480–820):** A list of about 25 files in build order:

* manifest and project file changes
* the config module
* `Log`
* `Net` (creates the remotes and handles rate limits and pcall)
* `Migrations`
* the Data, Plot, Economy, Forest, Tutorial and Debug services
* self-checks
* server `Main`
* a v1 save fixture
* three client controllers
* README and CHANGELOG updates

It ends with a verification plan for each version.

## How the existing system works, per this document

**FeatureRange:** The repo holds only scripts, which Argon/Rojo syncs into Studio. Anything built by hand in Studio is wiped by the next sync. The design doc PDF defines the rules:

* 5 one-piece rack tiers
* a $30 start with a large clearing
* a save layout whose number keys can have gaps, with no `lastSeen` or wood fields
* a `ChopRequest` that names the tree

There are no tests and no logging. Studio tests and live players would share one DataStore.

**DetailedRange:** The repo currently has:

* `wally.toml`
* a `default.project.json` with `Packages`/`ServerPackages` mappings but no `assets` mapping
* a template `Hello.luau`
* hello-world `Main` scripts on the server and the client

`wally.lock` is said to be tracked but is missing. The design doc's appendix has a `DataCenterConfig` module containing `AutosaveInterval`, expansion helpers and a `ComputeStats`, all of which this plan changes.

## Findings

1. **Major: a second session for the same player.** The Goals for v0.1 say "a second session for the same player is refused", and Verification v0.1 step 4 says the same. But DataService (file 10) handles `OnSessionEnd` (another server took the session) by kicking the player with "Your data was opened on another server". That means the older session loses and the newer one wins. A reader can't tell which behaviour is intended, or which one the v0.1 test should check.
2. **Major: v0.1 verification needs a file that only exists at v0.4.** Verification v0.1 step 6 says "Rejoin after changing `lastSeen` with `/loadsave`". But `/loadsave` loads a fixture from file 18 (`save_v1.luau`), which is only created at v0.4. The document never says how a v0.1 tester sets `lastSeen`.
3. **Major: the tutorial order depends on numbers the document doesn't give.**
   * The document says the steps fire as "chop, sell wood, buy rack, buy server, power, heat, expand".
   * The Diesel Generator's output and the Box Fan's cooling aren't given here, so a reader can't check that the power wall comes before the slot wall.
   * A third server bought into a single full rack gets "No rack space", which triggers no tutorial step, so nothing points the player to clearing land at that point.
4. **Major: the `"x,y"` slot keys have no defined order.** "Lowest free slot", "highest-numbered slot" and the repair rule all depend on an order. From v0.3, rack slot keys are tile keys, and nothing says how they're ordered (row-major, distance from the clearing, string order).
5. **Major: how tools are bought and sold is unclear.** `"buy"` calls `addItem` for "everything else", but `addItem` is only documented for racks, generators and cooling, and tools are stored only in `tool`. The UI gives every item a Sell button, the Tools tab included. Three things are left undefined:
   * selling a tool
   * buying an equal or worse tool
   * how one tool counts as "better" than another
6. **Major: how `lastSeen` gets set on every save isn't explained.** Economy says it is "set on every save and on leave". The detailed plan only sets it in `DataService.release`, and no hook is named for ProfileStore autosaves. After a crash, offline earnings depend on this.
7. **Nit:** who may use debug commands is described three different ways (the Components table, Logging, and NFR/file 15), and only some of them mention `game.CreatorId`.
8. **Nit:** Rule 1 lists the rate limit third, but `Net.handle` applies it first. Both the `ChopRequest` limit ("the axe's cooldown") and ForestService's own cooldown check exist, so it isn't clear which layer enforces the cooldown or how a change of tool updates it.
9. **Nit:** the Components diagram and table leave out `Net`, `Migrations` and `ChopController`.
10. **Nit:** CUJ 1 is labelled "v0.1 to v0.4", but it describes the $0 start, the axe and the tutorial, which only arrive in v0.3 and v0.4.
11. **Nit:** "the client never searches for parts" conflicts with client features that need part positions: the tutorial arrows to a tree or the stand, the "Sell wood" button that appears near the stand, and effects for nearby plots. With StreamingEnabled, those parts may not be loaded.
12. **Nit:** the analytics source names differ: "racks" in Logging, `servers` in file 12.
13. **Nit:** the forest details are loose:
    * "Ring" isn't defined.
    * It isn't said whether ring 1's "1 to 2 trees" is random or fixed per tile.
    * It isn't said whether the starting tile is written into `clearedTiles` on a new save.
    * "Harvester" is undefined.
14. **Nit:** the v0.1–v0.2 expansion cost values aren't given; the document only names the PDF.

The reviewer didn't open the PDF or the repo files, as instructed. Findings 3 and 14 might go away if the PDF were treated as required reading.
