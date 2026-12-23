--!strict
-- SelfChecks: assert-based checks run when the server starts in Studio.
-- The first failure stops the server with the check's name. Fake data only; never the DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Building = require(ReplicatedStorage.Building)
local Config = require(ReplicatedStorage.DataCenterConfig) -- checks its own items on load
local Construction = require(script.Parent.Construction)
local DataService = require(script.Parent.Services.DataService)
local BuildingService = require(script.Parent.Services.BuildingService)
local EconomyService = require(script.Parent.Services.EconomyService)
local ForestService = require(script.Parent.Services.ForestService)
local HubService = require(script.Parent.Services.HubService)
local Inventory = require(script.Parent.Inventory)
local Log = require(script.Parent.Log)
local MapService = require(script.Parent.Services.MapService)
local Migrations = require(script.Parent.Services.Migrations)
local WildlifeService = require(script.Parent.Services.WildlifeService)
local Net = require(script.Parent.Net)
local TutorialService = require(script.Parent.Services.TutorialService)
local SettingsService = require(script.Parent.Services.SettingsService)

local SelfChecks = {}

local function check(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		error(`[DC][SelfChecks] FAILED "{name}": {err}`, 0)
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

-- The first two tiles: "1,1", then "2,1".
local T1, T2 = Config.TileKeys[1], Config.TileKeys[2]

-- Cleared land for a fake save: the first count tiles of a 7-wide block from 1,1, row by row, whatever
-- the grid's size (so land(8) is 1,1..7,1 and 1,2).
local function land(count: number): { [string]: boolean }
	local tiles = {}
	for i = 0, count - 1 do
		tiles[`{i % 7 + 1},{i // 7 + 1}`] = true
	end
	return tiles
end
local G = Config.GridSize
local OFF_GRID = `{G + 1},1` -- just past the grid's edge
local MIDDLE = Config.StartingTiles[1]
local NEXT_TO_MIDDLE = `{(G + 1) / 2},{(G + 1) / 2 + 1}` -- ring 1

function SelfChecks.run()
	check("stats count only placed items, with the match bonus", function()
		local stats = Config.ComputeStats({
			[T1] = { rack = "rack_frame", servers = { ["1"] = "srv_basic", ["2"] = "srv_basic" }, coolers = { "cool_fan" } }, -- tier 1 in tier 1: 1.5 each
			[T2] = { rack = "rack_small", servers = { ["1"] = "srv_basic" } }, -- tier 1 in tier 2: 1, no cooler: runs at the floor
			p1 = "gen_diesel",
		})
		assert(near(stats.rawIncome, 4), `raw income {stats.rawIncome}`)
		assert(near(stats.income, 3 + 1 * Config.MinEfficiency), `income {stats.income}`)
		assert(near(stats.efficiency, stats.income / stats.rawIncome), "overall efficiency")
		assert(stats.powerUsed == 3 and stats.powerCap == 5, "power")
		assert(stats.heat == 3 and stats.cooling == 5, "heat")
		assert(stats.racks[T1].efficiency == 1 and stats.racks[T2].efficiency == Config.MinEfficiency, "per rack")
		assert(stats.racks[T1].heat == 2 and stats.racks[T1].cooling == 5, "rack heat and cooling")
		local empty = Config.ComputeStats({ [T1] = { rack = "rack_frame", servers = {} } })
		assert(empty.racks[T1].efficiency == 1 and empty.efficiency == 1, "an empty rack with no cooler isn't hot")
		assert(Config.HeatLevel(1) == 0 and near(Config.HeatLevel(0.6), 0.5) and near(Config.HeatLevel(Config.MinEfficiency), 1), "heat level")
	end)

	check("cooling: tier matching and spots on a rack", function()
		-- full output on its own tier or lower, half per tier the rack is above the cooler
		assert(Config.CoolerOutput("cool_fan", "rack_frame") == 5 and near(Config.CoolerOutput("cool_fan", "rack_quantum"), 5 / 16), "fan")
		assert(Config.CoolerOutput("cool_liquid", "rack_dense") == 4000 and Config.CoolerOutput("cool_liquid", "rack_quantum") == 2000, "liquid")
		assert(Config.CoolerOutput("cool_thermo", "rack_quantum") == 16000 and Config.CoolerOutput("cool_thermo", "rack_frame") == 16000, "thermonuclear")
		local two = Config.ComputeStats({ [T1] = { rack = "rack_quantum", servers = {}, coolers = { "cool_liquid", "cool_liquid" } } })
		assert(two.racks[T1].cooling == 4000, `two loops on a quantum rack: {two.racks[T1].cooling}`)
		-- every cooler sits on the back, inside its face, and no two overlap
		local mixes = {
			{ "rack_frame", "cool_fan", "cool_fan", "cool_ac", "cool_ac", "cool_thermo" },
			{ "rack_small", "cool_immersion", "cool_ac", "cool_fan" },
			{ "rack_standard", "cool_ac", "cool_immersion", "cool_fan", "cool_ac" },
			{ "rack_dense", "cool_liquid", "cool_immersion" },
			{ "rack_quantum", "cool_liquid", "cool_liquid", "cool_thermo", "cool_fan", "cool_liquid", "cool_thermo", "cool_liquid", "cool_thermo" },
		}
		for _, mix in mixes do
			local rackId = table.remove(mix, 1) :: string
			local _, size = Config.RackModel(rackId, "5,5", 0)
			local face = size :: Vector3
			local spots = Config.CoolerLayout(rackId, mix) :: any
			assert(spots and #spots == #mix, `{rackId}: everything fits`)
			for i, a in spots do
				assert(a.id == mix[i] and a.size == Config.ItemsById[a.id].unit, "spots keep the coolers' order and sizes")
				assert(math.abs(a.offset.Z - a.size.Z / 2 - face.Z / 2) < 1e-3, `{rackId}: {a.id} is against the back`)
				assert(math.abs(a.offset.X) + a.size.X / 2 <= face.X / 2 + 1e-3 and math.abs(a.offset.Y) + a.size.Y / 2 <= face.Y / 2 + 1e-3, `{rackId}: {a.id} is inside the back`)
				for j = i + 1, #spots do
					local gap, reach = (a.offset - spots[j].offset):Abs(), (a.size + spots[j].size) / 2
					assert(gap.X >= reach.X - 1e-3 or gap.Y >= reach.Y - 1e-3, `{rackId}: {a.id} overlaps {spots[j].id}`)
				end
			end
		end
		-- each kind keeps to its own place, whatever else is on the rack
		local stack = Config.CoolerLayout("rack_quantum", { "cool_liquid", "cool_fan", "cool_thermo", "cool_immersion", "cool_ac", "cool_thermo" }) :: any
		local function bottom(i: number): number
			return stack[i].offset.Y - stack[i].size.Y / 2
		end
		local function top(i: number): number
			return stack[i].offset.Y + stack[i].size.Y / 2
		end
		assert(near(bottom(3), -6) and near(bottom(4), -6) and near(bottom(6), -6), "reactors and tanks stand on the floor, side by side")
		assert(near(top(2), 6) and near(top(5), 6), "fans and air conditioners hang from the top")
		assert(bottom(1) > top(3) - 1e-3 and top(1) < bottom(2) + 1e-3, "loops go between them")
		assert(not Config.CoolerLayout("rack_dense", { "cool_thermo", "cool_immersion" }), "tanks and reactors never stack")
		assert(not Config.CoolerLayout("rack_quantum", { "cool_thermo", "cool_thermo", "cool_thermo", "cool_thermo" }), "three reactors on a 2 x 2")
		assert(not Config.CoolerLayout("rack_frame", { "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan" }), "six fans on a 1 x 1")
		assert(not Config.CoolerLayout("rack_dense", { "cool_liquid", "cool_liquid", "cool_liquid" }), "two loops on a 1 x 2")
		assert(Config.CoolerLayout("rack_frame", {}) and not Config.CoolerLayout("rack_frame", { "srv_basic" }), "only coolers")
	end)

	check("rack footprints and server slots", function()
		assert(table.concat(Config.RackTiles("rack_frame", "4,4", 0) :: any, ";") == "4,4", "1x1")
		assert(table.concat(Config.RackTiles("rack_standard", "4,4", 0) :: any, ";") == "4,4;4,5", "1x2 runs along y")
		assert(table.concat(Config.RackTiles("rack_standard", "4,4", 2) :: any, ";") == "4,4;4,5", "facing back runs along y too")
		assert(table.concat(Config.RackTiles("rack_standard", "4,4", 1) :: any, ";") == "4,4;5,4", "a quarter turn runs along x")
		assert(table.concat(Config.RackTiles("rack_standard", "4,4", 3) :: any, ";") == "4,4;5,4", "so does three quarters")
		assert(table.concat(Config.RackTiles("rack_quantum", "3,3", 1) :: any, ";") == "3,3;4,3;3,4;4,4", "2x2")
		assert(Config.RackTiles("rack_quantum", `{G},{G}`, 0) == nil and Config.RackTiles("rack_dense", `{G},1`, 1) == nil, "off the grid")
		assert(Config.RackTiles("srv_basic", "4,4", 0) == nil and Config.RackTiles("rack_frame", "r1", 0) == nil, "bad ids")
		assert(Config.ValidFacing(0) and Config.ValidFacing(3), "facings 0 to 3")
		assert(not Config.ValidFacing(4) and not Config.ValidFacing(1.5) and not Config.ValidFacing("1") and not Config.ValidFacing(true), "nothing else")
		local _, turnedSize = Config.RackModel("rack_small", "4,4", 1)
		assert(turnedSize and turnedSize.X == 3 and turnedSize.Z == 5.25, "a turned 1x1 rack swaps its size")
		local taken = Config.TakenTiles({ ["4,4"] = { rack = "rack_dense", facing = 1, servers = {} }, p1 = "gen_diesel" })
		assert(taken["4,4"] == "4,4" and taken["5,4"] == "4,4" and taken["4,5"] == nil, "taken tiles point at the anchor")
		local dense = { rack = "rack_dense", servers = { ["1"] = "srv_basic", ["3"] = "srv_basic" } }
		assert(Config.ServerFits(dense, "srv_basic", 2) and Config.ServerFits(dense, "srv_basic", 4), "single gaps")
		assert(not Config.ServerFits(dense, "srv_blade", 1), "a T2 needs two free slots")
		assert(not Config.ServerFits(dense, "srv_blade", 4) and Config.ServerFits(dense, "srv_blade", 5), "no server spans two bays")
		assert(not Config.ServerFits(dense, "srv_basic", 0) and not Config.ServerFits(dense, "srv_basic", 1.5) and not Config.ServerFits(dense, "srv_basic", 17), "forged slots")
		local empty = { rack = "rack_dense", servers = {} }
		assert(Config.ServerFits(empty, "srv_ai", 1) and Config.ServerFits(empty, "srv_ai", 13) and not Config.ServerFits(empty, "srv_ai", 2), "a T4 fills one bay of a T4 rack")
		local quantum = { rack = "rack_quantum", servers = { ["1"] = "srv_quantum", ["6"] = "srv_quantum", ["11"] = "srv_quantum" } }
		assert(Config.ServerFits(quantum, "srv_quantum", 16) and not Config.ServerFits(quantum, "srv_quantum", 17), "four Quantum Cores fill a Quantum Rack")
		assert(Config.ServerFits({ rack = "rack_quantum", servers = {} }, "srv_basic", 20), "20 Basic slots")
		local b, shelf = Config.SlotBay(Config.ItemsById.rack_quantum, 7)
		assert(b == 2 and shelf == 2, "slot 7 of a T5 rack is bay 2, shelf 2")
		local cell, at = Config.BayCell(Vector3.new(3, 1.8, 13), 2) -- long, low shelf: 1 × 4, front to back
		assert(near(cell.X, 3) and near(cell.Y, 1.8) and near(cell.Z, 3.25) and near(at.X, 0) and near(at.Y, 0) and near(at.Z, -1.625), "1 × 4 bays")
		cell, at = Config.BayCell(Vector3.new(2.8, 1, 2.2), 4) -- near-square, low shelf: 2 × 2, bay 4 at back right
		assert(near(cell.X, 1.4) and near(cell.Z, 1.1) and near(at.X, 0.7) and near(at.Y, 0) and near(at.Z, 0.55), "2 × 2 bays")
		cell, at = Config.BayCell(Vector3.new(2.9, 3.3, 2.9), 2) -- tall shelf: 4 flat layers, bay 2 second from the bottom
		assert(near(cell.X, 2.9) and near(cell.Y, 0.825) and near(cell.Z, 2.9) and near(at.X, 0) and near(at.Y, -0.4125) and near(at.Z, 0), "4 layers")
	end)

	check("efficiency and its 20% floor", function()
		local six = { ["1"] = "srv_basic", ["2"] = "srv_basic", ["3"] = "srv_basic", ["4"] = "srv_basic", ["5"] = "srv_basic", ["6"] = "srv_basic" }
		local warm = Config.ComputeStats({ [T1] = { rack = "rack_small", servers = six, coolers = { "cool_ac" } } })
		assert(warm.racks[T1].efficiency == 1, "6 heat vs 50 cooling")
		warm = Config.ComputeStats({ [T1] = { rack = "rack_frame", servers = six, coolers = { "cool_fan" } } })
		assert(near(warm.racks[T1].efficiency, 5 / 6), `6 heat vs 5 cooling gave {warm.racks[T1].efficiency}`)
		local hot = Config.ComputeStats({ [T1] = { rack = "rack_standard", servers = { ["1"] = "srv_gpu" }, coolers = { "cool_fan" } } })
		assert(hot.racks[T1].efficiency == Config.MinEfficiency, `40 heat vs 5 cooling gave {hot.racks[T1].efficiency}`)
	end)

	check("day cycle: time of day from the server clock", function()
		local day = Config.DayCycleMinutes * 60
		assert(near(Config.ClockTimeAt(0), Config.DayStartClockTime), "start of the day")
		assert(near(Config.ClockTimeAt(day / 4), (Config.DayStartClockTime + 6) % 24), "a quarter day is six hours")
		assert(near(Config.ClockTimeAt(day * 3), Config.DayStartClockTime), "wraps every day")
		local t = Config.ClockTimeAt(1797000000.5)
		assert(t >= 0 and t < 24, "always 0-24")
	end)

	check("offline earnings", function()
		assert(Config.OfflineEarnings(0, 100, 1) == 0, "zero gap")
		assert(Config.OfflineEarnings(-100, 100, 1) == 0, "negative gap")
		local amount, seconds = Config.OfflineEarnings(3 * 3600, 100, 1)
		assert(near(amount, 216000) and seconds == 10800, "3 hours")
		amount, seconds = Config.OfflineEarnings(3 * 86400, 100, 1)
		assert(near(amount, 576000) and seconds == 8 * 3600, "3 days caps at 8 hours")
	end)

	check("new player gets starting cash and items: the generator placed, the fan in the inventory", function()
		local data = { cash = 0, items = {}, placements = {} }
		Inventory.setupNewPlayer(data)
		assert(data.cash == Config.StartingCash, "cash")
		assert(data.items.gen_diesel == 1 and data.placements.p1 == "gen_diesel", "generator")
		assert(data.items.cool_fan == 1 and data.placements.c1 == nil and Inventory.unplaced(data).cool_fan == 1, "fan in the inventory")
	end)

	check("repair: counts win", function()
		local data = {
			items = { gen_diesel = 2, cool_fan = 1 },
			placements = { p1 = "gen_diesel", c1 = "cool_fan", p5 = "not_an_item" }, -- c1: the old cooling wall
			clearedTiles = { [MIDDLE] = true },
			tool = "axe_hand",
		}
		local fixes = Inventory.repair(data)
		assert(data.placements.p2 == "gen_diesel", "missing generator placed in lowest free slot")
		assert(data.placements.c1 == nil and Inventory.unplaced(data).cool_fan == 1, "a fan on the old cooling wall goes to the inventory")
		assert(data.placements.p5 == nil, "unknown id removed")
		assert(#fixes == 3, `expected 3 fixes, got {#fixes}`)

		local cooled = {
			items = { rack_frame = 2, cool_fan = 0 },
			placements = { [T1] = { rack = "rack_frame", servers = {}, coolers = { "srv_basic" } }, [T2] = { rack = "rack_frame", servers = {}, coolers = { "cool_fan" } } },
			clearedTiles = { [T1] = true, [T2] = true },
			tool = "axe_hand",
		}
		Inventory.repair(cooled)
		assert(#cooled.placements[T1].coolers == 0, "a cooler that isn't a Cooling item is removed")
		assert(#cooled.placements[T2].coolers == 0, "a cooler that isn't owned is removed")
		assert(cooled.placements[T1] and cooled.placements[T2], "the racks stay")

		local old = {
			items = { rack_frame = 2, cool_fan = 8, cool_ac = 1, cool_thermo = 1 },
			placements = { [T1] = { rack = "rack_frame", servers = {}, cooler = "cool_ac" }, [T2] = { rack = "rack_frame", servers = {}, coolers = { "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_fan", "cool_thermo" } } },
			clearedTiles = { [T1] = true, [T2] = true },
			tool = "axe_hand",
		}
		Inventory.repair(old)
		assert(old.placements[T1].cooler == nil and old.placements[T1].coolers[1] == "cool_ac", "an old single cooler becomes a list")
		assert(old.placements[T2].coolers[1] == "cool_thermo" and #old.placements[T2].coolers == 3 and Inventory.unplaced(old).cool_fan == 6, "the strongest stays; fans with no spot go to the inventory")

		local full = { items = { gen_diesel = 13 }, placements = {}, clearedTiles = {}, tool = "axe_hand" }
		Inventory.repair(full)
		assert(full.placements.p12 == "gen_diesel", "12 slots filled")
		assert(Inventory.unplaced(full).gen_diesel == 1, "13th stays in the inventory")
	end)

	check("save upgrades run in order, only newer ones", function()
		local data = { version = 1, ran = {} }
		DataService.upgrade(data, {
			{ to = 1, run = function(d) table.insert(d.ran, 1) end },
			{ to = 2, run = function(d) table.insert(d.ran, 2) end },
			{ to = 3, run = function(d) table.insert(d.ran, 3) end },
		})
		assert(data.version == 3, "version")
		assert(#data.ran == 2 and data.ran[1] == 2 and data.ran[2] == 3, "steps")
	end)

	check("rate limit", function()
		local fakePlayer = {}
		for _ = 1, 10 do
			assert(Net.allow(fakePlayer, "Test", 10, 5.0), "within limit")
		end
		assert(not Net.allow(fakePlayer, "Test", 10, 5.5), "11th call in the same second")
		assert(Net.allow(fakePlayer, "Test", 10, 6.0), "next second")
	end)

	check("shop: buying, refusals and forged arguments", function()
		local data = { cash = 40, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" }
		local ok, message = Inventory.buy(data, "srv_quantum")
		assert(not ok and message == "Not enough cash", "not enough cash")
		ok, message = Inventory.buy(data, "not_an_item")
		assert(message == "Unknown item", "unknown id")
		ok, message = Inventory.buy(data, 5 :: any)
		assert(message == "Unknown item", "wrong argument type")
		ok, message = Inventory.sell(data, "srv_basic")
		assert(message == "None owned", "sell at count 0")
		assert(Inventory.buy(data, "srv_basic"), "buy a server")
		assert(data.cash == 15 and data.items.srv_basic == 1, "server cost and count")
		assert(next(data.placements) == nil, "a bought server goes to the inventory, placed nowhere")

		local rich = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" }
		assert(Inventory.clearTile(rich, "7,7") and not Inventory.clearTile(rich, "7,7"), "clear a tile once")
		assert(not Inventory.clearTile(rich, OFF_GRID) and not Inventory.clearTile(rich, "1,1; x"), "only tiles on the grid")
		assert(Inventory.buy(rich, "rack_frame") and Inventory.placeRack(rich, "rack_frame", "7,7", 0), "a cleared tile takes a rack")
	end)

	check("racks: placing on cleared land, picking up, selling", function()
		local data = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" } -- tiles 1,1..7,1 and 1,2
		assert(Inventory.buy(data, "rack_frame") and next(data.placements) == nil, "a bought rack waits in the inventory")
		local _, message = Inventory.placeRack(data, "rack_small", "1,1", 0)
		assert(message == "None in inventory", "none to place")
		_, message = Inventory.placeRack(data, "rack_frame", "4,4", 0)
		assert(message == "Clear the trees first", "uncleared tile")
		_, message = Inventory.placeRack(data, "rack_frame", OFF_GRID, 0)
		assert(message == "Doesn't fit there", "off the grid")
		assert(Inventory.placeRack(data, "rack_frame", "1,1", 0), "place on cleared land")
		assert(Inventory.buy(data, "rack_standard"), "buy a 1x2")
		_, message = Inventory.placeRack(data, "rack_standard", "1,1", 1)
		assert(message == "Something's already there", "overlap")
		_, message = Inventory.placeRack(data, "rack_standard", "2,1", 0)
		assert(message == "Clear the trees first", "2,2 isn't cleared")
		_, message = Inventory.placeRack(data, "rack_standard", "2,1", 5)
		assert(message == "Doesn't fit there", "forged facing")
		assert(Inventory.placeRack(data, "rack_standard", "2,1", 3), "a quarter turn fits 2,1 and 3,1")
		assert(data.placements["2,1"].facing == 3, "facing kept")
		data.items.gen_gas, data.placements.p1 = 1, "gen_gas" -- power for the GPU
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
		assert(Inventory.placeRack(data, "rack_dense", "1,1", 0), "T4 rack placed")
		for _ = 1, 4 do assert(Inventory.buy(data, "srv_basic")) end
		for slot = 1, 4 do assert(Inventory.placeServer(data, "srv_basic", "1,1", slot), `basic in slot {slot}`) end
		assert(near(Config.ComputeStats(data.placements).rawIncome, 4), "four T1 in a T4 rack earn 1 each")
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
		assert(near(Config.ComputeStats(data.placements).rawIncome, 750), "T4 in T4: 500 × 1.5")
		assert(Inventory.sell(data, "srv_basic") and data.items.srv_basic == 3, "selling a server takes from the inventory first")
	end)

	check("repair: racks on bad land, old array servers, power", function()
		local data = {
			items = { rack_frame = 2, rack_standard = 1, srv_basic = 3, gen_diesel = 1 },
			clearedTiles = land(8), tool = "axe_hand",
			placements = {
				p1 = "gen_diesel",
				["1,1"] = { rack = "rack_frame", servers = { "srv_basic" } }, -- an old array: the server goes to the inventory
				["2,1"] = { rack = "rack_standard", turned = true, servers = { ["1"] = "srv_basic" } }, -- saved before facing: covers 2,1 and 3,1
				["3,1"] = { rack = "rack_frame", servers = {} }, -- overlaps the rack above: back to the inventory
				["5,5"] = { rack = "rack_frame", servers = {} }, -- uncleared
			},
		}
		Inventory.repair(data)
		assert(data.placements["1,1"] and next(data.placements["1,1"].servers) == nil, "rack kept, array server taken out")
		assert(data.placements["3,1"] == nil and data.placements["5,5"] == nil, "overlapping and uncleared racks unplaced")
		assert(Inventory.unplaced(data).rack_frame == 1 and Inventory.unplaced(data).srv_basic == 2, "nothing deleted")
		assert(data.placements["2,1"].facing == 1 and data.placements["2,1"].turned == nil, "turned becomes facing 1")
		assert(data.placements["1,1"].facing == 0, "no turn becomes facing 0")
		data.placements["2,1"].servers ={ ["1"] = "srv_basic", ["2"] = "srv_basic", ["3"] = "srv_basic" }
		data.items.srv_basic, data.placements.p1, data.items.gen_diesel = 3, nil, 0
		Inventory.repair(data)
		assert(next(data.placements["2,1"].servers) == nil, "no power: servers out, highest slot first")
	end)

	check("cooling: fit, swap, take off, sell, pick up", function()
		local data = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" }
		assert(Inventory.buy(data, "rack_frame") and Inventory.placeRack(data, "rack_frame", "1,1", 0), "a rack")
		assert(Inventory.buy(data, "cool_fan") and data.placements.c1 == nil and Inventory.unplaced(data).cool_fan == 1, "a bought cooler goes to the inventory")
		local _, message = Inventory.fitCooler(data, "cool_ac", "1,1")
		assert(message == "None in inventory", "none to fit")
		_, message = Inventory.fitCooler(data, "srv_basic", "1,1")
		assert(message == "Unknown item", "a server isn't a cooler")
		_, message = Inventory.fitCooler(data, "nope", "1,1")
		assert(message == "Unknown item", "unknown id")
		_, message = Inventory.fitCooler(data, "cool_fan", "2,1")
		assert(message == "No rack there", "no rack")
		local coolers = function()
			return table.concat(data.placements["1,1"].coolers or {}, " ")
		end
		assert(Inventory.fitCooler(data, "cool_fan", "1,1") and coolers() == "cool_fan", "fitted")
		assert(Inventory.unplaced(data).cool_fan == nil, "the fitted fan is placed")
		assert(Inventory.buy(data, "cool_fan") and Inventory.fitCooler(data, "cool_fan", "1,1") and coolers() == "cool_fan cool_fan", "a second fan beside it")
		assert(Inventory.buy(data, "cool_fan") and Inventory.buy(data, "cool_immersion") and Inventory.buy(data, "cool_immersion"), "a third fan and two tanks")
		assert(Inventory.fitCooler(data, "cool_immersion", "1,1"), "a tank under the fans")
		_, message = Inventory.fitCooler(data, "cool_immersion", "1,1")
		assert(message == "No room on this rack" and coolers() == "cool_fan cool_fan cool_immersion" and Inventory.unplaced(data).cool_immersion == 1, "no room for a second")
		assert(Inventory.removeCooler(data, "1,1", 3) and coolers() == "cool_fan cool_fan", "take the tank off")
		assert(Inventory.buy(data, "cool_ac") and Inventory.fitCooler(data, "cool_ac", "1,1") and coolers() == "cool_fan cool_fan cool_ac", "an ac beside them")
		assert(Inventory.removeCooler(data, "1,1", 1) and coolers() == "cool_fan cool_ac" and Inventory.unplaced(data).cool_fan == 2, "take off the first")
		_, message = Inventory.removeCooler(data, "1,1", 3)
		assert(message == "No cooler there", "nothing in that spot")
		_, message = Inventory.removeCooler(data, "1,1", 1.5)
		assert(message == "No cooler there", "not a spot")
		assert(Inventory.sell(data, "cool_fan") and coolers() == "cool_fan cool_ac", "an unfitted cooler sells first")
		assert(Inventory.sell(data, "cool_fan") and Inventory.sell(data, "cool_ac"), "sell the rest of the unfitted and the ac")
		assert(coolers() == "cool_fan" and (data.items.cool_ac or 0) == 0, "selling the last ac takes it off the rack")
		assert(Inventory.pickUpRack(data, "1,1") and Inventory.unplaced(data).cool_fan == 1, "picking up the rack returns its coolers")
		for _ = 1, Config.MaxPerSupportCategory + 1 do
			assert(Inventory.buy(data, "cool_fan"), "coolers have no limit")
		end
	end)

	check("power: placing, the 12 limit, and selling a needed generator", function()
		-- A new player: one Diesel Generator (5 power) and one Box Fan
		local data = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(49), tool = "axe_hand" }
		Inventory.setupNewPlayer(data)
		data.cash = 1e6
		assert(Inventory.buy(data, "rack_quantum") and Inventory.placeRack(data, "rack_quantum", "3,3", 0), "a 20-slot rack")
		for _ = 1, 6 do
			assert(Inventory.buy(data, "srv_basic"), "buy server")
		end
		for slot = 1, 5 do
			assert(Inventory.placeServer(data, "srv_basic", "3,3", slot), "5 power runs 5 Basic Servers")
		end
		assert(Inventory.buy(data, "rack_frame") and Inventory.placeRack(data, "rack_frame", "1,1", 0), "a second rack")
		local _, message = Inventory.placeServer(data, "srv_basic", "1,1", 1)
		assert(message == "Not enough power", "not enough power")
		_, message = Inventory.sell(data, "gen_diesel")
		assert(message == "Servers need this power", "selling a needed generator")
		assert(Inventory.buy(data, "gen_diesel") and data.placements.p2 == "gen_diesel", "second generator on the wall")
		assert(Inventory.placeServer(data, "srv_basic", "1,1", 1), "placing with the new power")
		assert(Inventory.sell(data, "cool_fan"), "cooling can always be sold")

		for _ = 3, Config.MaxPerSupportCategory do
			assert(Inventory.buy(data, "gen_diesel"), "fill generator slots")
		end
		_, message = Inventory.buy(data, "gen_solar")
		assert(message == "Limit reached", "12 generators at most")
	end)

	check("forest: tiles, trees, axes and wood", function()
		assert(Config.TileXY("4,4") == 4 and Config.TileXY("0,1") == nil and Config.TileXY("r1") == nil, "tile keys")
		local count, hits, wood = Config.TreesFor(NEXT_TO_MIDDLE)
		assert((count == 1 or count == 2) and hits == 3 and wood == 2, "ring 1 trees")
		count, hits, wood = Config.TreesFor("1,1")
		assert(count == 3 and hits == 8 and wood == 8, "ring 3 trees")

		local data = { cash = 0, items = {}, placements = {}, clearedTiles = {}, wood = 0, tool = "not_a_tool" }
		Inventory.setupNewPlayer(data)
		Inventory.repair(data)
		assert(data.clearedTiles[MIDDLE] and #Inventory.rackAnchors(data) == 0, "a new player has cleared land and no rack placed")
		assert(data.tool == Config.StartingTool, "unknown tool replaced")

		local ok, message = Inventory.sellWood(data)
		assert(not ok and message == "No wood to sell", "no wood")
		data.wood = 7
		assert(Inventory.sellWood(data) and data.cash == 7 * Config.WoodValue and data.wood == 0, "selling wood")

		data.cash = 10000
		ok, message = Inventory.buy(data, "axe_hand")
		assert(not ok, "the free axe can't be bought again")
		assert(Inventory.buy(data, "chainsaw") and data.tool == "chainsaw" and data.cash == 5000, "buy the chainsaw")
		ok, message = Inventory.buy(data, "axe_steel")
		assert(not ok and data.tool == "chainsaw", "no downgrade")
		assert(table.concat(Inventory.ownedTools(data), ",") == "axe_hand,axe_steel,chainsaw", "every tool up to the best is owned")
		data.tool = "axe_steel"
		assert(Inventory.ownsTool(data, "axe_hand") and not Inventory.ownsTool(data, "chainsaw"), "no tool past the best")
		assert(not Inventory.ownsTool(data, "rack_frame"), "a rack isn't a tool")
		data.tool = "chainsaw"
		ok, message = Inventory.sell(data, "chainsaw")
		assert(not ok and message == "Axes can't be sold", "axes aren't sold")
	end)

	check("forest: the first rack and server take about four ring-1 trees", function()
		local cost = Config.ItemsById.rack_frame.cost + Config.ItemsById.srv_basic.cost
		local _, _, wood = Config.TreesFor(NEXT_TO_MIDDLE)
		assert(math.ceil(cost / (wood * Config.WoodValue)) <= 4, "first rack and server cost")
	end)

	check("every stored example save loads cleanly", function()
		local count = 0
		for _, module in script.Parent.Fixtures:GetChildren() do
			if module:IsA("ModuleScript") then
				count += 1
				local fixture = require(module) :: any
				local data = {}
				local fixes = {}
				for _, fix in DataService.loadFixture(data, fixture) do
					if not string.match(fix, "^removed cool_%a+ from c%d+$") then -- the old cooling wall: those go to the inventory
						table.insert(fixes, fix)
					end
				end
				assert(#fixes == 0, `{module.Name}: repair changed it: {table.concat(fixes, "; ")}`)
				assert(data.version == Config.SaveVersion, `{module.Name}: upgraded to the current version`)
				assert(type(data.tutorialDone) == "table" and type(data.clearedTiles) == "table", `{module.Name}: every template key present`)
				assert(data.building and data.building.storeys["0"] and data.building.tier == "wood", `{module.Name}: building added`)
				for tile in Config.TakenTiles(data.placements) do
					assert(data.building.storeys["0"].floors[tile], `{module.Name}: floor under the rack at {tile}`)
				end
				local stats = Config.ComputeStats(data.placements)
				assert(stats.powerUsed <= stats.powerCap and stats.income > 0, `{module.Name}: a working base`)
				for id, count in fixture.items do
					if string.sub(id, 1, 5) == "cool_" then
						assert(Inventory.unplaced(data)[id] == count, `{module.Name}: {id} back in the inventory`)
					end
				end
				data.items.srv_basic = 99
				assert(fixture.items.srv_basic ~= 99, `{module.Name}: loading copies the fixture`)
			end
		end
		assert(count >= 1, "at least one example save")
	end)

	check("tutorial: who counts as a new player", function()
		assert(#TutorialService.STEPS == 9 and TutorialService.STEPS[4].id == "placeRack", "nine steps, placeRack fourth")
		local data = { wood = 0, items = { gen_diesel = 1, cool_fan = 1 } }
		assert(TutorialService.isNewPlayer(data), "starting items only")
		data.wood = 1
		assert(not TutorialService.isNewPlayer(data), "has wood")
		data.wood, data.items.rack_frame = 0, 1
		assert(not TutorialService.isNewPlayer(data), "has a rack")
	end)

	check("forest: trunks keep their gap", function()
		local feet = { { at = Vector3.zero, radius = 1 } } -- radii 1 + 1, plus the 2-stud gap: 4 studs apart
		assert(ForestService.hasRoom({}, Vector3.zero, 5), "anywhere is free on an empty plot")
		assert(not ForestService.hasRoom(feet, Vector3.new(3.9, 0, 0), 1), "too close")
		assert(ForestService.hasRoom(feet, Vector3.new(0, 0, 4.1), 1), "just far enough")
	end)

	check("map: plots and paths flat, river under the bridges, hills at the edge", function()
		for index, frame in Config.PlotFrames do
			local edge = Config.PlotSize / 2
			for _, corner in { Vector3.zero, Vector3.new(edge, 0, edge), Vector3.new(-edge, 0, edge), Vector3.new(edge, 0, -edge) } do
				local at = frame:PointToWorldSpace(corner)
				assert(math.abs(MapService.heightAt(at.X, at.Z) - MapService.Ground) < 0.01, `plot {index} isn't flat at {at}`)
			end
			-- the plot's front faces the river
			assert(math.abs(frame:PointToWorldSpace(Vector3.new(0, 0, edge)).Z) < math.abs(frame.Position.Z), `plot {index} faces away`)
		end
		for _, x in MapService.BridgeX do
			assert(MapService.heightAt(x, 0) < MapService.WaterLevel, `no water under the bridge at {x}`)
		end
		-- the speed paths stay level all along, clear of the river's banks
		for x = MapService.PathX[1], MapService.PathX[2], 8 do
			for _, z in { MapService.PathZ - MapService.PathWidth / 2, -(MapService.PathZ - MapService.PathWidth / 2) } do
				assert(math.abs(MapService.heightAt(x, z) - MapService.Ground) < 0.01, `path dips at {x}, {z}`)
			end
		end
		local hub = MapService.HubOrigin
		assert(math.abs(MapService.heightAt(hub.X, hub.Z) - MapService.Ground) < 0.01, "hub isn't flat")
		assert(MapService.heightAt(-680, 580) > 150 and MapService.heightAt(840, -580) > 150, "corners aren't hills")
		-- a walkable meadow between the plots' back edges (and the west plots' sides) and the hills
		local plotEdgeZ = Config.PlotRowZ + Config.PlotSize / 2
		for _, spot in { Vector2.new(0, plotEdgeZ + 40), Vector2.new(0, -(plotEdgeZ + 40)), Vector2.new(-2 * Config.PlotSpacing - 40, 150) } do
			assert(math.abs(MapService.heightAt(spot.X, spot.Y) - MapService.Ground) < 2.5, `no meadow at {spot}`)
		end
		assert(MapService.InnerHalfZ >= plotEdgeZ + 60, "the valley floor stops at the plots")
		-- the west end: a pool under a cliff, the channel on top FALL_HEIGHT up; the east end: a lake, hills past it
		local fallX = MapService.FallX
		local pool, _, poolWater = MapService.heightAt(fallX - 4, 0)
		assert(pool < MapService.WaterLevel and poolWater == MapService.WaterLevel, "no pool under the waterfall")
		assert(MapService.heightAt(fallX - 120, 30) >= MapService.Ground + MapService.FallHeight - 15, "no mountain behind the waterfall") -- rough on top
		assert(MapService.heightAt(MapService.Island.X, MapService.Island.Y) > MapService.WaterLevel, "the lake's island is under water")
		local _, _, upperWater = MapService.heightAt(fallX - 50, 0)
		assert(upperWater == MapService.WaterLevel + MapService.FallHeight, "no channel above the waterfall")
		local plateau = MapService.Plateau
		for _, x in { plateau.minX, plateau.maxX } do
			for _, z in { -plateau.halfZ, 0, plateau.halfZ } do
				assert(math.abs(MapService.heightAt(x, z) - plateau.height) < 0.01, `the data centre's plateau isn't flat at {x}, {z}`)
			end
		end
		local lake, _, lakeWater = MapService.heightAt(640, 0)
		assert(lake < MapService.WaterLevel - 10 and lakeWater == MapService.WaterLevel, "no lake at the east end")
		assert(MapService.heightAt(1000, 0) > 80, "the lake isn't closed in")
	end)

	check("milestones: a new floor tier and the first Quantum Rack only", function()
		local featOf = EconomyService.featOf
		local data = { items = { rack_quantum = 1, rack_small = 1 }, building = { tier = "stone" } }
		assert(featOf("upgradeFloors", nil, data) == "Stone floors", "a tier-up isn't told")
		assert(featOf("buy", "rack_quantum", data) == "a first Quantum Rack", "the first Quantum Rack isn't told")
		assert(featOf("buy", "rack_small", data) == nil and featOf("sell", "rack_quantum", data) == nil, "told for nothing")
		data.items.rack_quantum = 2
		assert(featOf("buy", "rack_quantum", data) == nil, "a second Quantum Rack is told")
	end)

	check("hub: the plinth goes to the top earner, and a tie changes nothing", function()
		assert(HubService.richest({}, nil) == nil and HubService.richest({ a = 0 }, nil) == nil, "nobody has earned")
		assert(HubService.richest({ a = 5, b = 9 }, "a") == "b", "the most wins")
		assert(HubService.richest({ a = 9, b = 9 }, "a") == "a" and HubService.richest({ a = 9, b = 9 }, "b") == "b", "a tie keeps the holder")
		assert(HubService.richest({ a = 5 }, "gone") == "a", "someone who left keeps it")
	end)

	check("wildlife: animals stand and wander on dry land, off the paths", function()
		local random = Random.new(1)
		for i = 1, 25 do
			local at = WildlifeService.pickSpot(random)
			assert(at, `no spot found on try {i}`)
			local height = MapService.heightAt(at.X, at.Z)
			assert(height > MapService.WaterLevel + 1, `animal in the water at {at}`)
			assert(not MapService.onPath(at.X, at.Z), `animal on a speed path at {at}`)
			assert((at - MapService.HubOrigin).Magnitude > HubService.Radius, `animal in the town square at {at}`)
			-- its wander circle stays on good ground too
			local radius = WildlifeService.roamRadius(at, 40)
			assert(radius <= 40, "wander radius grew")
			for a = 0, 7 do
				local x, z = at.X + math.cos(a * math.pi / 4) * radius, at.Z + math.sin(a * math.pi / 4) * radius
				assert(radius == 0 or WildlifeService.goodSpot(x, z), `wander circle leaves good ground at {x}, {z}`)
			end
		end
	end)

	check("settings: volumes from the client are kept between 0 and 1", function()
		assert(SettingsService.volume(0.4) == 0.4, "a good volume")
		assert(SettingsService.volume(-3) == 0 and SettingsService.volume(7) == 1, "clamped")
		assert(SettingsService.volume(0 / 0) == nil and SettingsService.volume(math.huge) == nil, "NaN and infinity")
		assert(SettingsService.volume("1") == nil and SettingsService.volume(nil) == nil, "not a number")
		local data = {}
		DataService.loadFixture(data, require(script.Parent.Fixtures.save_v1))
		assert(data.settings and data.settings.animals == 1 and data.settings.ambience == 1 and data.settings.effects == 1, "old saves get full volume")
	end)

	check("owls: out from dusk to dawn only", function()
		assert(Config.IsNight(22) and Config.IsNight(0) and Config.IsNight(5), "the middle of the night")
		assert(not Config.IsNight(6) and not Config.IsNight(12) and not Config.IsNight(18.5), "the day")
	end)

	check("speed lanes: one way round the loop", function()
		local function lane(x: number, z: number, floor: Enum.Material): Vector3?
			return Config.LaneDirection(Vector3.new(x, 2, z), floor)
		end
		assert(lane(0, -MapService.PathZ, Enum.Material.Ground) == Vector3.xAxis, "north path runs east")
		assert(lane(0, MapService.PathZ, Enum.Material.Ground) == -Vector3.xAxis, "south path runs west")
		local south, north = 0, 0
		for _, bridge in Config.Bridges do
			local d = lane(bridge.x, 0, Enum.Material.WoodPlanks)
			assert(d and d.Z == bridge.z, `bridge at {bridge.x} has no lane`)
			if d.Z > 0 then south += 1 else north += 1 end
		end
		assert(south > 0 and north > 0, "the bridges must cross both ways, or the loop doesn't close")
		assert(lane(0, 0, Enum.Material.WoodPlanks) == nil, "wood away from a bridge isn't a lane")
		assert(lane(0, -MapService.PathZ, Enum.Material.Grass) == nil, "grass isn't a lane")
	end)

	check("save v2: tile keys move two tiles in, wall slots stay", function()
		local data = { version = 1, clearedTiles = { ["6,6"] = true }, placements = { ["6,6"] = { rack = "rack_frame" }, p1 = "gen_diesel" } }
		DataService.upgrade(data, Migrations)
		assert(data.clearedTiles["8,8"] and not data.clearedTiles["6,6"], "cleared tile")
		assert(data.placements["8,8"] and data.placements["8,8"].rack == "rack_frame" and not data.placements["6,6"], "rack")
		assert(data.placements.p1 == "gen_diesel" and data.version == Config.SaveVersion, "wall slot, version")
		assert(Config.StartingTiles[1] == "8,8", "the old middle is still the middle")
	end)

	check("building: items, edge keys and roof support", function()
		local walls, roofs = 0, 0
		for _, item in Config.Items do
			if item.category == "Wall" then walls += 1 elseif item.category == "Roof" then roofs += 1 end
		end
		assert(walls == 12 and roofs == 24, `{walls} walls, {roofs} roofs`)
		assert(Config.ItemsById.wall_wood_solid.woodCost == 2 and Config.ItemsById.wall_wood_solid.cost == 0, "wood walls cost wood")
		assert(Config.ItemsById.roof_industrial_flat.cost == 400, "industrial roof price")
		assert(Config.ItemsById.wall_stone_window.name == "Stone Window Wall", Config.ItemsById.wall_stone_window.name)
		local a, b = Building.EdgeTiles("3,4,n")
		assert(a == "3,3" and b == "3,4", "a north edge")
		local c, d = Building.EdgeTiles("1,1,w")
		assert(c == nil and d == "1,1", "the grid's west edge")
		assert(Building.EdgeTiles(`{G + 1},{G + 1},n`) == nil and Building.EdgeTiles("x,1,n") == nil, "off the grid, malformed")
		assert(Building.ValidRoofHeight(20) and Building.ValidRoofHeight(80) and not Building.ValidRoofHeight(22) and not Building.ValidRoofHeight(84), "roof heights")
		assert(not Building.ValidRoofHeight(0 / 0) and not Building.ValidRoofHeight("40"), "forged heights")
		assert(#Building.RackEdges("rack_quantum", "1,1", 0) == 4 and #Building.RackEdges("rack_frame", "1,1", 0) == 0, "edges inside racks")
		-- Two joined roof tiles at 44: held by a 40-stud Stone wall on one of them; a 52-stud wall holds nothing.
		local storey: any = { floors = { ["5,5"] = true, ["6,5"] = true }, walls = { ["5,5,w"] = "wall_stone_solid" }, edges = { ["7,5,w"] = "roof_stone_eave" },
			roofs = { ["5,5"] = { id = "roof_stone_flat", height = 44, facing = 0 }, ["6,5"] = { id = "roof_stone_flat", height = 44, facing = 0 } } }
		local height = function(id: string): number return Config.WallHeight[Config.ItemsById[id].buildTier :: string] end
		local tiles, edges = Building.UnheldRoofs(storey, height)
		assert(#tiles == 0 and #edges == 0, "held")
		storey.walls["5,5,w"] = "wall_industrial_solid"
		tiles, edges = Building.UnheldRoofs(storey, height)
		assert(#tiles == 2 and #edges == 1 and tiles[1] == "5,5", "a taller wall holds nothing up")
	end)

	check("save v3: floors under racks, tier from racks", function()
		local data: any = { version = 2, items = { rack_standard = 1, rack_quantum = 1 }, clearedTiles = { ["5,5"] = true, ["5,6"] = true },
			placements = { ["5,5"] = { rack = "rack_standard", facing = 0, servers = {} } } }
		DataService.upgrade(data, Migrations)
		local floors = data.building.storeys["0"].floors
		assert(floors["5,5"] and floors["5,6"] and not floors["5,7"], "both covered tiles floored")
		assert(data.building.tier == "industrial", `tier {data.building.tier}: an unplaced quantum rack counts`)
		assert(data.version == 3, "version")
	end)

	-- A save with a 7 x 7 cleared block from 1,1, plenty of cash and wood, and no building yet.
	local function builder(): any
		return { cash = 2e6, wood = 200, items = {}, placements = {}, clearedTiles = land(49), tool = "axe_hand",
			building = { tier = "wood", storeys = { ["0"] = { floors = {}, walls = {}, edges = {}, roofs = {} } } } }
	end

	check("building: floors, walls, roofs and refusals", function()
		local data = builder()
		local storey = data.building.storeys["0"]
		local function expect(want: string, ok: boolean, message: string)
			assert(not ok and message == want, `wanted "{want}", got {ok} "{message}"`)
		end
		-- Floors: 21 tiles (rows 1 to 3) at 4 wood each, then Stone
		expect("Clear the trees first", Construction.floor(data, "9,9"))
		for y = 1, 3 do
			for x = 1, 7 do
				assert(Construction.floor(data, `{x},{y}`), `floor {x},{y}`)
			end
		end
		assert(data.wood == 200 - 21 * 4, `wood {data.wood}`)
		expect("Already floored", Construction.floor(data, "1,1"))
		expect("Upgrade floors first", Inventory.buy(data, "wall_stone_solid"))
		local ok, message = Construction.upgradeFloors(data)
		assert(ok and message == "You can now purchase stone brick walls and slate roofing", message)
		assert(data.cash == 2e6 - 50000 and data.building.tier == "stone", "paid for Stone")
		expect("Lay 48 floors to upgrade (21/48)", Construction.upgradeFloors(data))
		-- Rack gates
		assert(Inventory.buy(data, "rack_small") and Inventory.buy(data, "rack_frame") and Inventory.buy(data, "rack_quantum"), "buy racks")
		expect("Floor these tiles first (Build → Floor)", Inventory.placeRack(data, "rack_small", "1,4", 0))
		assert(Inventory.placeRack(data, "rack_frame", "1,4", 0) and Inventory.pickUpRack(data, "1,4"), "an open frame needs no floor")
		expect("Upgrade floors to Industrial first", Inventory.placeRack(data, "rack_quantum", "1,1", 0))
		-- Walls and roofs
		assert(Inventory.buy(data, "wall_stone_solid") and Construction.placeWall(data, "2,2,w", "wall_stone_solid"), "a stone wall")
		expect("None in inventory", Construction.placeWall(data, "3,2,w", "wall_stone_solid"))
		-- Turning: re-placing a wall turns it; it can't face along its edge
		assert(Construction.placeWall(data, "2,2,w", "wall_stone_solid", 3) and Building.WallFacing(storey, "2,2,w") == 3, "turned")
		expect("Bad facing", Construction.placeWall(data, "2,2,w", "wall_stone_solid", 2))
		expect("Bad facing", Construction.placeWall(data, "2,2,w", "wall_stone_solid", 5))
		assert(Building.WallFacing(storey, "2,2,w") == 3, "a refusal doesn't turn it")
		-- A wall with no saved facing points away from the floored side
		local old: any = { floors = { ["5,5"] = true }, walls = {}, edges = {}, roofs = {} }
		assert(Building.WallFacing(old, "5,5,n") == 2 and Building.WallFacing(old, "5,6,n") == 0 and Building.WallFacing(old, "5,5,w") == 3 and Building.WallFacing(old, "6,5,w") == 1, "old walls face out")
		assert(Inventory.buy(data, "wall_stone_solid"), "a spare wall")
		expect("Floor a tile beside it first", Construction.placeWall(data, "3,6,w", "wall_stone_solid"))
		assert(Inventory.sell(data, "wall_stone_solid"), "sell the spare")
		assert(Inventory.buy(data, "roof_stone_flat") and Inventory.buy(data, "roof_stone_eave"), "buy roof pieces")
		expect("Bad height", Construction.placeRoof(data, "2,2", "roof_stone_flat", 22, 0))
		expect("Bad facing", Construction.placeRoof(data, "2,2", "roof_stone_flat", 40, 1.5))
		expect("Bad facing", Construction.placeRoof(data, "2,2", "roof_stone_flat", 40, 4))
		expect("Needs a wall to hold it up", Construction.placeRoof(data, "2,2", "roof_stone_flat", 36, 0))
		expect("Unknown item", Construction.placeRoof(data, "2,2", "roof_stone_eave", 40, 0))
		expect("Unknown item", Construction.placeRoof(data, "2,2", "rack_small", 40, 0))
		expect("Unknown item", Construction.placeEdge(data, "2,2,n", "roof_stone_flat"))
		expect("Needs a roof beside it", Construction.placeEdge(data, "2,2,n", "roof_stone_eave"))
		assert(storey.roofs["2,2"] == nil, "refusals change nothing")
		assert(Construction.placeRoof(data, "2,2", "roof_stone_flat", 40, 0), "a roof at 40 on a 40-stud wall")
		assert(Construction.placeRoof(data, "2,2", "roof_stone_flat", 44, 1), "re-placing the same piece swaps it")
		assert(Construction.placeEdge(data, "2,2,n", "roof_stone_eave"), "an eave beside the roof")
		-- Swaps: the old wall goes back; a taller wall drops the roof it was the only thing holding up
		assert(Inventory.buy(data, "wall_stone_window") and Construction.placeWall(data, "2,2,w", "wall_stone_window"), "swap in a window")
		assert(Inventory.unplaced(data).wall_stone_solid == 1 and storey.roofs["2,2"], "the solid wall is back; the roof stays")
		local floored = 21
		for y = 4, 7 do
			for x = 1, 7 do
				if floored < 48 then
					assert(Construction.floor(data, `{x},{y}`), `floor {x},{y}`)
					floored += 1
				end
			end
		end
		assert(Construction.upgradeFloors(data) and data.building.tier == "industrial", "Industrial")
		assert(Inventory.buy(data, "wall_industrial_solid") and Construction.placeWall(data, "2,2,w", "wall_industrial_solid"), "swap in a 52-stud wall")
		assert(storey.roofs["2,2"] == nil and storey.edges["2,2,n"] == nil, "the roof and its eave came down")
		local spare = Inventory.unplaced(data)
		assert(spare.roof_stone_flat == 1 and spare.roof_stone_eave == 1 and spare.wall_stone_window == 1, "all back in the inventory")
		-- Racks and floors
		assert(Inventory.buy(data, "rack_standard") and Inventory.placeRack(data, "rack_standard", "4,2", 0), "a 1 x 2 rack on 4,2 and 4,3")
		expect("A rack is on it", Construction.removeFloor(data, "4,3"))
		expect("A rack is in the way", Construction.placeWall(data, "4,3,n", "wall_stone_solid"))
		assert(Construction.placeWall(data, "1,7,w", "wall_stone_solid"), "a wall on the grid's west edge")
		expect("A wall stands on it", Construction.removeFloor(data, "1,7"))
		assert(Construction.removeFloor(data, "3,1") and data.cash % 1 == 0, "a floor with nothing on it comes up, half refunded")
		-- Selling a placed piece is refused
		expect("Pick it up first", Inventory.sell(data, "wall_industrial_solid"))
		assert(storey.walls["2,2,w"] == "wall_industrial_solid", "and it stays placed")
		-- Splitting a roof: a row held only at its west end loses its east tile when the middle comes out
		assert(Construction.placeWall(data, "1,5,w", "wall_stone_window"), "a wall at the west end")
		for _ = 1, 3 do assert(Inventory.buy(data, "roof_industrial_flat")) end
		for x = 1, 3 do
			assert(Construction.placeRoof(data, `{x},5`, "roof_industrial_flat", 56, 0), `roof {x},5`)
		end
		expect("Nothing there", Construction.pickUp(data, "9,9", "roof"))
		expect("Nothing there", Construction.pickUp(data, "2,5", "floor"))
		assert(Construction.pickUp(data, "2,5", "roof"), "take out the middle")
		assert(storey.roofs["1,5"] and not storey.roofs["3,5"], "the east tile fell")
		assert(Inventory.unplaced(data).roof_industrial_flat == 2, "both back in the inventory")
		-- Repair: a placed piece the save doesn't own comes down
		data.items.wall_stone_window = 0
		Inventory.repair(data)
		assert(storey.walls["1,5,w"] == nil and storey.roofs["1,5"] == nil, "an unowned wall and the roof it held come down")
	end)

	check("building: old Quantum save keeps Industrial", function()
		local data: any = { version = 2, items = { rack_quantum = 1 }, clearedTiles = { ["5,5"] = true, ["6,5"] = true, ["5,6"] = true, ["6,6"] = true },
			placements = { ["5,5"] = { rack = "rack_quantum", facing = 0, servers = {} } }, cash = 1e7, wood = 0 }
		DataService.upgrade(data, Migrations)
		local ok, message = Construction.upgradeFloors(data)
		assert(not ok and message == "Already the top tier", message)
		assert(Construction.rackAllowed(data, "rack_quantum", "5,5", 0), "the rack still passes")
	end)

	check("building: only changed pieces are redrawn", function()
		local plot = Instance.new("Model")
		local storey: any = { floors = { ["5,5"] = true }, walls = { ["5,5,n"] = "wall_wood_solid", ["5,5,w"] = "wall_wood_solid" },
			roofs = { ["5,5"] = { id = "roof_wood_slope", height = 32, facing = 0 } }, edges = { ["5,5,w"] = "roof_wood_gable" } }
		local building = { tier = "wood", storeys = { ["0"] = storey } }
		local function build(): { [string]: Instance }
			BuildingService.build(plot, CFrame.identity, building)
			local found = {}
			for _, model in (plot:FindFirstChild("Building") :: Instance):GetChildren() do
				assert(not found[model.Name], `{model.Name} drawn twice`)
				found[model.Name] = model
			end
			return found
		end
		local before = build()
		assert(before["wall 5,5,n"]:GetAttribute("PieceKey") == "5,5,n" and before["floors all"], "pieces are named and tagged")
		storey.walls["5,5,n"] = nil
		storey.walls["6,5,w"] = "wall_wood_window"
		storey.roofs["5,5"].height = 36
		local after = build()
		assert(after["wall 5,5,w"] == before["wall 5,5,w"] and after["floors all"] == before["floors all"], "unchanged pieces stay")
		assert(after["wall 6,5,w"] and not after["wall 5,5,n"], "a new wall is drawn, a removed one goes")
		assert(after["roof 5,5"] ~= before["roof 5,5"] and after["edge 5,5,w"] ~= before["edge 5,5,w"], "a moved roof takes its gable along")
		BuildingService.clear(plot)
		assert(#plot:GetChildren() == 0, "cleared")
	end)

	Log.info("SelfChecks", "all passed")
end

return SelfChecks
