# Manual Placement Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:**
- Racks are bought into the inventory, and the player places each one on cleared tiles of their own plot.
- Racks are sized by tier, and slots are counted by tier.
- Servers are placed by walking to a rack and picking the slot in a rack panel.

**Architecture:**
- **Rules:** all rules stay in `src/Server/Inventory.luau` as functions that only touch the save table, and `SelfChecks` tests them on fake saves.
- **Shared maths:** footprint and slot maths go in `DataCenterConfig`, so the server and the client preview use the same code.
- **Server:** `EconomyService` checks argument types and the player's position, calls Inventory, then calls `changed()`.
- **Client:** placing racks is a new `PlacementController`. The rack panel lives in `UIController`, next to the other panels.

**Tech Stack:** Luau `--!strict`, Argon sync into Studio, ProfileStore, Studio MCP for playtests.

**Spec:** `docs/superpowers/specs/2026-12-16-manual-placement-design.md`. Read it and `docs/handovers/2026-12-16-handoff.md` before Task 1.

## Global Constraints

- **Footprints:** T1–T2 racks cover 1×1 tile; T3–T4 cover 1×2 and can be turned to 2×1; T5 covers 2×2.
- **Slots:** a tier-N rack has N slots, and a tier-N server fills N adjacent slots.
- **Unchanged:** prices, income, power, heat, and `MatchBonus = 1.5` when tiers are equal.
- **Save version:** `SaveVersion` stays 1 and `DataStoreName` stays `DataCenter_live`, because v0.4 is unpublished. **If v0.4 gets published before this ships, stop and switch to `SaveVersion = 2` with a migration step and a new `save_v2` fixture, as the spec says.**
- **Rack save format:** `placements["x,y"] = { rack = id, turned = boolean, servers = { ["<startSlot>"] = serverId } }`. A rack is keyed by its anchor (lowest x, lowest y), and the servers' keys are strings.
- **Generators and cooling** keep placing themselves on the walls (`p1..p12`, `c1..c12`).
- **`Config.RackRange = 12`**, measured from the character to the centre of the rack model.
- **Refusal text, exactly:**
  - "None in inventory"
  - "Doesn't fit there"
  - "Clear the trees first"
  - "Something's already there"
  - "No rack there"
  - "No server there"
  - "Not enough power"
- **Tap targets:** every one is at least 44 px (`TAP` in UIController).
- **Repair** never deletes an owned item. Anything it can't keep placed goes back to the inventory.

## Review Focus

1. **A Studio save from before this change** has `servers` as an array (`{ "srv_basic" }`). Repair must move those servers to the inventory and keep the rack placed if its tile is valid. The test is in Task 2.
2. **Forged requests:** a `turned` that isn't a boolean, or a start slot of `0`, `1.5`, `99` or a string, must be refused, never an error. Tests are in Tasks 2 and 4.
3. **A 2×2 or 1×2 rack at the grid edge** (`"7,7"`, or `"7,1"` turned) must show red in the preview and be refused with "Doesn't fit there". The test is in Task 1.
4. **The rack panel left open** while that rack is picked up or sold must close or redraw from the new state, never act on a stale rack. Checked by playtest in Task 5.
5. **A large rack covering the starting tile** must not trap the wood stand or the spawn point inside it. Task 3 moves both off the grid; checked by playtest in Task 3.

## Testing

There is no test runner outside Studio. Self-checks are assert blocks in `src/Server/SelfChecks.luau`, run when a Studio playtest starts.

**Run the checks:**
1. `argon serve` is running and the Studio plugin is connected.
2. Start a playtest with Studio MCP `start_stop_play`, then read `get_console_output`.
3. **Pass:** `[DC][SelfChecks] all passed`. **Fail:** `[DC][SelfChecks] FAILED "<check name>": <message>`.
4. Stop the playtest before the next edit.

Between Tasks 2 and 4 the server loads and the checks pass, but buying and placing in play may misbehave until Task 4 is done. Play-testing starts at Task 4.

---

### Task 1: Footprints and slots in Config

**Files:**
- Modify: `src/Shared/DataCenterConfig.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- **Item fields:**
  - Racks: `slots: number` (= tier) and `size: { number }` (`{1,1}`, `{1,2}` or `{2,2}` as `{x, y}`).
  - Servers: `slots: number` (= tier).
  - Remove `spaces` in Task 2, once Inventory stops using it. Keep it for now.
- **Types:**
  ```lua
  export type RackPlacement = { rack: string, turned: boolean?, servers: { [string]: string } }
  export type Placement = string | RackPlacement
  ```
- **Functions:**
  - `Config.RackRange = 12`
  - `Config.RackTiles(rackId: string, anchorKey: string, turned: boolean): { string }?`. Returns the covered tile keys in grid order, or nil if the anchor isn't a tile, the id isn't a rack, or any covered tile is off the grid. Turned swaps x and y; it does nothing for square racks.
  - `Config.TakenTiles(placements: { [string]: Placement }): { [string]: string }`. Maps each covered tile to its rack's anchor. Racks with invalid tiles are skipped.
  - `Config.ServerFits(contents: RackPlacement, serverId: string, startSlot: number): boolean`. True only if:
    - `startSlot` is a whole number of at least 1;
    - `startSlot + slots − 1` ≤ the rack's slots;
    - no server already in the rack covers any of those slots.
  - `Config.TileOffset(key: string): Vector3?`. A tile's centre relative to the plot centre at y = 0, moved here from `PlotService.tileOffset`.
  - `Config.RackModel(rackId: string, anchorKey: string, turned: boolean): (Vector3?, Vector3?)`. Returns the rack model's centre (relative to the plot centre, floor level y = 0) and its size.
    - **Default sizes:** 1×1 is `(5, 9, 3)`; 1×2 is `(5, 10, 15)`, long along Z, or `(15, 10, 5)` when turned; 2×2 is `(15, 12, 15)`.
    - **Centre:** the mean of the covered tiles' centres.

- [ ] **Step 1: Write the failing check.** Add it after "stats count only placed items":

```lua
check("rack footprints and server slots", function()
	assert(table.concat(Config.RackTiles("rack_frame", "4,4", false) :: any, ";") == "4,4", "1x1")
	assert(table.concat(Config.RackTiles("rack_standard", "4,4", false) :: any, ";") == "4,4;4,5", "1x2 runs along y")
	assert(table.concat(Config.RackTiles("rack_standard", "4,4", true) :: any, ";") == "4,4;5,4", "turned runs along x")
	assert(table.concat(Config.RackTiles("rack_quantum", "3,3", false) :: any, ";") == "3,3;4,3;3,4;4,4", "2x2")
	assert(Config.RackTiles("rack_quantum", "7,7", false) == nil and Config.RackTiles("rack_dense", "7,1", true) == nil, "off the grid")
	assert(Config.RackTiles("srv_basic", "4,4", false) == nil and Config.RackTiles("rack_frame", "r1", false) == nil, "bad ids")
	local taken = Config.TakenTiles({ ["4,4"] = { rack = "rack_dense", turned = true, servers = {} }, p1 = "gen_diesel" })
	assert(taken["4,4"] == "4,4" and taken["5,4"] == "4,4" and taken["4,5"] == nil, "taken tiles point at the anchor")
	local dense = { rack = "rack_dense", servers = { ["1"] = "srv_basic", ["3"] = "srv_basic" } }
	assert(Config.ServerFits(dense, "srv_basic", 2) and Config.ServerFits(dense, "srv_basic", 4), "single gaps")
	assert(not Config.ServerFits(dense, "srv_blade", 1) and not Config.ServerFits(dense, "srv_blade", 4), "a T2 needs two free slots")
	assert(not Config.ServerFits(dense, "srv_basic", 0) and not Config.ServerFits(dense, "srv_basic", 1.5) and not Config.ServerFits(dense, "srv_basic", 5), "forged slots")
	assert(Config.ServerFits({ rack = "rack_dense", servers = {} }, "srv_ai", 1), "one T4 fills a T4 rack")
end)
```

- [ ] **Step 2: Run the checks.** Expected: `FAILED "rack footprints and server slots"` (`RackTiles` is nil).
- [ ] **Step 3: Implement.** Add the item fields to every rack and server row, plus the load-time asserts:
  - `slots == tier` on racks and servers;
  - a rack's `size` is one of the three footprints.

  Then add the functions above. Change `PlotService` (`tileOffset`) and `ForestService` to call `Config.TileOffset`, plus `FLOOR_TOP` where they need the floor height, and delete `PlotService.tileOffset`.
- [ ] **Step 4: Run the checks.** Expected: `all passed`.
- [ ] **Step 5: Commit.** `git commit -m "Add rack footprints and server slots to Config"`

### Task 2: Placement rules in Inventory

**Files:**
- Modify: `src/Server/Inventory.luau`
- Modify: `src/Shared/DataCenterConfig.luau` (remove `spaces`)
- Modify: `src/Server/Fixtures/save_v1.luau`
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- **Consumes** from Task 1: `Config.RackTiles`, `Config.TakenTiles`, `Config.ServerFits`.
- **Produces:**
  - `Inventory.rackAnchors(data): { string }`: anchors of placed racks, in `Config.TileKeys` order. Replaces `rackSlots`; delete `rackSlots`.
  - `Inventory.placeRack(data, rackId: string, anchorKey: string, turned: boolean): (boolean, string)`. Refusals, in order:
    1. "Unknown item" (not a rack)
    2. "None in inventory"
    3. "Doesn't fit there"
    4. "Clear the trees first"
    5. "Something's already there"

    Success message: `Placed {name}`.
  - `Inventory.pickUpRack(data, anchorKey: string): (boolean, string)`. Refuses with "No rack there"; on success returns "Moved to inventory".
  - `Inventory.placeServer(data, serverId: string, anchorKey: string, startSlot: number): (boolean, string)`. Refusals, in order:
    1. "Unknown item"
    2. "None in inventory"
    3. "No rack there"
    4. "Doesn't fit there"
    5. "Not enough power"
  - `Inventory.unplaceServer(data, anchorKey: string, startSlot: number): (boolean, string)`. Refuses with "No server there". Looks up `servers[tostring(startSlot)]`.
- **Behaviour changes:**
  - `Inventory.buy`: a rack only adds to `items`. "No free slot" no longer exists.
  - `Inventory.sell` of a rack takes an unplaced one first. Otherwise it picks up the last placed one in grid order, and its servers go to the inventory.
  - `Inventory.removeServer` takes from the inventory first, then from the last rack in grid order at its highest start slot.
  - `placeFree` and `addItem` handle Power and Cooling only.
- **`Inventory.repair`** steps:
  - **0. Forest:** unchanged.
  - **1. Wall slots:** wall slots keep their current rule.
  - **1. Racks:** go through rack entries in `TileKeys` order. Remove a rack (`removed {rack} from {anchor}`) if any of these hold:
    - the anchor isn't a tile;
    - the id isn't a rack;
    - `RackTiles` is nil;
    - a covered tile isn't cleared;
    - a covered tile is already taken by an earlier rack.

    The rack stays owned. If `turned` isn't a boolean, set it to `false`.
  - **1. Servers in a kept rack:** go through the `servers` keys in numeric order. Keep a server only if its key is a string of a whole number, its id is a server, and `ServerFits` passes against the ones already kept. Otherwise remove it, with the fix `removed {id} from rack {anchor}`.
  - **2. Extras:** remove items placed beyond their count, last first.
  - **3. Unplaced items:** only Power and Cooling are placed in free wall slots.
  - **4. Power:** take servers out from the last rack, highest start slot first.

- [ ] **Step 1: Write the failing checks.**
  - **Replace** "servers: placing…", "repair: racks…" and "repair: servers beyond the power…" with the three checks below.
  - **"shop: buying…":** keep everything except the "fill rack tiles" loop and the "No free slot" assert. Keep the `clearTile` asserts.
  - **"power: placing…":** keep its meaning.
    - Place a `rack_quantum` at `"3,3"` on `land(49)`.
    - Five `srv_basic` go in slots 1–5; that is 5 power.
    - A sixth basic needs a second rack; use `rack_frame` at `"1,1"`. Its place is refused with "Not enough power".
    - The rest is unchanged.
  - **"stats count only placed items" and "efficiency":** change each `servers` array to string keys (`{ "a", "b" }` becomes `{ ["1"] = "a", ["2"] = "b" }`). `ComputeStats` doesn't check fit, so every value and expected number stays the same.
  - **"forest: tiles…":** replace `#Inventory.rackSlots(data) == 1` with `#Inventory.rackAnchors(data) == 0`.

```lua
check("racks: placing on cleared land, picking up, selling", function()
	local data = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" } -- tiles 1,1..7,1 and 1,2
	assert(Inventory.buy(data, "rack_frame") and next(data.placements) == nil, "a bought rack waits in the inventory")
	local _, message = Inventory.placeRack(data, "rack_small", "1,1", false)
	assert(message == "None in inventory", "none to place")
	_, message = Inventory.placeRack(data, "rack_frame", "4,4", false)
	assert(message == "Clear the trees first", "uncleared tile")
	_, message = Inventory.placeRack(data, "rack_frame", "8,1", false)
	assert(message == "Doesn't fit there", "off the grid")
	assert(Inventory.placeRack(data, "rack_frame", "1,1", false), "place on cleared land")
	assert(Inventory.buy(data, "rack_standard"), "buy a 1x2")
	_, message = Inventory.placeRack(data, "rack_standard", "1,1", true)
	assert(message == "Something's already there", "overlap")
	_, message = Inventory.placeRack(data, "rack_standard", "2,1", false)
	assert(message == "Clear the trees first", "2,2 isn't cleared")
	assert(Inventory.placeRack(data, "rack_standard", "2,1", true), "turned fits 2,1 and 3,1")
	assert(Inventory.buy(data, "srv_gpu") and Inventory.placeServer(data, "srv_gpu", "2,1", 1), "fill it")
	assert(Inventory.pickUpRack(data, "2,1") and data.placements["2,1"] == nil, "pick up")
	assert(Inventory.unplaced(data).rack_standard == 1 and Inventory.unplaced(data).srv_gpu == 1, "rack and server back in the inventory")
	assert(not Inventory.pickUpRack(data, "2,1"), "nothing left to pick up")
	assert(Inventory.buy(data, "rack_frame") and Inventory.sell(data, "rack_frame"), "sell")
	assert(data.placements["1,1"] ~= nil, "selling takes the unplaced rack first")
	assert(Inventory.sell(data, "rack_frame") and data.placements["1,1"] == nil, "then picks up a placed one")
end)

check("servers: slots by tier, gaps, match bonus, selling", function()
	local data = { cash = 1e6, items = { gen_gas = 1 }, placements = { p1 = "gen_gas" }, clearedTiles = land(8), tool = "axe_hand" }
	assert(Inventory.buy(data, "rack_dense"), "buy a T4 rack")
	-- land(8) clears 1,1..7,1 and 1,2, so a 1x2 at 1,1 (covers 1,1 and 1,2) fits:
	assert(Inventory.placeRack(data, "rack_dense", "1,1", false), "T4 rack placed")
	for _ = 1, 4 do assert(Inventory.buy(data, "srv_basic")) end
	for slot = 1, 4 do assert(Inventory.placeServer(data, "srv_basic", "1,1", slot), `basic in slot {slot}`) end
	assert(near(Config.ComputeStats(data.placements).income, 4), "four T1 in a T4 rack earn 1 each")
	assert(Inventory.unplaceServer(data, "1,1", 2), "take one out")
	assert(data.placements["1,1"].servers["3"] == "srv_basic", "a gap is kept")
	assert(Inventory.buy(data, "srv_blade"))
	local _, message = Inventory.placeServer(data, "srv_blade", "1,1", 2)
	assert(message == "Doesn't fit there", "T2 refused where one slot is free")
	_, message = Inventory.placeServer(data, "srv_basic", "1,1", 1.5)
	assert(message == "Doesn't fit there", "forged slot")
	_, message = Inventory.placeServer(data, "srv_basic", "9,9", 1)
	assert(message == "No rack there", "no rack")
	for slot = 1, 4 do Inventory.unplaceServer(data, "1,1", slot) end
	assert(Inventory.buy(data, "srv_ai") and Inventory.placeServer(data, "srv_ai", "1,1", 1), "one T4 fills it")
	assert(near(Config.ComputeStats(data.placements).income, 750), "T4 in T4: 500 × 1.5")
	assert(Inventory.sell(data, "srv_basic") and data.items.srv_basic == 3, "selling a server takes from the inventory first")
end)

check("repair: racks on bad land, old array servers, power", function()
	local data = {
		items = { rack_frame = 2, rack_standard = 1, srv_basic = 3, gen_diesel = 1 },
		clearedTiles = land(8), tool = "axe_hand",
		placements = {
			p1 = "gen_diesel",
			["1,1"] = { rack = "rack_frame", servers = { "srv_basic" } }, -- an old array: the server goes to the inventory
			["2,1"] = { rack = "rack_standard", turned = true, servers = { ["1"] = "srv_basic" } }, -- covers 2,1 and 3,1
			["3,1"] = { rack = "rack_frame", servers = {} }, -- overlaps the rack above: back to the inventory
			["5,5"] = { rack = "rack_frame", servers = {} }, -- uncleared
		},
	}
	Inventory.repair(data)
	assert(data.placements["1,1"] and next(data.placements["1,1"].servers) == nil, "rack kept, array server taken out")
	assert(data.placements["3,1"] == nil and data.placements["5,5"] == nil, "overlapping and uncleared racks unplaced")
	assert(Inventory.unplaced(data).rack_frame == 1 and Inventory.unplaced(data).srv_basic == 2, "nothing deleted")
	data.placements["2,1"].servers = { ["1"] = "srv_basic", ["2"] = "srv_basic", ["3"] = "srv_basic" }
	data.items.srv_basic, data.placements.p1, data.items.gen_diesel = 3, nil, 0
	Inventory.repair(data)
	assert(next(data.placements["2,1"].servers) == nil, "no power: servers out, highest slot first")
end)
```

- [ ] **Step 2: Run the checks.** Expected: `FAILED "racks: placing on cleared land…"` (`placeRack` is nil).
- [ ] **Step 3: Implement** the Inventory changes listed under Interfaces. Remove `spaces` from Config and its load assert.
- [ ] **Step 4: Rewrite the fixture.** Rewrite `save_v1.luau` to the new layout, keeping `version = 1`, and update its header comment.
  - **Racks:**
    - `rack_frame` at `"4,4"` with `{ ["1"] = "srv_basic" }`
    - `rack_small` at `"3,4"` with `{ ["1"] = "srv_blade" }`
    - `rack_standard` at `"5,4"`, `turned = false`, covering `5,4` and `5,5`, with `{ ["1"] = "srv_gpu" }`
  - **Cleared tiles:** add `"5,5"` to `clearedTiles`.
  - **Items:** `srv_basic = 3` and `srv_blade = 2`, so spares wait in the inventory.
  - **Tutorial:** add `placeRack = true` to `tutorialDone`.
  - **Totals to check:** power used is 36 of 45, heat is 47 against 55 cooling.
- [ ] **Step 5: Run the checks.** Expected: `all passed`, including "every stored example save loads cleanly".
- [ ] **Step 6: Commit.** `git commit -m "Place racks by hand and servers by slot in Inventory"`

### Task 3: Drawing racks, prompts, stand and spawn

**Files:**
- Modify: `src/Server/Services/PlotService.luau`
- Modify: `src/Server/Services/ForestService.luau`

**Interfaces:**
- **Consumes:** `Config.RackModel`, `Config.TileOffset`, `Config.ServerFits` (Task 1), and `Inventory.rackAnchors` (Task 2).
- **Produces:**
  - **Rack model:** each placed rack is built as a `Model` named after its anchor key, in the plot's `Items` folder.
    - It carries the attributes `Anchor = anchorKey` and `RackId = id`.
    - Its `PrimaryPart` is the body.
    - It has one panel per slot on the +Z face, slot 1 at the top. A server's panel spans its slots and is lit in the server's colour (red while overheated), as today.
  - **"Open rack" prompt:** `ActionText = "Open rack"`, `ObjectText = <rack name>`, `KeyboardKeyCode = E`, `HoldDuration = 0`, `MaxActivationDistance = Config.RackRange`, `RequiresLineOfSight = false`. The client handles it.
  - **"Pick up" prompt:** `ActionText = "Pick up"`, `KeyboardKeyCode = F`, `HoldDuration = 1`, `UIOffset = Vector2.new(0, 60)`, so it sits apart from the "Open rack" prompt.
  - `PlotService.onPickUp(listener: (owner: Player, anchorKey: string) -> ())`. Called when the **plot's owner** triggers a "Pick up" prompt; triggers by others are ignored.
  - `PlotService.rackPosition(player: Player, anchorKey: string): Vector3?`. The world centre of that player's rack model, or nil.
- **Decision** (changes the spec's request list): **pick-up goes through the prompt's server-side `Triggered`**, like the wood stand, not through a `"pickUpRack"` ShopRequest. This needs no remote, and the prompt range is checked on the server.
- **Decision** (Review Focus 5): **the wood stand moves to `origin + (0, 1.5, HALF + 5)`**, just outside the plot's front edge. **The spawn moves to `origin + (0, FLOOR_TOP + 3, HALF + 9)`**. That way no rack footprint can cover either. Update the comments in both files.

- [ ] **Step 1: Run the checks.** Expected: still `all passed`. This task is drawn in the world; there's no assert for it.
- [ ] **Step 2: Implement** the PlotService build from `data.placements` racks, the prompts, `onPickUp`, `rackPosition`, and the stand and spawn moves.
- [ ] **Step 3: Playtest.**
  1. Run `/loadsave save_v1`.
  2. Inspect `Workspace.Plots.Plot1.Items` with Studio MCP `search_game_tree` and `inspect_instance`. Expected: three rack Models with `Anchor` attributes; the 1×2 at `5,4` is 15 studs long in Z; each rack has two prompts.
  3. Take a `screen_capture` of the plot. Expected: the stand and spawn sit outside the front edge.
- [ ] **Step 4: Commit.** `git commit -m "Draw racks by footprint with Open and Pick up prompts"`

### Task 4: Requests, StateUpdate and the tutorial

**Files:**
- Modify: `src/Server/Services/EconomyService.luau`
- Modify: `src/Server/Services/TutorialService.luau`
- Modify: `src/Server/Main.server.luau` (only if hooking `onPickUp` needs it; prefer doing it in `EconomyService.start`)
- Test: `src/Server/SelfChecks.luau`

**Interfaces:**
- **Consumes:** the Task 2 Inventory functions, and `PlotService.owns`, `PlotService.rackPosition` and `PlotService.onPickUp`.
- **`ShopRequest(action, itemId, a, b)`:**
  - `"buy" / "sell", itemId`: as today.
  - `"placeRack", rackId: string, anchorKey: string, turned: boolean`: the character's `HumanoidRootPart` must satisfy `PlotService.owns`, else refuse "Stand on your own plot".
  - `"place", serverId: string, anchorKey: string, startSlot: number`: the character must be within `Config.RackRange` of `rackPosition`, else refuse "Walk closer to the rack".
  - `"unplace", nil, anchorKey: string, startSlot: number`: same range check.
  - Any other shape: "Bad request".
- **Pick-up:** `onPickUp` calls `Inventory.pickUpRack`, then `changed()`, then `sync(player, message)`.
- **StateUpdate:**
  - `racks = { { anchor, id, turned, servers } }` in grid order;
  - `takenTiles = Config.TakenTiles(placements)`;
  - `clearedTiles = data.clearedTiles`.
  - Remove `rackSlots`.
- **Tutorial:**
  - **STEPS become nine:** insert `{ id = "placeRack", target = "inventory", text = "Place your rack on cleared ground. Open your Inventory and press Place." }` after `buyRack`.
  - **`placeServer`:** `target = "rack"`, text "Walk to your rack and open it to place your server."
  - **Triggers:**
    - `placeRack` fires after a successful rack buy when `#Inventory.rackAnchors(data) == 0`.
    - `buyServer` fires after a successful `placeRack` when the player owns no server. It no longer fires after a rack buy.
    - `expand` fires on a placeRack refusal of "Clear the trees first" or "Something's already there".
    - Remove the "No free slot" branch.

- [ ] **Step 1: Write the failing check.** Change the tutorial check:

```lua
assert(#TutorialService.STEPS == 9 and TutorialService.STEPS[4].id == "placeRack", "nine steps, placeRack fourth")
```

- [ ] **Step 2: Run the checks.** Expected: `FAILED "tutorial: who counts as a new player"`.
- [ ] **Step 3: Implement** the EconomyService and TutorialService changes above.
- [ ] **Step 4: Run the checks.** Expected: `all passed`.
- [ ] **Step 5: Playtest forged requests** from the Client with `execute_luau`. Each must return `false` with the message shown, and Output must show no error:

```lua
local r = game.ReplicatedStorage.Remotes.ShopRequest
print(r:InvokeServer("placeRack", "rack_frame", "4,4", "yes")) -- false Bad request
print(r:InvokeServer("place", "srv_basic", "4,4", "1"))        -- false Bad request
print(r:InvokeServer("place", "srv_basic", "4,4", 0))          -- false (range or Doesn't fit there)
```

- [ ] **Step 6: Commit.** `git commit -m "Wire rack placement requests, state and tutorial steps"`

### Task 5: Inventory panel, rack panel and the rack arrow

**Files:**
- Modify: `src/Client/UIController.luau`
- Modify: `src/Client/TutorialController.luau`

**Interfaces:**
- **Consumes:** the StateUpdate fields from Task 4, and the rack Models and prompts from Task 3.
- **Produces, for Task 6:**
  - `UIController.request(action: string, itemId: string?, a: any?, b: any?, onDone: ((ok: boolean) -> ())?)`. Replaces the local `request`.
  - `UIController.getState(): any`
  - `UIController.placeRackHandler: ((rackId: string) -> ())?`. Set by PlacementController; the Inventory panel's "Place" button calls it.
- **Inventory panel:**
  - A "Racks waiting to be placed" section: one row per unplaced rack with a "Place" button.
  - Unplaced servers show the detail "Walk to a rack and open it to place this", with no button.
  - Remove the racks list and `choosingServer`.
- **Rack panel:** a `panel("Rack")`.
  - **Opening:** it opens when the local player triggers an "Open rack" prompt on their own plot. Use `ProximityPromptService.PromptTriggered` on the client, and check the prompt's Model `Anchor` attribute and plot `OwnerUserId`.
  - **Other plots:** on start, and on `DescendantAdded` under `Workspace.Plots`, set `Enabled = false` on prompts of plots not owned by the local player.
  - **Layout:** rows of at least `TAP` height, slot 1 at the top. A filled block shows the server name and spans `slots × TAP` in height.
  - **Empty slot:** tapping it lists the unplaced servers. Each row shows "Fits" or "Doesn't fit" from `Config.ServerFits`, and "Match +50%" when tiers match. Tapping a row sends `place`.
  - **Filled block:** tapping it offers "Take out", which sends `unplace`.
  - **Closing:** the panel closes when the rack's anchor is no longer in `state.racks`, or when the character is more than `Config.RackRange + 2` from the rack. Check this in `onState`. **It redraws on every `onState` where that rack's servers changed.**
- **TutorialController:** new target `"rack"` points at the player's rack Model nearest the character, with the same `pointAt` as the stand.

- [ ] **Step 1: Implement.**
- [ ] **Step 2: Playtest** with `/resetplot`, `/givecash 5000` and `/skiptutorial` off:
  1. Buy a rack. Expected: no rack appears in the world, and the Inventory shows it under "waiting".
  2. Walk to the rack placed by `/loadsave save_v1` and press the prompt. Expected: the panel shows 1–3 slots.
  3. Place a Basic Server in slot 1, then take it out. Expected: a toast each time, and the panel redraws.
  4. With the panel open, hold "Pick up". Expected: the panel closes (Review Focus 4).
  5. Take a `screen_capture` of the panel on the phone emulator. Expected: every button is at least 44 px.
- [ ] **Step 3: Commit.** `git commit -m "Add the rack panel and move server placing out of the inventory"`

### Task 6: PlacementController (the see-through preview)

**Files:**
- Create: `src/Client/PlacementController.luau`
- Modify: `src/Client/Main.client.luau` (start it after UIController)

**Interfaces:**
- **Consumes:**
  - from Task 5: `UIController.request`, `UIController.getState` and `UIController.placeRackHandler`;
  - from Task 1: `Config.RackTiles`, `Config.RackModel` and `Config.TileOffset`.
- **Produces:** `PlacementController.start()`. It sets `UIController.placeRackHandler`.

**Behaviour:**
- **Before writing code,** call Studio MCP `get_best_practices` with the query "Input Action System" and follow it.
  - Inputs go through an `InputContext` created in code: actions **Turn** (R, gamepad Y), **Place** (left mouse, gamepad A) and **Cancel** (Escape, gamepad B).
  - The context's `Enabled` is true only while the preview is open.
- **The preview:** a see-through (`Transparency = 0.5`, `CanCollide = false`, `CanQuery = false`) copy of the rack's box, at `Config.RackModel`'s size.
- **Moving it:**
  - On desktop it follows the mouse on `RenderStepped`.
  - On phones it moves on `UserInputService.TouchTapInWorld`.
  - Raycast from the camera through the pointer against the **local player's plot `Floor` only**.
  - The hovered tile becomes the anchor: `x = floor((hit.X − origin.X + HALF) / TileSize) + 1`, and the same for y with Z.
- **Colour:** green `(80, 220, 120)` when the tiles from `RackTiles` exist, are all in `state.clearedTiles`, and none are in `state.takenTiles`. Otherwise red `(230, 70, 70)`.
- **Bottom bar:** "Turn", "Place" and "Cancel" buttons, each `TAP` tall. Hide the bar and the preview on Cancel or after a successful place.
- **A refused place** shows the server's toast, and the preview stays open.

- [ ] **Step 1: Implement.**
- [ ] **Step 2: Playtest:**
  1. Buy a `rack_standard`, press Place, and move the pointer onto the trees. Expected: red.
  2. Move it onto cleared tiles. Expected: green.
  3. Press R. Expected: it turns.
  4. Click. Expected: the rack appears in the world.
  5. Try `"7,7"` with a 2×2 rack. Expected: red, and if forced, "Doesn't fit there" (Review Focus 3).
  6. Repeat on the phone emulator with taps.
- [ ] **Step 3: Commit.** `git commit -m "Add the rack placement preview"`

### Task 7: Full run and docs

**Files:**
- Modify: `docs/CHANGELOG.md`, `docs/handovers/2026-12-16-handoff.md`, `docs/designs/build-a-data-center-v0.4.md` (the save-layout and Inventory sections, to the new rack format)

- [ ] **Step 1: Play the tutorial from `/resetplot` to the end.** Expected: the nine steps fire in order (chop, sellWood, buyRack, placeRack, buyServer, placeServer, power, heat, expand), and Output has no errors.
- [ ] **Step 2: Run `/loadsave save_v1`.** Expected: power 36 of 45, the three racks drawn as described in Task 2, and `all passed`.
- [ ] **Step 3: Update the docs.**
  - CHANGELOG: add a line under v0.4, which is still unpublished.
  - HANDOFF: mark manual placement done.
  - Design doc: record the rack save format and the deviations (pick-up through the prompt; the stand and spawn moved off the grid).
- [ ] **Step 4: Commit and open a PR into `dev`,** when the humans ask.
