--!strict
-- SelfChecks: assert-based checks run when the server starts in Studio.
-- The first failure stops the server with the check's name. Fake data only; never the DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig) -- checks its own items on load
local DataService = require(script.Parent.Services.DataService)
local Inventory = require(script.Parent.Inventory)
local Log = require(script.Parent.Log)
local Net = require(script.Parent.Net)
local TutorialService = require(script.Parent.Services.TutorialService)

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

-- Rack tiles are filled lowest first: "1,1", then "2,1".
local T1, T2 = Config.TileKeys[1], Config.TileKeys[2]

-- Cleared land for a fake save: the first count tiles.
local function land(count: number): { [string]: boolean }
	local tiles = {}
	for i = 1, count do
		tiles[Config.TileKeys[i]] = true
	end
	return tiles
end

function SelfChecks.run()
	check("stats count only placed items, with the match bonus", function()
		local stats = Config.ComputeStats({
			[T1] = { rack = "rack_frame", servers = { "srv_basic", "srv_basic" } }, -- tier 1 in tier 1: 1.5 each
			[T2] = { rack = "rack_small", servers = { "srv_basic" } }, -- tier 1 in tier 2: 1
			p1 = "gen_diesel",
			c1 = "cool_fan",
		})
		assert(near(stats.income, 4), `income {stats.income}`)
		assert(stats.powerUsed == 3 and stats.powerCap == 5, "power")
		assert(stats.heat == 3 and stats.cooling == 5 and stats.efficiency == 1, "heat")
	end)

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

	check("efficiency and its 20% floor", function()
		local six = { "srv_basic", "srv_basic", "srv_basic", "srv_basic", "srv_basic", "srv_basic" }
		local warm = Config.ComputeStats({ [T1] = { rack = "rack_dense", servers = six }, c1 = "cool_fan" })
		assert(near(warm.efficiency, 5 / 6), `6 heat vs 5 cooling gave {warm.efficiency}`)
		local hot = Config.ComputeStats({ [T1] = { rack = "rack_standard", servers = { "srv_gpu" } }, c1 = "cool_fan" })
		assert(hot.efficiency == Config.MinEfficiency, `40 heat vs 5 cooling gave {hot.efficiency}`)
	end)

	check("offline earnings", function()
		assert(Config.OfflineEarnings(0, 100, 1) == 0, "zero gap")
		assert(Config.OfflineEarnings(-100, 100, 1) == 0, "negative gap")
		local amount, seconds = Config.OfflineEarnings(3 * 3600, 100, 1)
		assert(near(amount, 216000) and seconds == 10800, "3 hours")
		amount, seconds = Config.OfflineEarnings(3 * 86400, 100, 1)
		assert(near(amount, 576000) and seconds == 8 * 3600, "3 days caps at 8 hours")
	end)

	check("new player gets starting cash and items, placed", function()
		local data = { cash = 0, items = {}, placements = {} }
		Inventory.setupNewPlayer(data)
		assert(data.cash == Config.StartingCash, "cash")
		assert(data.items.gen_diesel == 1 and data.placements.p1 == "gen_diesel", "generator")
		assert(data.items.cool_fan == 1 and data.placements.c1 == "cool_fan", "fan")
		assert(next(Inventory.unplaced(data)) == nil, "nothing left in the inventory")
	end)

	check("repair: counts win", function()
		local data = {
			items = { gen_diesel = 2, cool_fan = 0 },
			placements = { p1 = "gen_diesel", c1 = "cool_fan", p5 = "not_an_item" },
			clearedTiles = { ["4,4"] = true },
			tool = "axe_hand",
		}
		local fixes = Inventory.repair(data)
		assert(data.placements.p2 == "gen_diesel", "missing generator placed in lowest free slot")
		assert(data.placements.c1 == nil, "fan with count 0 removed")
		assert(data.placements.p5 == nil, "unknown id removed")
		assert(#fixes == 3, `expected 3 fixes, got {#fixes}`)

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
		for _ = 1, 8 do
			assert(Inventory.buy(rich, "rack_frame"), "fill rack tiles")
		end
		ok, message = Inventory.buy(rich, "rack_frame")
		assert(message == "No free slot", "one rack per cleared tile")
		assert(Inventory.clearTile(rich, "7,7") and not Inventory.clearTile(rich, "7,7"), "clear a tile once")
		assert(not Inventory.clearTile(rich, "8,1") and not Inventory.clearTile(rich, "1,1; x"), "only tiles on the grid")
		assert(Inventory.buy(rich, "rack_frame") and rich.placements["7,7"], "a cleared tile opens a rack slot")
	end)

	check("servers: placing, the match bonus, taking out and selling", function()
		local data = { cash = 1000, items = { gen_gas = 1 }, placements = { p1 = "gen_gas" }, clearedTiles = land(8), tool = "axe_hand" } -- 400 power
		assert(Inventory.buy(data, "rack_frame"), "buy rack") -- r1: tier 1, 2 spaces
		for _ = 1, 3 do
			assert(Inventory.buy(data, "srv_basic"), "buy server")
		end
		local _, message = Inventory.placeServer(data, "srv_blade", T1)
		assert(message == "None in inventory", "none in inventory")
		_, message = Inventory.placeServer(data, "rack_frame", T1)
		assert(message == "Unknown item", "only servers go in racks")
		_, message = Inventory.placeServer(data, "srv_basic", {} :: any)
		assert(message == "No rack there", "forged slot")
		assert(Inventory.placeServer(data, "srv_basic", T1) and Inventory.placeServer(data, "srv_basic", T1), "place two")
		_, message = Inventory.placeServer(data, "srv_basic", T1)
		assert(message == "Rack is full", "rack is full")
		assert(near(Config.ComputeStats(data.placements).income, 3), "two matched Basic Servers earn 1.5 each")

		assert(Inventory.buy(data, "rack_small") and Inventory.placeServer(data, "srv_basic", T2), "Small Rack")
		assert(near(Config.ComputeStats(data.placements).income, 4), "a Basic Server in a Small Rack earns 1")

		assert(Inventory.unplaceServer(data, T2, 1), "take out")
		assert(Inventory.unplaced(data).srv_basic == 1, "taken out goes to the inventory")
		assert(not Inventory.unplaceServer(data, T2, 1), "empty space")
		assert(not Inventory.unplaceServer(data, T1, 1.5), "forged index")

		assert(Inventory.sell(data, "srv_basic"), "sell server")
		assert(data.items.srv_basic == 2 and #data.placements[T1].servers == 2, "selling takes from the inventory first")
		assert(Inventory.sell(data, "srv_basic"), "sell placed server")
		assert(data.items.srv_basic == 1 and #data.placements[T1].servers == 1, "then from a rack")

		local cash = data.cash
		assert(Inventory.sell(data, "rack_frame"), "sell rack")
		assert(data.cash == cash + 5, "refunds half the rack's price only")
		assert(data.placements[T1] == nil and Inventory.unplaced(data).srv_basic == 1, "its server moves to the inventory")
	end)

	check("repair: racks and the servers in them", function()
		local data = {
			items = { rack_frame = 1, rack_small = 1, srv_basic = 1, srv_blade = 1, gen_gas = 1 },
			clearedTiles = land(2),
			tool = "axe_hand",
			placements = {
				[T1] = { rack = "rack_frame", servers = { "srv_basic", "srv_basic", "srv_gpu", "junk" } },
				r40 = { rack = "rack_frame", servers = {} }, -- a slot the player doesn't have
				r3 = "gen_diesel", -- the wrong kind of slot
				p1 = "gen_gas",
			},
		}
		Inventory.repair(data)
		local r1 = data.placements[T1]
		assert(#r1.servers == 1 and r1.servers[1] == "srv_basic", "extra, unknown and overflowing servers removed")
		assert(data.placements.r40 == nil and data.placements.r3 == nil, "bad slots cleared")
		assert(data.placements[T2] and data.placements[T2].rack == "rack_small", "unplaced rack placed")
		assert(Inventory.unplaced(data).srv_blade == 1, "servers are never placed by repair")
	end)

	check("power: placing, the 12 limit, and selling a needed generator", function()
		-- A new player: one Diesel Generator (5 power) and one Box Fan
		local data = { cash = 1e6, items = {}, placements = {}, clearedTiles = land(8), tool = "axe_hand" }
		Inventory.setupNewPlayer(data)
		data.cash = 1e6
		assert(Inventory.buy(data, "rack_dense"), "buy rack") -- r1: 6 spaces
		for _ = 1, 6 do
			assert(Inventory.buy(data, "srv_basic"), "buy server")
		end
		for _ = 1, 5 do
			assert(Inventory.placeServer(data, "srv_basic", T1), "5 power runs 5 Basic Servers")
		end
		local _, message = Inventory.placeServer(data, "srv_basic", T1)
		assert(message == "Not enough power", "not enough power")
		_, message = Inventory.sell(data, "gen_diesel")
		assert(message == "Servers need this power", "selling a needed generator")
		assert(Inventory.buy(data, "gen_diesel") and data.placements.p2 == "gen_diesel", "second generator on the wall")
		assert(Inventory.placeServer(data, "srv_basic", T1), "placing with the new power")
		assert(Inventory.sell(data, "cool_fan"), "cooling can always be sold")

		for _ = 3, Config.MaxPerSupportCategory do
			assert(Inventory.buy(data, "gen_diesel"), "fill generator slots")
		end
		_, message = Inventory.buy(data, "gen_solar")
		assert(message == "Limit reached", "12 generators at most")
	end)

	check("repair: servers beyond the power are taken out", function()
		local data = {
			items = { gen_diesel = 1, rack_frame = 2, srv_basic = 2, srv_blade = 1 },
			clearedTiles = land(2),
			tool = "axe_hand",
			placements = {
				p1 = "gen_diesel", -- 5 power
				[T1] = { rack = "rack_frame", servers = { "srv_basic", "srv_basic" } }, -- 2 draw
				[T2] = { rack = "rack_frame", servers = { "srv_blade" } }, -- 5 draw: 7 in all
			},
		}
		Inventory.repair(data)
		assert(#data.placements[T2].servers == 0 and #data.placements[T1].servers == 2, "highest rack emptied first")
		assert(Inventory.unplaced(data).srv_blade == 1, "taken out to the inventory")
	end)

	check("forest: tiles, trees, axes and wood", function()
		assert(Config.TileXY("4,4") == 4 and Config.TileXY("0,1") == nil and Config.TileXY("r1") == nil, "tile keys")
		local count, hits, wood = Config.TreesFor("4,5")
		assert((count == 1 or count == 2) and hits == 3 and wood == 2, "ring 1 trees")
		count, hits, wood = Config.TreesFor("1,1")
		assert(count == 3 and hits == 8 and wood == 8, "ring 3 trees")

		local data = { cash = 0, items = {}, placements = {}, clearedTiles = {}, wood = 0, tool = "not_a_tool" }
		Inventory.setupNewPlayer(data)
		Inventory.repair(data)
		assert(data.clearedTiles["4,4"] and #Inventory.rackSlots(data) == 1, "a new player has room for one rack")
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
		ok, message = Inventory.sell(data, "chainsaw")
		assert(not ok and message == "Axes can't be sold", "axes aren't sold")
	end)

	check("forest: the first rack and server take about four ring-1 trees", function()
		local cost = Config.ItemsById.rack_frame.cost + Config.ItemsById.srv_basic.cost
		local _, _, wood = Config.TreesFor("4,5")
		assert(math.ceil(cost / (wood * Config.WoodValue)) <= 4, "first rack and server cost")
	end)

	check("every stored example save loads cleanly", function()
		local count = 0
		for _, module in script.Parent.Fixtures:GetChildren() do
			if module:IsA("ModuleScript") then
				count += 1
				local fixture = require(module) :: any
				local data = {}
				local fixes = DataService.loadFixture(data, fixture)
				assert(#fixes == 0, `{module.Name}: repair changed it: {table.concat(fixes, "; ")}`)
				assert(data.version == Config.SaveVersion, `{module.Name}: upgraded to the current version`)
				assert(type(data.tutorialDone) == "table" and type(data.clearedTiles) == "table", `{module.Name}: every template key present`)
				local stats = Config.ComputeStats(data.placements)
				assert(stats.powerUsed <= stats.powerCap and stats.income > 0, `{module.Name}: a working base`)
				data.items.srv_basic = 99
				assert(fixture.items.srv_basic ~= 99, `{module.Name}: loading copies the fixture`)
			end
		end
		assert(count >= 1, "at least one example save")
	end)

	check("tutorial: who counts as a new player", function()
		assert(#TutorialService.STEPS == 8 and TutorialService.STEPS[1].id == "chop", "eight steps, chop first")
		local data = { wood = 0, items = { gen_diesel = 1, cool_fan = 1 } }
		assert(TutorialService.isNewPlayer(data), "starting items only")
		data.wood = 1
		assert(not TutorialService.isNewPlayer(data), "has wood")
		data.wood, data.items.rack_frame = 0, 1
		assert(not TutorialService.isNewPlayer(data), "has a rack")
	end)

	Log.info("SelfChecks", "all passed")
end

return SelfChecks
