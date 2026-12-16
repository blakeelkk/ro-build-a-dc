--!strict
-- DataCenterConfig: every balance number and item, plus shared maths. Read by server and client.
-- Rack, server and plot numbers are starting values, tuned in playtests.

local Config = {}

export type Item = {
	id: string,
	category: string, -- "Rack", "Server", "Power" or "Cooling"
	name: string,
	cost: number,
	color: Color3,
	tier: number?, -- racks and servers
	spaces: number?, -- racks
	income: number?, -- servers, $/s
	powerDraw: number?, -- servers
	heat: number?, -- servers
	powerOutput: number?, -- generators
	coolingOutput: number?, -- cooling
}

-- A slot's contents: a rack slot holds a rack and its servers; a wall slot holds an item id.
export type Placement = string | { rack: string, servers: { string } }

export type Stats = {
	income: number,
	powerUsed: number,
	powerCap: number,
	heat: number,
	cooling: number,
	efficiency: number,
}

----- Saving -----
Config.DataStoreName = "DataCenter_test" -- "DataCenter_live" from v0.4; DataService adds "_Studio" in Studio
Config.SaveVersion = 1 -- the save layout version this code knows

----- New players (given once, by Inventory.setupNewPlayer) -----
Config.StartingCash = 40
Config.StartingItems = { gen_diesel = 1, cool_fan = 1 }

----- Economy -----
Config.SellRefund = 0.5
Config.MinEfficiency = 0.2 -- overheating never drops income below 20%
Config.MatchBonus = 1.5 -- income multiplier for a server in a rack of its own tier
Config.OfflineRate = 0.2
Config.OfflineMaxHours = 8
Config.MaxPerSupportCategory = 12 -- generators, and cooling units
Config.PowerAndHeat = false -- v0.2 turns on the power limit and the overheat slowdown (review C11)
Config.ShopCategories = { Rack = true, Server = true } -- v0.2 adds Power and Cooling

----- Floor space (v0.1 to v0.2 only; replaced by forest clearing in v0.3) -----
Config.BaseRackSlots = 8
Config.SlotsPerExpansion = 8
Config.MaxExpansions = 3 -- 8 + 3 x 8 = 32 rack slots
Config.ExpansionBaseCost = 200
Config.ExpansionCostMultiplier = 10 -- $200, $2,000, $20,000

function Config.GetExpansionCost(expansionsOwned: number): number
	return math.floor(Config.ExpansionBaseCost * Config.ExpansionCostMultiplier ^ expansionsOwned)
end

----- Plots: 6 plots in a 3 x 2 layout, each 7 x 7 tiles of 12 studs -----
Config.MaxPlots = 6
Config.TileSize = 12
Config.GridSize = 7
Config.PlotSize = Config.TileSize * Config.GridSize -- 84 studs
Config.PlotSpacing = 100 -- centre to centre; leaves a 16-stud path between plots
Config.PlotOrigins = {} :: { Vector3 } -- plot centres, at ground level
for row = 0, 1 do
	for column = 0, 2 do
		table.insert(
			Config.PlotOrigins,
			Vector3.new((column - 1) * Config.PlotSpacing, 0, (row - 0.5) * Config.PlotSpacing)
		)
	end
end

----- Items -----
Config.Items = {
	-- Racks: hold servers; a server in a rack of its own tier earns MatchBonus
	{ id = "rack_frame", category = "Rack", name = "Open Frame Rack", cost = 10, tier = 1, spaces = 2, color = Color3.fromRGB(120, 120, 125) },
	{ id = "rack_small", category = "Rack", name = "Small Rack", cost = 100, tier = 2, spaces = 3, color = Color3.fromRGB(95, 95, 105) },
	{ id = "rack_standard", category = "Rack", name = "Standard Rack", cost = 1000, tier = 3, spaces = 4, color = Color3.fromRGB(70, 70, 85) },
	{ id = "rack_dense", category = "Rack", name = "High-Density Rack", cost = 12000, tier = 4, spaces = 6, color = Color3.fromRGB(50, 50, 65) },
	{ id = "rack_quantum", category = "Rack", name = "Quantum Rack", cost = 150000, tier = 5, spaces = 8, color = Color3.fromRGB(35, 30, 55) },

	-- Servers: the design doc's five tiers
	{ id = "srv_basic", category = "Server", name = "Basic Server", cost = 25, tier = 1, income = 1, powerDraw = 1, heat = 1, color = Color3.fromRGB(0, 170, 255) },
	{ id = "srv_blade", category = "Server", name = "Blade Server", cost = 250, tier = 2, income = 8, powerDraw = 5, heat = 6, color = Color3.fromRGB(0, 255, 140) },
	{ id = "srv_gpu", category = "Server", name = "GPU Cluster", cost = 2500, tier = 3, income = 60, powerDraw = 30, heat = 40, color = Color3.fromRGB(170, 90, 255) },
	{ id = "srv_ai", category = "Server", name = "AI Supercomputer", cost = 30000, tier = 4, income = 500, powerDraw = 200, heat = 260, color = Color3.fromRGB(255, 200, 0) },
	{ id = "srv_quantum", category = "Server", name = "Quantum Core", cost = 400000, tier = 5, income = 5000, powerDraw = 1500, heat = 1800, color = Color3.fromRGB(255, 80, 200) },

	-- Power
	{ id = "gen_diesel", category = "Power", name = "Diesel Generator", cost = 20, powerOutput = 5, color = Color3.fromRGB(200, 160, 60) },
	{ id = "gen_solar", category = "Power", name = "Solar Array", cost = 400, powerOutput = 40, color = Color3.fromRGB(40, 70, 140) },
	{ id = "gen_gas", category = "Power", name = "Gas Turbine", cost = 5000, powerOutput = 400, color = Color3.fromRGB(150, 150, 160) },
	{ id = "gen_nuclear", category = "Power", name = "Mini Reactor", cost = 80000, powerOutput = 5000, color = Color3.fromRGB(90, 220, 90) },

	-- Cooling
	{ id = "cool_fan", category = "Cooling", name = "Box Fan", cost = 15, coolingOutput = 5, color = Color3.fromRGB(200, 220, 235) },
	{ id = "cool_ac", category = "Cooling", name = "Air Conditioner", cost = 400, coolingOutput = 50, color = Color3.fromRGB(120, 200, 255) },
	{ id = "cool_liquid", category = "Cooling", name = "Liquid Cooling", cost = 6000, coolingOutput = 500, color = Color3.fromRGB(40, 140, 255) },
	{ id = "cool_immersion", category = "Cooling", name = "Immersion Tank", cost = 100000, coolingOutput = 6000, color = Color3.fromRGB(0, 230, 230) },
} :: { Item }

----- Load-time checks -----
local CATEGORIES = { Rack = true, Server = true, Power = true, Cooling = true }

Config.ItemsById = {} :: { [string]: Item }
local rackTiers: { [number]: boolean } = {}
for _, item in Config.Items do
	assert(Config.ItemsById[item.id] == nil, `duplicate item id {item.id}`)
	assert(CATEGORIES[item.category], `{item.id}: unknown category {item.category}`)
	assert(item.cost >= 0, `{item.id}: negative cost`)
	if item.category == "Server" then
		assert(item.tier, `{item.id}: server has no tier`)
	elseif item.category == "Rack" then
		assert(item.tier and item.spaces, `{item.id}: rack needs a tier and spaces`)
		assert(not rackTiers[item.tier], `{item.id}: two racks of tier {item.tier}`)
		rackTiers[item.tier] = true
	end
	Config.ItemsById[item.id] = item
end
for tier = 1, 5 do
	assert(rackTiers[tier], `no rack for server tier {tier}`)
end
for id in Config.StartingItems do
	assert(Config.ItemsById[id], `unknown starting item {id}`)
end

----- Shared maths -----

-- Income, power and heat from what is placed. Items in the inventory count for nothing.
function Config.ComputeStats(placements: { [string]: Placement }): Stats
	local stats: Stats = { income = 0, powerUsed = 0, powerCap = 0, heat = 0, cooling = 0, efficiency = 1 }
	for _, contents in placements do
		if type(contents) == "string" then
			local item = Config.ItemsById[contents]
			if item then
				stats.powerCap += item.powerOutput or 0
				stats.cooling += item.coolingOutput or 0
			end
		else
			local rack = Config.ItemsById[contents.rack]
			for _, serverId in contents.servers do
				local server = Config.ItemsById[serverId]
				if rack and server then
					local bonus = if server.tier == rack.tier then Config.MatchBonus else 1
					stats.income += (server.income or 0) * bonus
					stats.powerUsed += server.powerDraw or 0
					stats.heat += server.heat or 0
				end
			end
		end
	end
	if stats.heat > stats.cooling then
		stats.efficiency = math.max(Config.MinEfficiency, stats.cooling / stats.heat)
	end
	return stats
end

-- Money earned while away, and the seconds that counted (at most OfflineMaxHours; never negative).
function Config.OfflineEarnings(secondsAway: number, income: number, efficiency: number): (number, number)
	local seconds = math.clamp(secondsAway, 0, Config.OfflineMaxHours * 3600)
	return seconds * income * efficiency * Config.OfflineRate, seconds
end

-- "4.5" under 10, "1,234" under a million, then "12.35M", "1.20B" and so on.
function Config.FormatNumber(n: number): string
	local size = math.abs(n)
	if size < 10 then
		return string.format("%.1f", n)
	elseif size < 1e6 then
		local whole = tostring(math.floor(n))
		return (string.reverse((string.gsub(string.reverse(whole), "(%d%d%d)", "%1,"))):gsub("^(-?),", "%1"))
	end
	for _, suffix in { { 1e15, "Q" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } } do
		if size >= suffix[1] then
			return string.format("%.2f%s", n / suffix[1], suffix[2])
		end
	end
	return tostring(n)
end

return Config
