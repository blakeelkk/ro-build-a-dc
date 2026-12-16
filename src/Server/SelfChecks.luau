--!strict
-- SelfChecks: assert-based checks run when the server starts in Studio.
-- The first failure stops the server with the check's name. Fake data only; never the DataStore.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig) -- checks its own items on load
local DataService = require(script.Parent.Services.DataService)
local Inventory = require(script.Parent.Inventory)
local Log = require(script.Parent.Log)
local Net = require(script.Parent.Net)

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

function SelfChecks.run()
	check("stats count only placed items, with the match bonus", function()
		local stats = Config.ComputeStats({
			r1 = { rack = "rack_frame", servers = { "srv_basic", "srv_basic" } }, -- tier 1 in tier 1: 1.5 each
			r2 = { rack = "rack_small", servers = { "srv_basic" } }, -- tier 1 in tier 2: 1
			p1 = "gen_diesel",
			c1 = "cool_fan",
		})
		assert(near(stats.income, 4), `income {stats.income}`)
		assert(stats.powerUsed == 3 and stats.powerCap == 5, "power")
		assert(stats.heat == 3 and stats.cooling == 5 and stats.efficiency == 1, "heat")
	end)

	check("efficiency and its 20% floor", function()
		local six = { "srv_basic", "srv_basic", "srv_basic", "srv_basic", "srv_basic", "srv_basic" }
		local warm = Config.ComputeStats({ r1 = { rack = "rack_dense", servers = six }, c1 = "cool_fan" })
		assert(near(warm.efficiency, 5 / 6), `6 heat vs 5 cooling gave {warm.efficiency}`)
		local hot = Config.ComputeStats({ r1 = { rack = "rack_standard", servers = { "srv_gpu" } }, c1 = "cool_fan" })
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
		}
		local fixes = Inventory.repair(data)
		assert(data.placements.p2 == "gen_diesel", "missing generator placed in lowest free slot")
		assert(data.placements.c1 == nil, "fan with count 0 removed")
		assert(data.placements.p5 == nil, "unknown id removed")
		assert(#fixes == 3, `expected 3 fixes, got {#fixes}`)

		local full = { items = { gen_diesel = 13 }, placements = {} }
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

	Log.info("SelfChecks", "all passed")
end

return SelfChecks
