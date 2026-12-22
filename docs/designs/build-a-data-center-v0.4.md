# Build a Data Center: v0.0 to v0.4 (first public release)

*   **Author:** Dee
*   **Status:** Proposed
*   **Date:** 2026-12-15

--------------------------------------------------------------------------------

## Overview

Build a Data Center is a Roblox tycoon. A player spawns in a forest plot, chops trees and sells the wood, buys racks and fills them with servers that earn money every second, and spends that money on generators and cooling so they can add more. Chopping also clears floor space for more racks. This document plans the code for the first five steps of the design doc's rollout:

| Version | What it adds | Who plays it |
| --- | --- | --- |
| v0.0 Foundations | Project setup, saving, plot assignment, request checks, logging, self-checks | Nobody (no gameplay) |
| v0.1 Core loop | One plot, rack and server shop (racks and servers bought separately), money per second, offline earnings, saving | Private testers |
| v0.2 Power and heat | Generators, cooling, overheat slowdown, selling | Private testers |
| v0.3 Forest | Tile grid, trees, chopping, axes, wood sold at a stand | Private testers |
| v0.4 Tutorial and shared zone | Popup tutorial, 6-player shared forest, leaderboard | **Public** |

v0.5 to v1.0 are outside this document. **v0.5 is now Building** (floors, walls and roofs in three tiers): see `docs/superpowers/specs/2026-12-21-warehouse-building-design.md`; leaks, prestige, the skill tree and polish move later. Where they affect a choice made here (save fields that must survive prestige, offline-earnings settings that skills will raise), that is called out.

Sources: `docs/Build a Data Center Game Design Doc.pdf` (game rules and numbers), `concepts_brief.md` (decisions made during brainstorming), and the author's decisions while drafting this document.

**Where this document changes the design doc** (decided by the author while drafting):

*   **Racks and servers are separate purchases.** The design doc's five tiers (Basic to Quantum) become *servers*. A *rack* is a new item that takes one floor slot and holds servers. Racks and servers each have five tiers. A rack's tier decides how many servers it holds. Any server fits in any rack, but a server in a rack of its own tier earns a bonus, so players gain most by upgrading racks and servers together. Bought servers, and servers from a sold rack, wait in the player's inventory until the player places them. This is in the game from v0.1.
*   **New players start with $0 and a clearing with room for one rack** (from v0.3). The first money comes from chopping and selling wood.
*   **The tutorial follows the gameplay loop:** chop, sell wood, buy a rack, buy a server and place it, repeat until power runs out, learn power, learn heat.

## The Problem

The design doc says *what* each version contains. It does not say how to build it so that later versions don't have to undo earlier ones. Five gaps matter most:

1.  **The save layout in the design doc is not safe for public players.** It has number keys with gaps (which can lose entries when stored), no last-seen time (needed for offline earnings), no wood count, and nothing stopping the starting generator and fan from being handed back after a player sells them. From v0.4, every mistake in the save layout has to be fixed with upgrade code that runs on real players' saves.
2.  **The repo can only hold scripts.** The repo files are the only source; Argon/Rojo syncs them into Studio. Anything built by hand in Studio (plots, trees, axes, the wood stand) is wiped by the next sync unless code builds it or it is committed as a model file. The current project file has nowhere to put model files.
3.  **Building for one plot first means rewriting for six later.** If v0.1 assumes one plot at a fixed position, every handler that checks "is this the player's plot" or places a part has to be rewritten when v0.4 adds the shared 6-plot map.
4.  **Studio tests and live players share saved data.** Once the game is public, a Studio test with debug cash writes to the same store real players use.
5.  **There is no way to check that a version is done.** The repo has no tests and no logging. Live-server bugs are invisible from Studio.

The proposed solution: a Foundations step (v0.0) that settles the save layout, plot assignment, request checks, logging and self-checks before any gameplay, then each version adds its systems on top without changing those foundations.

## Goals

*   **Progress is never lost.** A player's cash, items, cleared land and wood survive leaving, rejoining on a different server, a server shutdown, and a game update. Checked by the v0.1 and v0.4 "done when" tests below.
*   **The save layout is settled before v0.4.** Saves from v0.1 to v0.3 can be wiped (private testers only). From v0.4, every change to the save layout comes with an upgrade step and a stored example save that the self-checks upgrade on every Studio run.
*   **The server owns every number.** Every buy, sell, chop and wood sale is checked on the server for type, cost, distance, plot ownership and rate. A forged request changes nothing and is logged.
*   **A fresh clone rebuilds the game.** Cloning the repo, running `wally install` and syncing into an empty place produces a working game, with no hand-built parts needed.
*   **Each version meets its "done when" before the next starts:**
    *   v0.1: a rack and a server can be bought, the server waits in the inventory until placed, and once placed cash rises, faster when its tier matches the rack's; placing a server in a full rack is refused with its reason; selling a rack sends its servers back to the inventory; values match after leave and rejoin; a server stopped right after a purchase loses nothing; a second session for the same player is refused; forged requests are refused and logged.
    *   v0.2: 2 or 3 testers given no instructions each say what to buy next at the power wall and at the first overheat.
    *   v0.3: a new player with $0 earns enough from wood to buy their first rack and server within about 2 minutes; the first tile clears in about 20 seconds or less with the Hand Axe; hit sound, wood chips, tree tipping over and "tile cleared" pop are all present; testers keep chopping after they have the slots they need.
    *   v0.4: the tutorial completes on a phone and on PC; a 2-to-6-player local test shows no errors; a chop or build on another player's plot is refused and logged; rejoining lands on a different plot with the base intact; a forced shutdown loses no data; every tap target is at least 44 px on a small-phone emulator.
*   **Bugs in live servers can be seen.** Labelled log lines, warnings for load failures and save upgrades, and counts of refused requests appear in the Creator Dashboard's server logs.

## Non-Goals

*   v0.5 to v1.0 features: water leaks, prestige, skill tree, game passes, badges, sound and particle polish beyond the v0.3 chopping feel.
*   Final balance numbers for rack tiers, land tiles, tree toughness, wood value and tool costs. This document puts them in config with starting values; playtests set them.
*   A cross-server leaderboard. The leaderboard is the in-game player list only.
*   A test framework (TestEZ, Jest-Lua). Self-check scripts that run in Studio come first.
*   Frameworks or libraries other than ProfileStore (no Knit, Fusion, React, big-number library or quest engine).
*   Developer products and daily rewards.
*   Upgrading v0.1 to v0.3 tester saves. They are wiped once before v0.4.

## Open Questions

*   **ProfileStore on Wally** (settled in v0.0): `lm-loleris/profilestore@1.0.3`, published by its author, realm `server`. The names used here (`New`, `StartSessionAsync` with a `Cancel` option, `Reconcile`, `AddUserId`, `OnSessionEnd`, `EndSession`, `DataStoreState`) were checked against the installed package. Its bundled test script is not synced, because the package's own project file maps only the module.
*   **Argon and missing folders** (settled in v0.0): Wally creates no `Packages` folder when there are no shared dependencies, so that mapping was removed.
*   **Upgrading a rack**: racks are placed automatically and new servers go into the lowest rack with room. A player who buys a better rack has no way to move servers into it except selling them (50% back) and buying again. Watch for this in the v0.1 and v0.2 playtests; a "move servers to best racks" action can be added if it hurts.
*   **Rack and server balance**: the rack tiers and the split of the design doc's rack prices between racks and servers are new. The starting values in config are guesses for the v0.1 and v0.2 playtests.

## Critical User Journeys (CUJs)

### CUJ 1: First session (v0.1 to v0.4)

*   **Given**: A new player with no save joins a server with a free plot. They have $0, a Diesel Generator, a Box Fan, a Hand Axe, and a clearing with room for one rack.
*   **When**: They follow the tutorial: chop a tree, sell the wood at the stand, buy a Small Rack, buy a Basic Server, keep chopping and buying servers until power runs out, buy a generator, hit their first overheat, buy cooling, and clear more land when their slots are full.
*   **Then**: Each tutorial step shows once, when its condition happens. Cash rises every second once a server is running. Every refusal (not enough cash, no rack space, needs a better rack, not enough power, no free slot) shows its reason. Leaving and rejoining keeps everything, and the tutorial steps already seen don't repeat.

### CUJ 2: Coming back after time away (v0.1 onward)

*   **Given**: A player left 3 hours ago earning $100 per second at full efficiency.
*   **When**: They rejoin.
*   **Then**: They receive 3 × 3600 × $100 × 20% = $216,000, shown in a "While you were away" popup, added to cash and to lifetime earnings. Had they been away 3 days, only 8 hours would count.

### CUJ 3: Chopping and selling wood (v0.3 onward)

*   **Given**: A player has a Hand Axe and trees on an uncleared tile next to their clearing.
*   **When**: They swing at a tree until it falls, repeat for every tree on the tile, then walk to their wood stand and sell.
*   **Then**: Each fallen tree adds wood. When the last tree on a tile falls, the tile clears and its rack slot opens. Selling at the stand turns wood into cash. Swinging at a tree on someone else's plot, or selling from across the map, does nothing and is logged.

### CUJ 4: Shared server (v0.4)

*   **Given**: 6 players are on one server, each on their own plot in the shared forest.
*   **When**: A player walks onto a neighbour's plot and tries to chop or build; a seventh player tries to join; a player leaves and rejoins on another server.
*   **Then**: The chop or build is refused. The seventh player can't get in, because the server holds 6 players; if a plot is somehow not free, they see a message instead of a broken plot. The rejoining player gets whatever plot is free on the new server, built from their save.

### CUJ 5: Game update while players are online (v0.4 onward)

*   **Given**: A new version changes the save layout and is published with "Migrate to latest update".
*   **When**: A player's save is upgraded on a new server, then they land on a server still running the old version.
*   **Then**: The old server sees a save version it doesn't know, doesn't save over it, and asks the player to rejoin.

## Technical Plan (Architecture)

### Rules every part of the code follows

1.  **The server owns every number.** Clients only show state and send requests. Every request is checked on the server, in this order: argument types, item id known, rate limit, plot ownership, distance, cost or power. The first failed check stops the request, sends back its reason, and adds one to the refusal count for that reason.
2.  **Repo first.** All code lives in `src/`. Argon/Rojo syncs it into Studio. Every part in the game (plots, slots, trees, racks, generators, cooling units, the wood stand, axes) is built by code from config, as placeholder parts. Nothing is built by hand in Studio.
3.  **Positions are relative to the plot.** Saved data names slots and tiles by keys local to the plot (for example `"r5"` or `"3,4"`), never by world position. A player who rejoins gets whatever plot is free and their base is built there.
4.  **Only one code path changes saved data per kind of change.** Every buy, sell, chop, wood sale and tutorial flag goes through one function in the owning service. Each function makes all its changes to the save table without yielding in between, so a save can never capture half a change.

### Where the code lives

The project file maps the repo folders into the game like this (new mappings in **bold**):

| Repo folder | Game location | Holds |
| --- | --- | --- |
| `src/Shared` | `ReplicatedStorage` | `DataCenterConfig` (balance numbers and shared maths) |
| `src/Server` | `ServerScriptService` | `Main` script, services, `Inventory`, logging, self-checks |
| `ServerPackages` | `ServerScriptService.ServerPackages` | ProfileStore (server only, never sent to clients) |
| `src/Client` | `StarterPlayer.StarterPlayerScripts` | Client `Main` script, UI and tutorial controllers |

### Components

```text
                         ReplicatedStorage
                 ┌──────────────────────────────┐
                 │ DataCenterConfig  Remotes/   │
                 └──────────────┬───────────────┘
            reads config        │        fires / invokes remotes
   ┌────────────────────────────┼───────────────────────────────┐
   │ SERVER (ServerScriptService)                CLIENT (each player)
   │                                                             │
   │  Main ── boots services, PlayerAdded/Removing                │
   │   │                                                         │
   │   ├─ DataService ── ProfileStore ── DataStore               │
   │   │    load → version check → upgrades → Reconcile → repair │
   │   ├─ PlotService ── plot slots, tile grid, building parts,  │
   │   │    owned items (adds/removes keep items+placements      │
   │   │    in step)                                             │
   │   ├─ EconomyService ── 1 s income tick, shop checks,  ◄──── ShopRequest  ─── UIController
   │   │    power/heat, offline earnings, leaderstats      ────► StateUpdate  ──► UIController
   │   ├─ ForestService (v0.3) ── trees, chopping, axes,   ◄──── Tool.Activated ─ axe Tool
   │   │    wood, wood stand                       ◄──── ProximityPrompt ─ wood stand
   │   ├─ TutorialService (v0.4) ── step triggers, flags   ────► TutorialStep ──► TutorialController
   │   │                                                   ◄──── TutorialSkip
   │   ├─ DebugService ── owner-only commands                   │
   │   ├─ Log ── labelled log lines, refusal counts             │
   │   └─ SelfChecks (Studio only) ── run on start              │
   └─────────────────────────────────────────────────────────────┘
```

| Component | Version | Job |
| --- | --- | --- |
| `DataCenterConfig` | v0.0 | Every balance number and item, plus shared maths: `ComputeStats`, `FormatNumber`, offline earnings, slot counts. Checks itself on load (unique ids, every item has a category and cost). |
| `Main` (server) | v0.0 | Creates the `Remotes` folder, starts each service in order, connects player join and leave, runs self-checks in Studio. |
| `DataService` | v0.0 | Loads and saves player data through ProfileStore. Owns the save layout, the version check, upgrade steps and the load-time repair. |
| `PlotService` | v0.0 to v0.4 | Gives each player a free plot and frees it on leave. Owns slot keys, the tile grid (v0.3), building parts, and the add/remove functions for owned items. |
| `EconomyService` | v0.1 to v0.4 | The income tick, buy and sell checks, power and heat, offline earnings, `StateUpdate`, and leaderstats. |
| `ForestService` | v0.3 | Tree health, chop checks, axe tiers, wood count, wood stand sales, clearing tiles. |
| `TutorialService` | v0.4 | Decides when each tutorial step fires, saves which steps have been seen, handles skip. |
| `DebugService` | v0.1 | Chat commands (give cash, offline time, reset plot; load example save and skip tutorial in v0.4). Studio only through v0.4. |
| `Log` | v0.0 | `Log.info/warn(service, message, fields)` with a `[DC][Service]` label; refusal counters printed once a minute. |
| `SelfChecks` | v0.0 onward | Assert-based checks run on server start in Studio only. A failure stops the server with the check's name. |
| `Main` (client) | v0.1 | Starts `UIController` and (v0.4) `TutorialController`. |
| `UIController` | v0.1 to v0.4 | HUD, shop, refusal messages, overheat warning, offline-earnings popup, wood count and sell button. Shows only what `StateUpdate` sends. |
| `TutorialController` | v0.4 | Shows the popup and arrow for the step the server sends; sends skip. |

### Saved data

One ProfileStore profile per player, keyed by UserId. The store name comes from config and depends on where the game runs:

| Where | Store name |
| --- | --- |
| Studio | `Config.DataStoreName .. "_Studio"` |
| Live game, v0.1 to v0.3 | `DataCenter_test` |
| Live game, v0.4 onward | `DataCenter_live` (frozen; renaming it would wipe every player) |

Switching from `DataCenter_test` to `DataCenter_live` at v0.4 is the planned wipe of tester saves.

**Save layout (the ProfileStore template):**

| Field | Type | From | Notes |
| --- | --- | --- | --- |
| `version` | number | v0.0 | Save layout version. 1 until v0.4; v0.4 publishes as 1 in the new store. |
| `cash` | number | v0.0 | Starts at `Config.StartingCash`: $40 in v0.1 to v0.2 (enough for an Open Frame Rack and a Basic Server), $0 from v0.3. |
| `lifetimeEarned` | number | v0.0 | All-time total, never reset (prestige in v0.6 doesn't reset it). Includes offline earnings. Shown on the leaderboard. |
| `lastSeen` | number | v0.0 | Server time (`os.time()`) when the player was last seen. 0 means a new player: they get their starting cash and items, and `lastSeen` is set straight away so a crash can't give them twice. Updated on leave, and from v0.1 every second, so a crash doesn't leave it stale. |
| `items` | map item id → count | v0.0 | How many of each rack, server, generator and cooling unit the player owns, placed or not. Owned items that aren't in `placements` are the player's inventory. The template's `items` is empty; starting items are given once, to new players only (`Inventory.setupNewPlayer`), so `Reconcile` can never hand them back. |
| `placements` | map slot key → contents | v0.0 | What sits in each slot. Keys are strings. A rack is keyed by its anchor tile (lowest x, lowest y) and holds `{ rack = "rack_small", turned = false, servers = { ["1"] = "srv_blade" } }`: `servers` maps a start slot (a string) to a server id, and gaps are kept (manual placement). A generator or cooling slot holds the item id. Only placed items earn, draw or give power, make heat or cool. |
| `expansions` | number | v0.1 | Bought floor space (v0.1 to v0.2 only). Removed from the template at v0.3; old tester saves keep a harmless leftover key until the v0.4 wipe. |
| `clearedTiles` | map `"x,y"` → true | v0.3 | Tiles cleared of trees. |
| `wood` | number | v0.3 | Wood held, not yet sold. |
| `tool` | string | v0.3 | Best axe owned, for example `"axe_hand"`. |
| `tutorialDone` | map step id → true | v0.4 | Steps already shown, plus `skipped = true` if the player skipped. |

Prestige, skill points and skills are added in v0.6 and v0.7 through upgrade steps. They are not in the template yet, because a key in the template for a feature that doesn't exist only invites mistakes.

**Load order (every join):**

1.  Claim a plot, so a full server kicks before any data loads.
2.  Start the ProfileStore session (this locks the save so no other server can write it). It is cancelled if the player leaves meanwhile. If it fails, kick with "Couldn't load your data, please rejoin." In Studio, warn and play with unsaved data instead.
3.  Check `version` under the lock. If it is higher than the version this server's code knows, end the session without changing the save and kick with "The game is updating, please rejoin." This stops an old server from changing a newer save during an update.
4.  Run each upgrade step from the save's `version` up to the current one, in order. Each step is a function that changes the table and sets `version` to its own number. A step that has shipped is never edited; a fix is a new step.
5.  Call `Reconcile` to add any template key the save is missing.
6.  New player (`lastSeen` is 0): give starting cash and items.
7.  Repair: compare `items` and `placements` (see below).
8.  Pay offline earnings (see Economy).
9.  Build the player's plot from the save and put their character on it.

**Repair rule for `items` and `placements`:** counts in `items` win.

*   **Generators, cooling:** if the number placed of an id differs from its count, the extras come off the last slots, and unplaced ones fill the lowest free wall slots.
*   **Racks (manual placement):** racks are never placed by repair. Going through anchors in grid order, a rack is unplaced (back to the inventory, never deleted) if its id isn't a rack, its footprint runs off the grid, a covered tile isn't cleared, or it overlaps an earlier rack. A `turned` that isn't a boolean becomes `false`. Inside a kept rack, a server is kept only if its key is a whole-number string and it fits beside the ones already kept; old array-style `servers` lists therefore go to the inventory.
*   **Servers:** if more of an id are placed than counted, the extras are removed from the last racks first, highest start slot first. If fewer are placed than counted, nothing changes: the rest are in the inventory.
*   **Power (v0.2):** if the placed servers draw more power than the placed generators make, servers are taken out, highest rack first, until they fit; they move to the inventory. This catches v0.1 saves, which had no power limit.
*   **Every repair** logs a warning with the UserId, item id, count and number placed. A rack, generator or cooling unit that finds no free slot stays counted but unplaced: it sits in the inventory, isn't built and gives nothing. This should never happen, because buying checks for room; the warning is there to catch the bug that causes it.

### Plots and slots

*   **Plot assignment.** Config lists 6 plot origins (`Config.MaxPlots = 6`). On join, a player gets the first free one; on leave, it is cleared and freed. If none is free, the player is kicked with "This server is full." The place's maximum player count is set to 6 in Studio (a setting outside the repo, on the release checklist).
*   **Slot keys.** Racks: `"r1"`, `"r2"`, …. Generators: `"p1"` to `"p12"` along the plot walls. Cooling: `"c1"` to `"c12"` along the walls.
*   **v0.1 to v0.2:** a plot has `Config.BaseRackSlots` (8) rack slots plus 8 per bought expansion, up to 3 expansions.
*   **Manual placement (still v0.4):** the player places each rack on cleared tiles through a see-through preview. T1–T2 racks cover 1×1 tile, T3–T4 cover 1×2 (turnable to 2×1), T5 covers 2×2; footprint maths is in `Config.RackTiles` / `Config.RackModel`. The wood stand and the spawn moved just outside the plot's front edge, so no footprint can cover them. The rest of this bullet list is the v0.3 behaviour it replaced.
*   **v0.3 onward:** the plot is a grid of land tiles. Each tile holds one rack, keyed by the tile, `"x,y"`. A tile's slot opens when the tile is in `clearedTiles`. The starting clearing is one tile (`Config.StartingTiles`), so a new player has room for exactly one rack, and every further rack needs a cleared tile. Rack slot keys change format at v0.3; that's allowed because tester saves are wiped before v0.4, and the repair step re-places racks from counts in the meantime.
*   **Adding a rack, generator or cooling unit:** find the lowest free slot for its category, set `placements[slot]`, add one to `items[id]`, build the part. **Removing one** (sell): pick the highest-numbered slot holding that id, clear it, subtract one, destroy the part. Both run without yielding.

### Racks and servers

The design doc's five tiers become servers. Racks are a new item. Every number below is a starting value in config, set for the v0.1 and v0.2 playtests.

| Rack | Id | Tier | Cost ($) | Slots | Tiles |
| --- | --- | --- | --- | --- | --- |
| Open Frame Rack | `rack_frame` | 1 | 10 | 1 | 1×1 |
| Small Rack | `rack_small` | 2 | 100 | 2 | 1×1 |
| Standard Rack | `rack_standard` | 3 | 1,000 | 3 | 1×2 |
| High-Density Rack | `rack_dense` | 4 | 12,000 | 4 | 1×2 |
| Quantum Rack | `rack_quantum` | 5 | 150,000 | 5 | 2×2 |

A tier-N rack has N slots and a tier-N server fills N adjacent slots (manual placement; before it, racks had 2 to 8 "server spaces" of one server each).

| Server | Id | Tier | Cost ($) | Income ($/s) | Power draw | Heat |
| --- | --- | --- | --- | --- | --- | --- |
| Basic Server | `srv_basic` | 1 | 25 | 1 | 1 | 1 |
| Blade Server | `srv_blade` | 2 | 250 | 8 | 5 | 6 |
| GPU Cluster | `srv_gpu` | 3 | 2,500 | 60 | 30 | 40 |
| AI Supercomputer | `srv_ai` | 4 | 30,000 | 500 | 200 | 260 |
| Quantum Core | `srv_quantum` | 5 | 400,000 | 5,000 | 1,500 | 1,800 |

*   **Servers keep the design doc's numbers.** Racks draw no power and make no heat. The rack's price is added on top, so payback per server is slightly longer than the design doc's 25 to 80 seconds.
*   **Tier match bonus.** Any server can go in any rack. A server in a rack of the same tier earns `Config.MatchBonus` (1.5×, a starting value) times its listed income; in any other rack it earns its listed income. Power draw and heat don't change. A tier 4 rack full of tier 1 servers therefore earns less than one full of tier 4 servers, so players gain most by upgrading racks and servers together.
*   **Inventory.** Owned servers that are in no rack: `items[id]` minus the number of that id placed. Inventory servers earn nothing, draw no power and make no heat. The inventory isn't a separate saved field; it is worked out from `items` and `placements`.
*   **Buying a rack** adds it to the inventory. The player places it from the Inventory panel (refusals: "None in inventory", "Doesn't fit there", "Clear the trees first", "Something's already there"; from v0.5 also "Floor these tiles first (Build → Floor)", "Upgrade floors to Stone first", "Upgrade floors to Industrial first", "A wall is in the way") and can pick it up again with its "Pick up" prompt; pick-up goes through the prompt's server-side `Triggered`, not a remote.
*   **Buying a server** adds it to the inventory. Servers are never placed automatically.
*   **Placing a server**: the player walks to a rack, opens it with its "Open rack" prompt and picks a slot, then a server. Refusals: "None in inventory", "No rack there", "Doesn't fit there", and (v0.2) "Not enough power".
*   **Taking a server out** of a rack moves it to the inventory.
*   **Selling a server** sells one from the inventory if there is one; otherwise it takes it out of the last rack in grid order holding that id, at its highest start slot.
*   **Selling a rack** refunds the rack at 50%. An unplaced one goes first; otherwise the last placed one in grid order is picked up and its servers move to the inventory.
*   **The rack's look** shows its tier. Each server in it is a lit panel in its server's colour, so the plot shows progress from across the map.

### Starting state

| Version | Cash | Items | Tool | Room |
| --- | --- | --- | --- | --- |
| v0.1 to v0.2 | $40 | Diesel Generator, Box Fan | none | 8 rack slots, plus bought floor space |
| v0.3 onward | $0 | Diesel Generator, Box Fan | Hand Axe | 1 cleared tile (one rack) |

### Economy

*   **Stats.** `ComputeStats(placements)` returns income, power used, power available, heat, cooling and efficiency. Only placed items count; each placed server's income includes the match bonus. Results are cached per player and recalculated when items or placements change.
*   **Efficiency.** 1 when heat is at or below cooling; otherwise cooling ÷ heat, but never below `Config.MinEfficiency` (20%). (v0.1 has no heat, so efficiency is always 1.)
*   **Tick.** Once a second, for every loaded player: `cash += income × efficiency`, `lifetimeEarned` gets the same amount, then `StateUpdate` is fired to that player with cash, income per second, power used/available, heat, cooling, efficiency, item counts, the inventory, each rack's tier and servers, and (v0.3) wood.
*   **Buying (v0.1):** the item exists, the player can afford it, and, for racks, generators and cooling, there is a free slot. A server needs no room to buy, because it goes to the inventory. In v0.2, generators and cooling are limited to 12 each, and placing a server needs spare power that covers its draw. Refusal reasons for buying: "Not enough cash", "No free slot", "Limit reached"; for placing: "None in inventory", "Rack is full", "Not enough power".
*   **Selling (v0.1):** the player owns one. Refunds `Config.SellRefund` (50%) of the price; selling a rack moves its servers to the inventory. In v0.2 a generator can't be sold if the placed servers would then draw more power than is left: "Servers need this power".
*   **Offline earnings (v0.1).** On join: `seconds = clamp(os.time() − lastSeen, 0, Config.OfflineMaxHours × 3600)`, `earned = seconds × income × efficiency × Config.OfflineRate`. Starting values: `OfflineRate = 0.2`, `OfflineMaxHours = 8`. Skills raise both in v0.7. `lastSeen` is set on every save and on leave. The first `StateUpdate` carries `offlineEarned` and `offlineSeconds` so the client can show the popup; the popup only shows after at least 60 seconds away, so a quick rejoin pays without one.
*   **Leaderboard.** `leaderstats` shows cash during v0.1 to v0.3, then switches to lifetime earnings at v0.4.

### Forest (v0.3)

*   **Tiles and trees.** Config sets the grid size, which tiles start cleared, and, for each ring of tiles out from the clearing, the number of trees per tile (1 to 3), hits per tree and wood per tree. Outer rings have tougher trees that give more wood. Trees on tiles in `clearedTiles` are never built.
*   **Chopping.** The axe is a Tool built by code and given on spawn. Clicking or tapping fires the Tool's `Activated` event, which Roblox also fires on the server, so no remote is needed and the client sends no arguments. The server finds the nearest standing tree on the player's own plot within `Config.ChopRange` of their character, checks the tool's cooldown, removes the tool's damage from the tree's health, and if it reaches zero, fells it: adds its wood, plays the fall, and if it was the tile's last tree, adds the tile to `clearedTiles` and opens its rack slot. Because the server picks the tree, a client can't chop a tree it names.
*   **Axes.** Hand Axe, Steel Axe and Chainsaw are items with category `Tool` in config (cost, damage per hit, cooldown). Buying one sets `tool`. Harvester is outside this document.
*   **Wood stand.** Built by code on each plot. Selling is a `ProximityPrompt` on the stand (works the same on a phone); the server checks the stand is the player's own and within `Config.StandRange`, then pays `wood × Config.WoodValue` and sets `wood` to 0.
*   **Chopping feel.** Hit sound, wood chip particles, the tree tipping over and a "tile cleared" pop. Effects only play for plots near the player.

### Tutorial (v0.4)

The tutorial teaches the gameplay loop in the order a player meets it: chop, sell wood, buy a rack, buy a server and place it, repeat until power runs out, then power, then heat. The server decides when steps fire, because every trigger happens on the server. Each step fires once, is saved in `tutorialDone`, and is never shown again. Skip marks the whole tutorial done.

| Order | Step id | Fires when | Shows |
| --- | --- | --- | --- |
| 1 | `chop` | Player joins owning no racks, no servers and no wood | "Chop these trees to earn wood" with an arrow to the nearest tree |
| 2 | `sellWood` | Player's wood goes above 0 for the first time | "Sell your wood at the stand" with an arrow to their stand |
| 3 | `buyRack` | First wood sale, if the player owns no rack | "Buy a rack to hold your servers" with the Shop button highlighted (the shop is not opened over a phone screen) |
| 4 | `buyServer` | First rack bought, if the player owns no server | "Buy a server to start earning" with the Shop button highlighted |
| 5 | `placeServer` | First server bought, if the player has none placed | "Place your server in your rack. A server in a rack of its own tier earns more." with the Inventory button highlighted |
| — | (none) | — | The player repeats chop, sell, buy on their own. No popup. |
| 6 | `power` | First server placement refused for power | "Your servers need power" pointing to generators |
| 7 | `heat` | Efficiency drops below 1 for the first time | "It's getting hot! Heat slows your servers" pointing to cooling |
| 8 | `expand` | First rack purchase refused for no free slot | "Clear more forest to make room for racks" with an arrow to the nearest tree |

The design doc's order started with chopping, then placing a server; this order adds selling wood and buying the rack and server separately, matching the $0 start.

### Remotes

All created by `Main` at startup in `ReplicatedStorage.Remotes`; clients wait for them.

| Remote | Kind | Direction | Arguments | Rate limit |
| --- | --- | --- | --- | --- |
| `StateUpdate` | RemoteEvent | server → client | state table | — |
| `ShopRequest` | RemoteFunction | client → server | `action, itemId, a, b`: `"buy"`/`"sell"` with an item id; `"placeRack"`, rack id, anchor key, `turned` (boolean; must stand on own plot); `"place"`, server id, anchor key, start slot; `"unplace"`, nil, anchor key, start slot (both within `Config.RackRange` of the rack). From v0.5, the building actions (each only while standing on your own plot): `"floor"`/`"removeFloor"`, nil, tile; `"upgradeFloors"`; `"placeWall"`/`"placeEdge"`, item id, edge key; `"placeRoof"`, item id, tile, `{ height, facing }`; `"pickUpPiece"`, `"wall"`/`"roof"`/`"edge"`, key. Any other shape: "Bad request". (`"buyExpansion"` was v0.1–v0.2 only.) | 10 per second |
| `TutorialStep` | RemoteEvent | server → client | `{ id, target, text }`, or `{ id = "done" }` to hide the popup | none |
| `TutorialSkip` | RemoteFunction | client → server | none (as built: a RemoteFunction through `Net.handle`, which already has the rate limit, instead of a two-way event) | 2 per second |

Every handler runs inside `pcall`; an error is logged with the player's UserId and the request, and the request is refused. The server never calls a client and waits for an answer. `ProgressionRequest` from the design doc arrives with prestige in v0.6.

### Logging, debugging and self-checks

*   **Log lines** look like `[DC][Data] load failed user=123 version=1 err=...`. Warnings for: load failures, session lock taken over, upgrade steps run, repair actions, request handler errors, the Studio fallback to ProfileStore's offline mock store.
*   **Refusal counts** per reason (for example `shop.noCash=14 chop.notOwner=2`) are printed once a minute, then reset, so one player spamming can't flood the log.
*   **Live server logs** come from the Creator Dashboard's error reports and server log; no outside service is used.
*   **Analytics (v0.4):** an onboarding funnel (step 1 "Player Joined", then each tutorial step), and an economy event for each cash source (server income, offline, wood, item sales) and sink (purchases). Server income is logged once a minute per player, not every second: at 6 players a per-second event would pass the `120 + 20 × CCU` per-minute limit. All calls go through `src/Server/Analytics.luau`.
*   **Debug commands** (chat commands): `/givecash n`, `/away hours` (pays offline earnings for that long and shows the popup), `/resetplot`, and from v0.4 `/loadsave name` and `/skiptutorial`. Studio only through v0.4 (review C21); every use is logged.
*   **Self-checks** run when the server starts in Studio. They cover: config loads; `ComputeStats` and the 20% floor; offline earnings with a zero, negative and over-8-hour gap; buy and sell, including forged arguments; buying a server into the inventory; placing and taking out servers, the match bonus, and the "None in inventory" and "Rack is full" refusals; selling a rack with servers in it (they move to the inventory); the repair rule; and (from v0.4) every upgrade step, run on a stored example save for each shipped save version.

### Performance

*   Each tree, rack, generator, cooling unit and stand is a single part, or 3 at most.
*   Cleared ground is one part per plot row, not one per tile.
*   With no regrowth, the tree count only goes down.
*   Particles and lights play only on plots near the player (checked on the client).
*   `StreamingEnabled` is set on in the project file. Client code reads state from `StateUpdate`, never by searching for parts, so streamed-out parts never break the UI.

## Alternatives Considered

### Alternative A: Writing scripts directly in Studio through MCP

*   **Pros**: Matches the design doc's suggested first prompt. Changes show up in Studio straight away, with no sync step.
*   **Cons**: Scripts live only inside the place file, so there is no git history, no review and no easy rollback. Under Argon/Rojo, anything edited in Studio is overwritten on the next sync.
*   **Reason for Rejection**: Rejected by author: the repo files are the only source; Studio is for playtesting and reading Output.

### Alternative B: Plain DataStoreService with our own session locking, or DataStore2

*   **Pros**: No outside package. Full control over how and when data is written.
*   **Cons**: Session locking, retry on failure, autosave and saving on shutdown all have to be written and tested by us, and mistakes in them lose player progress.
*   **Reason for Rejection**: Rejected by author: ProfileStore already handles locking, autosave and shutdown saves. For the same reason, a separate autosave loop or `BindToClose` save alongside ProfileStore is not written: doing it twice risks one save overwriting the other.

### Alternative C: Converting bought floor space into cleared tiles at v0.3

*   **Pros**: Testers keep their v0.1 to v0.2 progress through the switch to forest clearing.
*   **Cons**: Needs an exact rule for which expansions become which tiles, and a refund for racks whose slot disappears. All of that code would run only on private testers' saves.
*   **Reason for Rejection**: Rejected by author: only private testers have such saves; they are wiped once at v0.4 by switching to the `DataCenter_live` store.

### Alternative D: Freezing the save layout before v0.4

*   **Pros**: No upgrade code needed at all before the public release.
*   **Cons**: Playtests in v0.1 to v0.3 can't change what is saved, even when they show the layout is wrong.
*   **Reason for Rejection**: Rejected: the layout can change freely until v0.4 because tester saves are wiped; after v0.4, upgrade steps handle every change.

### Alternative E: Renaming the store to change the save layout after v0.4

*   **Pros**: No upgrade steps to write.
*   **Cons**: Wipes every public player's progress.
*   **Reason for Rejection**: Rejected: after v0.4 the store name is frozen, and save layout changes go through upgrade steps.

### Alternative F: Only one saved record of owned items

*   **Counts only**: save `items`, lay out the plot from counts on every load. Simpler, but `placements` would have to come back through an upgrade step if players ever choose positions.
*   **Placements only**: save `placements`, work out counts from them. One record, but slots on land that isn't cleared need repairing.
*   **Reason for Rejection**: Rejected by author: both records are kept, with counts winning when they disagree and a repair step on load. The player chooses which rack each server goes in, and the match bonus depends on that choice, so `placements` can't be worked out from counts. Owned items missing from `placements` are the inventory.

### Alternative G: Saving calculated values (income, rates, prices)

*   **Pros**: Faster to read on load.
*   **Cons**: A balance change in config would not reach existing players, and the saved values could disagree with what the player owns.
*   **Reason for Rejection**: Rejected: only counts and positions are saved; everything else is worked out from config.

### Alternative H: Number keys with gaps for slots, and a list for cleared tiles

*   **Pros**: Matches the design doc's example layout.
*   **Cons**: Saved data is stored as JSON, where a table with number keys and gaps can lose entries. A list allows the same tile twice and is slow to check.
*   **Reason for Rejection**: Rejected: slot keys are strings, and `clearedTiles` is a set.

### Alternative I: Paying wood out as cash the moment a tree falls

*   **Pros**: No wood count in the save and no stand to build; each chop pays straight away.
*   **Cons**: Closes off using wood as a building material later.
*   **Reason for Rejection**: Rejected by author: wood is kept and sold at a stand on the player's own plot.

### Alternative J: A cross-server leaderboard, or ranking by cash or income per second

*   **Pros**: A cross-server board shows players beyond their own server.
*   **Cons**: It costs DataStore requests from a budget shared with ProfileStore, and needs caching. Cash drops when spent; income per second drops after prestige.
*   **Reason for Rejection**: Rejected by author: the in-game player list shows lifetime earnings.

### Alternative K: No offline earnings, or offline earnings with no time limit

*   **Pros**: None is the simplest. No limit is the most generous to players.
*   **Cons**: Idle tycoon players expect some offline income. With no limit, three weeks away at the top rack tier would pay out enough to skip several prestige levels.
*   **Reason for Rejection**: Rejected by author: 20% of income for up to 8 hours, both raised by skills later.

### Alternative L: The client names the tree to chop

*   **Pros**: Matches the design doc's `ChopRequest` ("which tree was hit"). Lets the client pick among several trees in reach.
*   **Cons**: The server has to check the named tree is the player's, in reach and standing; one missed check lets a cheat chop anywhere.
*   **Reason for Rejection**: Rejected: the server picks the nearest standing tree on the player's own plot, so there is nothing to forge.

### Alternative M: One remote for every action

*   **Pros**: Fewer remotes to create.
*   **Cons**: Every action's checks share one handler, which makes it easy to skip a check for one action.
*   **Reason for Rejection**: Rejected: one remote per kind of request, as in the design doc.

### Alternative N: A tutorial that starts with placing a server, and teaches chopping only when slots run out

*   **Pros**: Gets income started sooner. Suggested in brainstorming because plots started with a large clearing and enough cash for a rack.
*   **Cons**: Chopping is the game's main hands-on activity. A player who leaves before their slots fill never learns it exists.
*   **Reason for Rejection**: Rejected by author: the tutorial follows the gameplay loop from the start: chop, sell wood, buy a rack, buy a server and place it, then power, then heat. The shop is still highlighted, not opened over a phone screen.

### Alternative S: One-piece server racks, as in the design doc

*   **Pros**: One purchase per earning unit; the design doc's balance table works as written; simplest shop and save layout.
*   **Cons**: Floor space and earning units are the same thing, so there is no choice about how to fill a slot.
*   **Reason for Rejection**: Rejected by author: racks and servers are bought separately from v0.1. Racks come in five tiers that decide how many servers they hold, and a server in a rack of its own tier earns a bonus.

### Alternative T: One server per rack, or racks without tiers

*   **Pros**: Fewer numbers to balance than tiered racks.
*   **Cons**: With one server per rack, buying the rack is only an extra click before every server. With fixed-size racks and no tiers, the rack offers no upgrade path.
*   **Reason for Rejection**: Rejected by author: both racks and servers have tiers.

### Alternative V: Racks that refuse servers above their tier, with servers placed automatically

*   **Pros**: No placing step; the rack tier is a hard gate on server tiers.
*   **Cons**: A rack upgrade is forced before every server upgrade, and selling a rack has to sell or re-place its servers. Players have no choice about where a server goes.
*   **Reason for Rejection**: Rejected by author: any server fits any rack, and matching tiers earns a bonus instead. Bought servers, and servers from a sold rack, go to the inventory and the player places them.

### Alternative U: Starting with $30 and a large clearing

*   **Pros**: Matches the design doc. The first income arrives within seconds.
*   **Cons**: A player can buy straight away and never needs to chop, so the tutorial's first lesson isn't needed, and the forest only matters once a large clearing is full.
*   **Reason for Rejection**: Rejected by author: from v0.3, players start with $0 and a clearing with room for one rack, so chopping pays for the first rack and server and opens every rack slot after that.

### Alternative O: Hand-built maps saved only in the place file

*   **Pros**: Quicker to make in Studio.
*   **Cons**: A sync from the repo removes them, and they have no history.
*   **Reason for Rejection**: Rejected: every part is built by code from config; real art later goes in `assets/` as committed model files.

### Alternative P: One part per tile, or trees made of many parts

*   **Pros**: Simpler to build.
*   **Cons**: Six plots of tiles and trees add up to a part count that slows phones.
*   **Reason for Rejection**: Rejected: one part per tree, and cleared ground built one row at a time.

### Alternative Q: A test framework (TestEZ or Jest-Lua) from v0.0

*   **Pros**: Standard test reports, and tests can run outside Studio.
*   **Cons**: Needs a dev-packages mapping and a runner. Most of the "done when" checks are about how the game feels and can't be automated anyway.
*   **Reason for Rejection**: Rejected for v0.0 to v0.4: self-check scripts that run on server start in Studio cover the maths, the request checks and the upgrade steps.

### Alternative R: Frameworks (Knit, Fusion, React) or a quest engine for the tutorial

*   **Pros**: Structure for larger codebases and reactive UI.
*   **Cons**: More to learn and more dependencies, for a game with seven services and four tutorial steps.
*   **Reason for Rejection**: Rejected for v0.0 to v0.4: plain service modules and plain UI code.

--------------------------------------------------------------------------------

## Non-Functional Requirements

*   **Security.** Every request is checked on the server (Technical Plan, rule 1). Debug commands work in Studio only, through v0.4, and every use is logged. ProfileStore sits in `ServerPackages`, so clients never receive it.
*   **Data safety.** No save is written after a failed load. No server changes a save whose version is newer than its own code. Shipped upgrade steps are never edited. Starting items are given once, to new players only.
*   **Performance.** At most 6 players per server. One income tick per second across all players. `StateUpdate` once a second per player. Part budget per plot: one part per tree, rack, generator, cooling unit and stand; cleared ground built one row of tiles at a time.
*   **Mobile.** All UI uses scale-based sizes plus a `UIScale`. Tap targets are at least 44 px on a small-phone screen. The HUD stays clear of the Roblox top bar.
*   **Rollout and rollback.**
    *   Each version is tagged `vX.Y.0` on `main` after its playtest passes.
    *   `docs/CHANGELOG.md` records the Roblox place version each tag was published as.
    *   Rolling back means republishing an earlier place version from the Creator Dashboard. After v0.4, a rollback that crosses a save-layout change needs a hotfix rather than a plain revert. The older code refuses newer saves, so players would be kicked until the fix ships.

### Additional Resources

*   `docs/Build a Data Center Game Design Doc.pdf`: game rules, balance numbers, the `DataCenterConfig` appendix.
*   `concepts_brief.md`: brainstorm decisions and reviewer findings.

### Future Improvements

*   **Real art.** Replace placeholder parts with committed models in `assets/`. The building functions in `PlotService` and `ForestService` take their part from one place each, so the swap is local.
*   **Test framework.** Move self-checks to TestEZ or Jest-Lua if they outgrow one file.
*   **Cross-server leaderboard.** Can be added later from `lifetimeEarned`, which is already saved.

--------------------------------------------------------------------------------

## Detailed Implementation Plan

Files are listed in build order. Each entry says which version adds or changes it. ProfileStore function names were checked against the installed package (version 1.0.3) in v0.0.

### Target Files to Create/Modify

#### 1. `wally.toml` (Modify, v0.0)

*   **Type / Scope**: Package manifest.
*   **Proposed Changes**: Add `ProfileStore = "lm-loleris/profilestore@1.0.3"` under `[server-dependencies]` so it installs into `ServerPackages`. Wally itself is pinned in `rokit.toml` (`UpliftGames/wally@0.3.2`); `rokit install` sets it up.

#### 2. `wally.lock` (Create, v0.0)

*   **Type / Scope**: Package lockfile, produced by `wally install`.
*   **Proposed Changes**: Commit it, so every clone installs the same ProfileStore version.

#### 3. `default.project.json` (Modify, v0.0)

*   **Type / Scope**: Rojo/Argon project file.
*   **Proposed Changes**:
    *   Remove the `ReplicatedStorage.Packages` mapping: there are no shared packages, and Wally doesn't create the folder.
    *   Keep `ServerScriptService.ServerPackages`. Run `wally install` before the first sync so it exists.
    *   No `assets` mapping until something needs it (review C19).

#### 4. `src/Server/Inventory.luau` (Create v0.0, grows in v0.1 and v0.3)

*   **Type / Scope**: Server ModuleScript with no players, parts or yields.
*   **Proposed Changes**: Every change to owned items as plain functions on a save table, so `SelfChecks` can run them on fake saves (review C1). Services call it, then update parts.
    *   v0.0: `slotsFor(category)` (wall slots `p1`–`p12`, `c1`–`c12`), `placedCount`, `unplaced` (the inventory), `setupNewPlayer`, and `repair` for wall items.
    *   v0.1: buy, sell, place and take out, rack slots, and the server part of `repair`. These move here from the `PlotService` functions listed under file 11.

#### 5. `src/Shared/Hello.luau` (Delete, v0.0)

*   **Type / Scope**: Placeholder module from the template.
*   **Proposed Changes**: Delete. Nothing requires it.

#### 6. `src/Shared/DataCenterConfig.luau` (Create v0.0, changed in v0.2, v0.3, v0.4)

*   **Type / Scope**: Shared ModuleScript, read by server and client.
*   **Proposed Changes**: The design doc's appendix module, with these changes:
    *   **Remove** `AutosaveInterval` (ProfileStore autosaves).
    *   **`DataStoreName`**: `"DataCenter_test"` for v0.1 to v0.3, `"DataCenter_live"` from v0.4. The `_Studio` suffix is added in `DataService`, not here.
    *   **`SaveVersion = 1`**: the save layout version this code knows.
    *   **Offline earnings**: `OfflineRate = 0.2`, `OfflineMaxHours = 8`.
    *   **Items**: the design doc's five racks become `category = "Server"` items with ids `srv_basic`, `srv_blade`, `srv_gpu`, `srv_ai` and `srv_quantum`, a `tier` of 1 to 5, and the design doc's cost, income, power draw, heat and colour. The design doc's "Basic Server Rack" is renamed "Basic Server". The five new racks (`rack_frame`, `rack_small`, `rack_standard`, `rack_dense`, `rack_quantum`) are `category = "Rack"` items with `cost`, `spaces` and `tier`, using the values in the Technical Plan's Racks and servers table.
    *   **`MatchBonus = 1.5`**: income multiplier for a server in a rack of its own tier.
    *   **Starting state**: `StartingCash = 40` for v0.1 to v0.2, then `0` from v0.3. `StartingItems` stays `gen_diesel = 1, cool_fan = 1`.
    *   **Plots**: `MaxPlots = 6`, `PlotOrigins` (6 positions in a 3 × 2 layout), `TileSize = 12` (studs), `GridSize = 7` (7 × 7 tiles, one rack per tile).
    *   **Forest** (v0.3): `StartingTiles = { "4,4" }` (the middle tile, room for one rack). `TreeRings`, by distance from the clearing:
        *   ring 1: 1 to 2 trees, 3 hits, 2 wood
        *   ring 2: 2 trees, 5 hits, 4 wood
        *   ring 3+: 3 trees, 8 hits, 8 wood
    *   **Wood and range** (v0.3): `WoodValue = 5`, `ChopRange = 10`, `StandRange = 12`.
    *   **Tools** (v0.3), as items with `category = "Tool"`:
        *   `axe_hand`: free, damage 1, cooldown 0.4 s
        *   `axe_steel`: $500, damage 2, cooldown 0.35 s
        *   `chainsaw`: $5,000, damage 4, cooldown 0.25 s
    *   **Starting values only.** Every rack, forest, wood and tool number above is a starting value, tuned in playtests. With these numbers, the first rack and server ($35) cost about four ring-1 trees of wood ($10 each).
    *   **Remove at v0.3**: `BaseRackSlots`, `SlotsPerExpansion`, `MaxExpansions`, `ExpansionBaseCost`, `ExpansionCostMultiplier`, `GetExpansionCost`, `GetMaxRacks`.
    *   **`ComputeStats(placements)`**: the design doc's maths, counting only placed items. Each placed server adds its income (times `MatchBonus` when its rack's tier equals its own), power draw and heat; placed generators and cooling add power and cooling; racks, tools and the inventory add nothing; `categoryCounts` gains `Server`, and `rackCount` stays the number of racks.
    *   **New helper**: `OfflineEarnings(secondsAway, income, efficiency)` returns the amount and the counted seconds.
    *   **`FormatNumber`**: shows one decimal for values under 10, for income per second.
    *   **Load-time asserts**: every item has a unique `id`, a `category` of `Rack`, `Server`, `Power`, `Cooling` or `Tool`, and a `cost` of zero or more; every server has a `tier`; every rack has `spaces` and a `tier`; each server tier from 1 to 5 has exactly one rack of the same tier.

#### 7. `src/Server/Log.luau` (Create, v0.0)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   `Log.info(service, message, fields?)` and `Log.warn(service, message, fields?)` print `[DC][<service>] <message> key=value ...`.
    *   `Log.refuse(reason)` adds one to a counter. A loop prints the non-zero counters once a minute and resets them.

#### 8. `src/Server/Net.luau` (Create, v0.0, changed in v0.3, v0.4)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **`Net.setup()`**: creates `ReplicatedStorage.Remotes` with `StateUpdate`, `ShopRequest`, `TutorialStep` and `TutorialSkip` (v0.4). Chopping and selling wood need no remote (see ForestService).
    *   **`Net.handle(remoteName, limitPerSecond, handler)`**: connects a handler that:
        *   drops calls over the per-player rate limit (`Log.refuse("<remote>.rate")`)
        *   runs `handler(player, ...)` inside `pcall`
        *   on error, logs a warning with the UserId and arguments, and returns `false, "Something went wrong"` from RemoteFunctions
    *   **Rate limits**: one sliding one-second window per player per remote, cleared on leave.

#### 9. `src/Server/Services/Migrations.luau` (Create, v0.0)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   Returns an ordered list of upgrade steps. Each step is `{ to = n, run = function(data) ... end }`.
    *   **Empty at v0.4**, because the first public save version is 1.
    *   A header comment states the rule: shipped steps are never edited; add a new step instead.

#### 10. `src/Server/Services/DataService.luau` (Create, v0.0, changed in v0.3, v0.4)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **Store name**: `Config.DataStoreName`, plus `"_Studio"` when `RunService:IsStudio()`. The template is the save layout from the Technical Plan: `wood` and `tool` from v0.3, `tutorialDone` from v0.4.
    *   **`DataService.load(player) -> SaveData?`** follows the load order in the Technical Plan: start the session (cancelled if the player leaves), check the version, run the upgrade steps from `Migrations`, `Reconcile`, `AddUserId`, new-player setup, repair. Returns nil if the player was kicked or left; Main then stops the join steps.
    *   **If the load fails or the save is too new**, kick with the matching message. In Studio, it warns and returns an unsaved table built from the template instead.
    *   **When ProfileStore falls back to its offline mock store in Studio**, log a loud warning.
    *   **`OnSessionEnd`** (another server took the session) kicks the player with "Your data was opened on another server."
    *   **`DataService.get(player)`** returns the save table, or nil if not loaded.
    *   **`DataService.upgrade(data, steps)`** runs the steps newer than `data.version`, in order. Separate so `SelfChecks` can run it on fake steps.
    *   **`DataService.release(player)`** sets `lastSeen = os.time()` and ends the session. Safe for a player whose load never finished.
    *   **Logging**: every upgrade step run and every failure is logged.

#### 11. `src/Server/Services/PlotService.luau` (Create v0.0, changed in v0.1, v0.2, v0.3, v0.4)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **`init()`**: builds `Workspace.Plots`: one `Plot<n>` model per origin, with a floor part, an `Items` folder and an `OwnerUserId` attribute (0 when free); plus a ground part under and between the plots unless the place has a `Baseplate`. Origins are a 3 × 2 grid, 100 studs apart, each plot 84 studs square (review C3).
    *   **`claim(player)` / `release(player)`**: assigns and frees one of the `Config.PlotOrigins`. When none is free, kicks with "This server is full." `release` is safe to call twice.
    *   **`join(player, data)`**: builds the plot and moves the character to the plot's spawn point (front middle), now and on every `CharacterAdded` (review C3).
    *   **`owns(player, position)`**: true if the position is inside the player's plot bounds.
    *   **`slotsFor(player, category)`**: the ordered list of open slot keys for a category.
        *   Racks, v0.1 to v0.2: `"r1"` to `"rN"`, where N = 8 + 8 × `expansions`.
        *   Racks, from v0.3: `"x,y"` for each cleared tile (one rack per tile).
        *   Generators: `"p1"` to `"p12"`. Cooling: `"c1"` to `"c12"`.
    *   **`addItem(player, id)`** (racks, generators, cooling): finds the lowest free slot, sets `placements` (a rack slot gets `{ rack = id, servers = {} }`), adds one to `items`, and builds the part. Returns false if no slot is free.
    *   **`removeItem(player, id)`**: clears the highest slot holding that id, subtracts one from `items`, and destroys the part. For a rack, its servers stay counted in `items`, so they move to the inventory.
    *   **`placeServer(player, id, slot)`**: checks the inventory holds one of that id and the rack at `slot` has a free space, appends the id to the rack's `servers` list, and lights a panel. `items` doesn't change. Returns `false, "None in inventory"` or `false, "Rack is full"`.
    *   **`unplaceServer(player, slot, index)`**: removes the server at that space, which moves it to the inventory (`items` doesn't change), and turns off its panel.
    *   **`removeServer(player, id)`** (sell): subtracts one from `items`. If none of that id is in the inventory, it first takes the last copy out of the highest-numbered rack holding it.
    *   **`inventory(data)`**: `items` minus placed counts, per id. Used by the checks above and by `StateUpdate`.
    *   **No yielding**: none of these functions yields.
    *   **`repair(player)`**: the counts-win rule from the Technical Plan, logged.
    *   **`build(player)`**: places the plot's floor, walls and items as placeholder parts. Each part is coloured by its item's config colour.
        *   Each rack shows one panel per server space; a filled space lights in its server's colour.
        *   v0.2: server panels turn red while efficiency is below 1.
        *   v0.3: also builds trees on uncleared tiles, cleared ground one row at a time, and the wood stand.
    *   **`clearTile(player, key)`** (v0.3): adds the tile to `clearedTiles`, removes its ground cover and opens its rack slot.

#### 12. `src/Server/Services/EconomyService.luau` (Create v0.1, changed in v0.2, v0.3, v0.4)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **Stats**: per-player `ComputeStats` results, cached and cleared by every `PlotService` add, remove, place and take-out function.
    *   **One-second tick**: adds income × efficiency to `cash` and `lifetimeEarned`, then fires `StateUpdate`.
    *   **On join**: pays offline earnings with `Config.OfflineEarnings`. The first `StateUpdate` carries `offlineEarned` and `offlineSeconds`.
    *   **`ShopRequest` handler** (limit 10 per second):
        *   **`"buy"`**:
            *   checks the item id
            *   cash
            *   v0.2: the 12-per-category limit for generators and cooling
            *   then adds one to `items` for servers (they go to the inventory) and calls `addItem` for everything else, returning its refusal reason if it fails
            *   Tool items (v0.3): checks the player doesn't already own a better tool, then sets `tool`.
        *   **`"sell"`**:
            *   checks one is owned
            *   v0.2: a generator can't be sold if power would drop below the servers' draw ("Servers need this power")
            *   then refunds 50% and calls `removeServer` for servers or `removeItem` for everything else
            *   selling a rack refunds only the rack; its servers move to the inventory
        *   **`"place"`** (`itemId`, `slot`): checks the id is a server and `slot` is one of the player's rack slots; v0.2: spare power covers the server's draw ("Not enough power"); then calls `placeServer`.
        *   **`"unplace"`** (`slot`, `index`): checks the slot holds a server at that index, then calls `unplaceServer`.
        *   **`"buyExpansion"`** (v0.1 to v0.2): `GetExpansionCost`.
        *   **Return value**: always `(ok, message)`. Each refusal calls `Log.refuse` with its reason.
    *   **Leaderstats**: `Cash` for v0.1 to v0.3, renamed to `Earned` (lifetime earnings) at v0.4.
    *   **Analytics** (v0.4): `AnalyticsService` economy events for each source (`servers`, batched once a minute; `offline`; `wood`; item sales) and each sink (purchase), through `Analytics.luau`.
    *   **Tutorial hooks** (v0.4): buying the first rack calls `TutorialService.trigger(player, "buyServer")` if the player owns no server; a power refusal calls `"power"`; a no-free-slot refusal on a rack calls `"expand"`; the first time efficiency drops below 1 calls `"heat"`.

#### 13. `src/Server/Services/ForestService.luau` (Create, v0.3)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **Trees**: health per tree in a server table keyed by tile and index.
    *   **Axe**: gives the player their axe tool on each spawn, and swaps it when a better one is bought. The tool is built in code: a `Tool` with a `Handle` and a coloured head.
    *   **Chopping** (as built: the axe's server-side `Activated` event, not a `ChopRequest` remote; refused faster than the tool's cooldown):
        1. Finds the nearest standing tree on the player's plot within `ChopRange`.
        2. Subtracts the tool's damage from that tree's health.
        3. Plays the hit sound (a `Sound`: a 3D Audio API emitter needs `SoundService.DefaultListenerLocation`, which a script can't set) and chip particles on every hit. At zero: tips the tree over and adds its wood.
        4. If it was the last tree on its tile: calls `Inventory.clearTile` and plays the "tile cleared" pop.
        5. (v0.4) The first time `wood` goes above 0, calls `TutorialService.trigger(player, "sellWood")`.
    *   **`sellWood`**, from the stand's `ProximityPrompt`:
        *   checks the stand is the player's own and within `StandRange`
        *   pays `wood × WoodValue`
        *   sets `wood = 0`
        *   (v0.4) calls `TutorialService.trigger(player, "buyRack")` if the player owns no rack
    *   **Refusals**: each refusal reason is counted (`chop.noTree`, `chop.cooldown`, `chop.notOwned`, `wood.notOwner`, `wood.tooFar`, `wood.none`).

#### 14. `src/Server/Services/TutorialService.luau` (Create, v0.4)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **`trigger(player, stepId)`**: if neither the step nor `skipped` is in `tutorialDone`:
        1. sets the step's flag
        2. fires `TutorialStep` to the client
        3. logs an `AnalyticsService` funnel step
    *   **On join**: triggers `chop` if the player owns no racks, no servers and no wood, once `player.Presence` is `Connected` (so a phone player watching a pre-roll ad doesn't miss it).
    *   **Step list**: the eight step ids, in order, with their popup text and what to point at, live in this file (`chop`, `sellWood`, `buyRack`, `buyServer`, `placeServer`, `power`, `heat`, `expand`); their triggers are the hooks in `EconomyService` and `ForestService`.
    *   **`TutorialSkip` from the client** (limit 2 per second), or `/skiptutorial`: sets `tutorialDone.skipped = true` and tells the client to hide the popup.

#### 15. `src/Server/Services/DebugService.luau` (Create v0.1, commands grow with each version)

*   **Type / Scope**: Server ModuleScript.
*   **Proposed Changes**:
    *   **Commands**: `TextChatCommand`s for `/givecash n`, `/away hours` (v0.1: pays offline earnings as if away that long, to test the popup and the 8-hour cap without waiting), `/resetplot`, and from v0.4 `/loadsave name` (loads a fixture from file 18 into the player's save) and `/skiptutorial`.
    *   **Who can use them**: Studio only, through v0.4 (review C21). In a live server they would write into `DataCenter_live` and the leaderboard. Moved to v0.1, the first version with cash to give.
    *   **Logging**: every use is logged.

#### 16. `src/Server/SelfChecks.luau` (Create, v0.0, grows with each version)

*   **Type / Scope**: Server ModuleScript, run only in Studio.
*   **Proposed Changes**:
    *   **`SelfChecks.run()`** runs each check with `assert`. The first failure raises an error naming the check. Checks:
        *   (v0.0) config asserts, on load
        *   (v0.0) `ComputeStats` totals, counting only placed items, with the match bonus
        *   (v0.0) efficiency and its 20% floor
        *   (v0.0) offline earnings with gaps of 0 s, −100 s, 3 h and 3 days
        *   (v0.0) new-player setup, and repair of wall items, including 13 generators for 12 slots
        *   (v0.0) upgrade steps run in order, only newer ones
        *   (v0.0) the rate limit
        *   (v0.1) buy and sell on a fake save table:
            *   not enough cash
            *   unknown id
            *   wrong argument type
            *   sell at count 0
            *   no free slot
            *   buying a server adds it to the inventory and places nothing
            *   placing a server, "None in inventory" and "Rack is full"
            *   the match bonus: a placed Basic Server earns 1.5 $/s in an Open Frame Rack and 1 $/s in a Small Rack; an unplaced one earns 0
            *   taking a server out returns it to the inventory
            *   selling a server takes it from the inventory first
            *   selling a rack refunds only the rack and moves its servers to the inventory
            *   placing with not enough power (v0.2)
            *   selling a needed generator (v0.2)
        *   the repair rule, for both slot items and servers inside racks, and (v0.2) servers beyond the power taken out
        *   tile clearing opens a rack slot (v0.3)
        *   (v0.4) each fixture in file 18 upgrades to `Config.SaveVersion` and passes `Reconcile` and `repair`
    *   **Fake data only**: checks use fake data tables and never touch the DataStore.

#### 17. `src/Server/Main.server.luau` (Modify, v0.0, changed in each version)

*   **Type / Scope**: Server Script.
*   **Proposed Changes**:
    *   **Remove**: the hello-world print.
    *   **On startup, in order**:
        1. `Log.start()`
        2. `Net.setup()`
        3. In Studio, `SelfChecks.run()`
        4. `PlotService.init()`
    *   **Service shape** (review C16): services never require `Main` or each other upward. `Inventory`, `Log` and `DataCenterConfig` are leaf modules. `Main` passes the save table to each service's `join(player, data)`.
    *   **On `PlayerAdded`**:
        1. `PlotService.claim` (stop if the server is full)
        2. `DataService.load` (repair happens inside; stop and release the plot on nil)
        3. `EconomyService.join` (v0.1: offline earnings, leaderstats)
        4. `PlotService.join` (build, move the character)
        5. `TutorialService.join` (v0.4)
    *   **On `PlayerRemoving`**: `PlotService.release`, then `DataService.release`.
    *   **Players already in game**: handles players who joined before the script ran.

#### 18. `src/Server/Fixtures/save_v1.luau` (Create, v0.4)

*   **Type / Scope**: Server ModuleScript returning a table.
*   **Proposed Changes**:
    *   A realistic version-1 save: cash, a mix of racks, servers, generators and cooling, placements with partly filled racks of different tiers, cleared tiles, wood, an axe, and some tutorial flags.
    *   Used by the self-checks and by `/loadsave`.
    *   Each future save version adds its own fixture file. Old fixtures are never edited.

#### 19. `src/Client/Main.client.luau` (Modify, v0.1, changed in v0.3, v0.4)

*   **Type / Scope**: Client LocalScript.
*   **Proposed Changes**:
    *   Replaces the hello-world print.
    *   Waits for `ReplicatedStorage.Remotes`, then starts `UIController` and `TutorialController` (v0.4).

#### 20. `src/Client/UIController.luau` (Create v0.1, changed in v0.2, v0.3, v0.4)

*   **Type / Scope**: Client ModuleScript.
*   **Proposed Changes**:
    *   **Building the UI**: builds the `ScreenGui` in code with a `UIScale`, scale-based sizes, and tap targets of at least 44 px. `ScreenInsets` keeps it clear of the top bar.
    *   **HUD**: cash and income per second, with income shown to one decimal under 10.
        *   v0.2 adds a power used/available bar, heat vs cooling, and a red "Running at 63%" banner while efficiency is below 1.
        *   v0.3 adds the wood count.
    *   **Shop**: one tab each for Racks, Servers, Power and Cooling (v0.2), and Tools (v0.3). Each item has a Buy and a Sell button. Each rack shows its tier and server spaces; each server shows its tier and its matching rack.
    *   **Inventory** (v0.1): an Inventory button opens a list of unplaced servers. Choosing one lists the player's racks with a free space, each marked "Match +50%" when its tier equals the server's; choosing a rack calls `ShopRequest("place", id, slot)`. The same panel lists each rack's servers with a "Take out" button that calls `ShopRequest("unplace", nil, slot, index)`. Everything shown comes from `StateUpdate`.
        *   Buttons call `ShopRequest` and show the returned message as a toast.
        *   v0.1 to v0.2 also has a "Buy floor space" button.
    *   **Popups and buttons**: an offline-earnings popup when the first `StateUpdate` has `offlineEarned > 0`. Selling wood is the stand's own prompt (v0.3), and its result arrives as a toast in `StateUpdate.message`.
    *   **Source of state**: reads only `StateUpdate`, never parts in the Workspace.

#### 21. `src/Client/ChopController.luau` (Not created)

*   **Dropped at v0.3**: a Tool's `Activated` event already fires on the server for a click or a tap, and the default `Animate` script plays the swing when the server adds a `toolanim` value, so this file had nothing left to do.

#### 22. `src/Client/TutorialController.luau` (Create, v0.4)

*   **Type / Scope**: Client ModuleScript.
*   **Proposed Changes**:
    *   **On a `TutorialStep` step id**: shows that step's popup text and its arrow or highlight. For `chop` and `expand`, the arrow points at the nearest tree on the player's plot; for `sellWood`, at their stand; for `buyRack` and `buyServer`, the Shop button is highlighted; for `placeServer`, the Inventory button.
    *   **Closing**: a "Got it" button hides the popup text but keeps pointing. A "Skip tutorial" button calls `TutorialSkip`.
    *   **As built**: the tree and stand get a `Highlight` and a bouncing arrow; the arrow moves to the next tree when one falls. The menu buttons get a pulsing outline.

#### 23. `README.md` (Modify, v0.0, then v0.4)

*   **Type / Scope**: Docs.
*   **Proposed Changes**:
    *   **Setup**:
        1. Install Argon and Rokit, then run `rokit install` (installs Wally).
        2. Run `wally install`.
        3. Run `argon serve`.
        4. In Studio, publish the place, turn on Studio access to API services, and set the max players to 6.
    *   **How to run the self-checks**: start a Studio playtest and read Output.
    *   **Debug commands.**
    *   **Release checklist** (v0.4):
        *   All self-checks pass, and the version's "done when" list is done.
        *   Publish with "Migrate to latest update" when the save layout changed.
        *   Max players is 6.
        *   Tag `vX.Y.0`.
        *   Add the line to `docs/CHANGELOG.md`.

#### 24. `docs/CHANGELOG.md` (Create, v0.1)

*   **Type / Scope**: Docs.
*   **Proposed Changes**: One line per release: git tag, Roblox place version number, save version, and a one-sentence change summary. It also records the store switch to `DataCenter_live` at v0.4.

#### 25. `design_draft.md` and `concepts_brief.md` (Delete after finalizing)

*   **Type / Scope**: Working drafts.
*   **Proposed Changes**: Removed once this document is saved to `docs/designs/`, so only one copy of the plan exists.

### Verification Plan

*   **Build**: `wally install`, then `argon serve` into an empty published place. The place must start with no errors in Output.
*   **Self-checks**: every Studio playtest runs `SelfChecks.run()`. Output must show `[DC][SelfChecks] all passed` before any version is tested by hand.
*   **Static analysis**: none required. Selene and StyLua are optional.
*   **Per-version manual checks** (the "done when" lists under Goals), run in Studio and then in a published test place:
    *   **v0.1**:
        1. Buy an Open Frame Rack and three Basic Servers: they appear in the inventory and cash doesn't rise. Place two: income shows 3 $/s (1.5 each). Placing the third is refused ("Rack is full"). Sell the rack: both servers return to the inventory and income drops to 0.
        2. Leave and rejoin: the values match.
        3. Buy, then stop the server at once: nothing is lost.
        4. Join from a second Studio client with the same account: the second session is refused.
        5. Fire forged `ShopRequest`s from the command bar: they are refused, and the refusal counts appear in Output.
        6. Run `/away 20`: the offline popup shows, and only 8 hours count.
    *   **v0.2**: run the uncoached tester sessions, and test selling a needed generator.
    *   **v0.3**: with a new save ($0), time how long it takes to afford the first rack and server from wood (about 2 minutes or less); time the first tile clear with the Hand Axe (about 20 s or less); tick off the chopping-feel checklist.
    *   **v0.4**:
        1. Run a local server test with 2 to 6 players.
        2. Try a cross-plot chop and a cross-plot stand sale.
        3. Rejoin and land on a different plot.
        4. Shut down the server during play.
        5. Complete the tutorial on the Device Emulator (a small phone) and on PC, checking the steps fire in order: chop, sell wood, buy rack, buy server, power, heat, expand.
        6. Check every tap target.
*   **Not testable in Studio**: a session lock held by another live server during fast rejoins. Test it once in the published place with two servers.

--------------------------------------------------------------------------------

*Drafted with EGM*
