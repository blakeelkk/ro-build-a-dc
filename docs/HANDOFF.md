# Handoff: where the project stands (2026-12-16)

Written so a teammate (or their Claude) can pick up where the last session stopped.
**If you are Claude: read this file, `README.md`, and the two design docs below before changing anything.**

## Read first

| File | What it is |
| --- | --- |
| `README.md` | Setup (Argon, Rokit, Wally), debug commands, save-layout rules, release checklist |
| `docs/designs/build-a-data-center-v0.4.md` | The plan for v0.0 to v0.4, updated to match what was built |
| `docs/superpowers/specs/2026-12-16-manual-placement-design.md` | **The next feature**: the approved design |
| `docs/superpowers/plans/2026-12-16-manual-placement.md` | **Start here**: the step-by-step build plan for it (7 tasks), not started |
| `docs/CHANGELOG.md` | One line per version |
| `docs/Build a Data Center Game Design Doc.pdf` | The original game design (rollout v0.1 to v1.0) |
| `concepts_brief.md` | Brainstorm output; its "v0.5 to v1.0 (outlines)" table is the only plan for later versions |

## House rules

* **Setup gotcha:** run `wally install` before `argon serve`. Without `ServerPackages`, Argon syncs an empty folder over ProfileStore in Studio. Restart Argon after installing.
* **The `.luau` files in git are the only source.** Argon syncs `src/` into Studio one way. Never edit scripts inside Studio and never build parts by hand; the next sync overwrites them. Everything in the world (plots, trees, racks, the stand, the axe, the UI) is built by code.
* **Don't both sync into the same Team Create place at once.** You'd overwrite each other's scripts.
* **Branches and PRs:** work on a `feat/...` branch from `dev`, open a PR into `dev`. Each version so far was one PR (#5 to #9).
* **Commit or push only when the human asks.**
* **Every request is checked on the server.** The client never decides anything (prices, which tree, which slot, ranges).
* **Rules live in `src/Server/Inventory.luau` as data-only functions**, so `SelfChecks` can test them without Studio objects. Services (`EconomyService`, `ForestService`, ...) check argument types, call Inventory, then `EconomyService.changed(player)` rebuilds the plot and sends `StateUpdate`.
* **Every change that adds a rule adds a self-check** (`src/Server/SelfChecks.luau`). A Studio playtest runs them; Output must say `[DC][SelfChecks] all passed`.
* **Save layout:** the store `DataCenter_live` is frozen. v0.4 is **not published yet**, so the layout can still change in place (keep `SaveVersion = 1` and update `src/Server/Fixtures/save_v1.luau`). **Once v0.4 is published**, any layout change needs `SaveVersion + 1`, an upgrade step in `Migrations.luau`, and a new fixture; old fixtures are never edited.

## What's built (all merged into `dev`)

| Version | PR | What |
| --- | --- | --- |
| v0.0 | #5 | ProfileStore saving, 6 plots, rate limits, logging, self-checks |
| v0.1 | #6 | Racks and servers bought separately, servers placed in racks (1.5× when tiers match), income, offline earnings (20%, 8 h cap), HUD, shop, inventory |
| v0.2 | #7 | Generators and cooling (12 each), placing needs spare power, overheat slows income (20% floor) |
| v0.3 | #8 | $0 start, 7×7 tile forest, one rack per cleared tile, axes, wood stand, chop effects |
| v0.4 | #9 | 8-step tutorial (9 with manual placement), `DataCenter_live` store, `Earned` leaderboard, AnalyticsService events, example save, `/loadsave`, `/skiptutorial` |

### Decisions worth knowing (and why)

* **The server picks the tree.** The axe's `Activated` event fires on the server too, so there is no chop remote; the server takes the nearest standing tree on the player's own plot. A client can't name a tree on someone else's plot.
* **Wood is sold with a `ProximityPrompt`** on each plot's stand (works the same on a phone).
* **Leaderboard ranks lifetime earnings** (`Earned`), because cash drops when spent. In-game player list only.
* **Server income goes to analytics once a minute**, not every second: per-second events at 6 players would pass the AnalyticsService rate limit. All analytics calls go through `src/Server/Analytics.luau`.
* **The tutorial's first step waits for `player.Presence == Connected`**, so a phone player watching a pre-roll ad doesn't miss it.
* **The hit sound is a `Sound`, not the Audio API**: a 3D `AudioEmitter` needs `SoundService.DefaultListenerLocation`, which a script can't set.
* **Debug chat commands are Studio only.** In a live server they would write into real saves.

## What's next, in order

1. **Manual placement: built** on branch `feat/manual-placement` (Tasks 1–7 of `docs/superpowers/plans/2026-12-16-manual-placement.md`), not merged yet. Racks are placed by hand on cleared tiles through a preview, sized by tier; servers are placed from a rack panel. Self-checks pass, the nine tutorial steps fire in order, and `/loadsave save_v1` shows power 36 of 45.
   Deviations from the plan, all small:
   * **Cancel is Q, not Escape.** Escape is reserved for the Roblox menu and can't be bound.
   * **The placement click ignores clicks over UI**, so pressing the bar's buttons doesn't also place.
   * **A filled slot shows "Take out" directly** in the rack panel, instead of behind a second tap.
   * **One plan test was fixed.** "fill it" in the racks check put a GPU into a save with no power. It now adds a generator first.

   Not checked yet: the phone emulator (tap targets, `TouchTapInWorld` placement) and gamepad.
2. **Run the v0.4 release checks** that haven't been done. Max Players must be set to 6 and API access turned on in Studio before publishing.
   * A Studio local server with 2 to 6 players.
   * A forced shutdown during play.
   * Rejoining onto a different plot.
   * The tutorial on a small-phone emulator, with every tap target at least 44 px.
3. **Publish v0.4** (README release checklist), then playtest and tune the numbers.
4. **Plan v0.5 to v1.0** (water leaks, prestige, skill tree, polish and game passes). These are the first versions where save layout changes need upgrade steps.

### Known rough edges (small)

* Cash under $10 shows one decimal, so a new player sees "$0.0".
* A newly bought axe goes to the backpack and has to be equipped again.
* On small screens the shop and inventory panels cover the bottom of the HUD.
* Leftover review reports (`*_report.md`) and `concepts_brief.md` sit in the repo root; the design plan says to delete them once the design is final.

## Testing in Studio with Claude (Studio MCP)

What the last session learned driving Studio through the MCP tools:

* **`argon serve` must be running**, and the Argon plugin connected, or Studio runs old code. Check by reading a script's source in Edit mode.
* **Edit-mode tools fail during a playtest.** Stop the playtest first.
* **Server-side `execute_luau` gets its own copies of modules.** For example, `DataService` returns nothing there. Read parts and attributes instead, or drive the game through the real remotes from the Client.
* **Sending a chat command:** from the Client, `task.spawn(function() TextChatService.TextChannels.RBXGeneral:SendAsync("/givecash 100") end)`. The call itself never returns, but the command runs.
* **Swinging the axe:** equip it with `Humanoid:EquipTool`, then `tool:Activate()`, waiting at least 0.4 s between swings. `PivotTo` the character next to a tree first. Swinging blind drifts onto other trees.
* **Selling at a stand:** `prompt:InputHoldBegin()` then `prompt:InputHoldEnd()`.
* **`user_mouse_input` coordinates are GUI coordinates**, which skip the 58 px top bar. Take them from a button's `AbsolutePosition + AbsoluteSize / 2`.
* **Long waits time out.** Keep each client `execute_luau` call under about 20 seconds.
* **Refusal counts print once a minute**, as `[DC][Log] refusals ...`.
* **The Studio save lives in `DataCenter_live_Studio`.** Use `/resetplot` for a fresh player and `/loadsave save_v1` for a mid-game base.
