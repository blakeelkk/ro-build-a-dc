--!strict
-- DataCenterConfig: every balance number and item, plus shared maths. Read by server and client.
-- Rack, server and plot numbers are starting values, tuned in playtests.

local Config = {}

export type Item = {
	id: string,
	category: string, -- "Rack", "Server", "Power", "Cooling", "Tool", "Wall" or "Roof"
	name: string,
	cost: number,
	color: Color3,
	tier: number?, -- racks and servers
	slots: number?, -- racks and servers: a tier-N rack has RackBays bays of N slots, a tier-N server fills N
	size: { number }?, -- racks: tiles covered, { x, y }
	income: number?, -- servers, $/s
	powerDraw: number?, -- servers
	heat: number?, -- servers
	powerOutput: number?, -- generators
	coolingOutput: number?, -- cooling
	modelFace: string?, -- cooling: the side of its model that faces out from the rack: "top" (+Y), "side" (+X) or "back" (+Z)
	mount: string?, -- cooling: its place on the rack's back: "floor", "middle" or "top" (see CoolerLayout)
	unit: Vector3?, -- cooling: its fixed size in studs on the rack's back (width, height, depth out from the rack)
	damage: number?, -- tools: health taken per hit
	cooldown: number?, -- tools: seconds between hits
	buildTier: string?, -- walls and roofs: "wood", "stone" or "industrial" (Config.BuildingTiers)
	kind: string?, -- walls and roofs: "solid", "window", ... (Config.WallKinds, Config.RoofKinds)
	woodCost: number?, -- walls and roofs of the Wood tier: paid in wood, not cash
}

-- A rack, keyed by its anchor tile (lowest x, lowest y). servers maps a start slot ("1".."20") to a server id.
-- coolers lists the Cooling items fitted to the rack, in the order they were fitted (see CoolerLayout).
-- cooler is the old single cooler, turned into coolers by Inventory.repair.
export type RackPlacement = { rack: string, facing: number?, servers: { [string]: string }, coolers: { string }?, cooler: string? } -- facing: see ValidFacing
-- A wall slot holds an item id; a tile holds a rack.
export type Placement = string | RackPlacement

export type RackStats = { heat: number, cooling: number, efficiency: number }
export type Stats = {
	income: number, -- after each rack's efficiency
	rawIncome: number, -- as if every rack were cool enough
	powerUsed: number,
	powerCap: number,
	heat: number,
	cooling: number,
	efficiency: number, -- income / rawIncome, for the overheat banner
	racks: { [string]: RackStats }, -- by anchor
}

----- Saving -----
Config.DataStoreName = "DataCenter_live" -- FROZEN from v0.4: renaming it wipes every player. DataService adds "_Studio" in Studio
Config.SaveVersion = 3 -- the save layout version this code knows

----- New players (given once, by Inventory.setupNewPlayer) -----
Config.StartingCash = 0 -- the first money comes from wood (v0.3)
Config.StartingItems = { gen_diesel = 1, cool_fan = 1 }

----- Economy -----
Config.SellRefund = 0.5
Config.MinEfficiency = 0.2 -- overheating never drops income below 20%
-- Every rack has this many bays side by side, each one slot per tier tall: a server of the rack's
-- tier fills one bay, and no server spans two.
Config.RackBays = 4
Config.MatchBonus = 1.5 -- income multiplier for a server in a rack of its own tier
Config.OfflineRate = 0.2
Config.OfflineMaxHours = 8
Config.MaxPerSupportCategory = 12 -- generators (coolers have no limit: the room on each rack limits them)
Config.PowerAndHeat = true -- the power limit and the overheat slowdown, on from v0.2 (review C11)
Config.ShopCategories = { Rack = true, Server = true, Power = true, Cooling = true, Tool = true, Wall = true, Roof = true }

----- Building (v0.5): floors, walls and roofs in three tiers. Floor tiers go up together, plot-wide -----
Config.BuildingTiers = { "wood", "stone", "industrial" }
Config.TierIndex = { wood = 1, stone = 2, industrial = 3 } :: { [string]: number }
Config.WallHeight = { wood = 32, stone = 40, industrial = 52 } :: { [string]: number }
-- Per floored tile, and per wall or roof item: wood at the Wood tier, cash above it
Config.FloorPrice = { wood = { wood = 4 }, stone = { cash = 400 }, industrial = { cash = 4000 } } :: { [string]: { wood: number?, cash: number? } }
Config.PiecePrice = { wood = { wood = 2 }, stone = { cash = 50 }, industrial = { cash = 400 } } :: { [string]: { wood: number?, cash: number? } }
Config.UpgradePrice = { stone = 50000, industrial = 750000 } :: { [string]: number }
Config.FloorsToUpgrade = { stone = 16, industrial = 48 } :: { [string]: number }
Config.TierBanner = {
	stone = "You can now purchase stone brick walls and slate roofing",
	industrial = "You can now purchase industrial brick walls and corrugated metal roofing",
} :: { [string]: string }
Config.RoofMin, Config.RoofMax, Config.RoofStep, Config.RoofPitch = 20, 80, 4, 8 -- studs above the floor; a slope rises RoofPitch per tile
Config.RackNeedsTier = { [4] = "stone", [5] = "industrial" } :: { [number]: string? } -- by rack tier; tiers 2+ need a floor, tier 1 doesn't
Config.WallKinds = { "solid", "window", "doorway", "loading" }
Config.RoofKinds = { "flat", "skylight", "slope", "ridge", "outer", "inner", "gable", "eave" }
Config.RoofEdgeKinds = { gable = true, eave = true } -- sit on a tile edge; the rest cover a tile

----- Forest (v0.3): each plot is a GridSize x GridSize grid of tiles keyed "x,y"; racks stand on cleared tiles -----
Config.StartingTool = "axe_hand"
-- Trees per tile by ring (tiles out from the clearing): count, hits per tree, wood per tree.
-- Ring 1 alternates 1 and 2 trees per tile; ring 3 also covers anything further out.
Config.TreeRings = {
	{ trees = { 1, 2 }, hits = 3, wood = 2 },
	{ trees = { 2 }, hits = 5, wood = 4 },
	{ trees = { 3 }, hits = 8, wood = 8 },
}
Config.WoodValue = 5 -- $ per wood at the stand
Config.ChopRange = 10 -- studs from the character to a tree
Config.StandRange = 12 -- studs from the character to their wood stand
Config.RackRange = 12 -- studs from the character to the centre of a rack model

----- Day and night -----
Config.DayCycleMinutes = 20 -- one full day and night
Config.DayStartClockTime = 6 -- the time of day at server time 0 (sunrise)

-- The time of day (0-24) at a server time. Every player uses workspace:GetServerTimeNow(), so all see the same sun.
function Config.ClockTimeAt(serverTime: number): number
	return (Config.DayStartClockTime + serverTime / (Config.DayCycleMinutes * 60) * 24) % 24
end

----- Settings -----
-- Each setting in the save (data.settings) and the player attribute the client reads it from.
Config.SettingAttributes = { animals = "AnimalVolume", ambience = "AmbienceVolume", effects = "EffectsVolume" }

-- Night, from dusk to dawn: when the owls are out.
Config.NightStart, Config.NightEnd = 19, 5.5
function Config.IsNight(clockTime: number): boolean
	return clockTime >= Config.NightStart or clockTime < Config.NightEnd
end

----- Plots: 8 plots (one per player) in a 4 x 2 layout, each 15 x 15 tiles of 12 studs, all forest -----
Config.MaxPlots = 8
Config.TileSize = 12
Config.GridSize = 15 -- odd, so there's a middle tile (11 before save version 2)
Config.PlotSize = Config.TileSize * Config.GridSize -- 180 studs
Config.PlotSpacing = Config.PlotSize -- centre to centre: neighbouring plots touch, one forest
-- The rows sit either side of the river (along X at z = 0, built by MapService), fronts facing it: plots 1-4 on
-- the north bank (z < 0) face +Z as before; plots 5-8 on the south bank are turned half round. Everything on a
-- plot is placed in its frame (Config.PlotFrames), so tile keys, facings and saves mean the same on both banks.
Config.PlotRowZ = 70 + Config.PlotSize / 2 -- plot fronts 70 studs from the river's centre, speed paths at 52
Config.PlotOrigins = {} :: { Vector3 } -- plot centres, at ground level
Config.PlotFrames = {} :: { CFrame } -- plot centres with their turn: local +Z is the plot's front
for row = 0, 1 do
	for column = 0, 3 do
		local origin = Vector3.new((column - 1.5) * Config.PlotSpacing, 0, (row * 2 - 1) * Config.PlotRowZ)
		table.insert(Config.PlotOrigins, origin)
		table.insert(Config.PlotFrames, CFrame.new(origin) * CFrame.Angles(0, row * math.pi, 0))
	end
end
-- Speed lanes: the dirt paths along each bank (Enum.Material.Ground, used nowhere else) and the bridges speed a
-- player running the lane's way, one way round a loop marked with arrows: the north path runs east (+X), the
-- middle and hub bridges cross south (+Z), the south path runs west (-X), the west bridge crosses back north.
Config.PathSpeedMultiplier = 3.25
-- How a tool sits in hand, from the HumanoidRootPart (X right, Y up, -Z forward), by its template's Hold attribute.
-- Each pose places the tool's RightHandGrip attachment: the tool's +Y (shaft or bar) along `shaft`, its +Z (blade
-- or cutting edge) towards `edge`. ToolHoldController moves between them; the server only welds the rest pose.
local function pose(at: Vector3, shaft: Vector3, edge: Vector3): CFrame
	local y = shaft.Unit
	local z = (edge - y * edge:Dot(y)).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end
Config.ToolHolds = {
	-- The chainsaw: at the right hip, bar forward, teeth down; pushed out in front, level, while cutting.
	TwoHanded = {
		rest = pose(Vector3.new(0.55, -0.85, -0.7), Vector3.new(0, 0.17, -1), Vector3.new(0, -1, -0.17)),
		active = pose(Vector3.new(0.3, -0.35, -1.3), Vector3.new(0, -0.1, -1), Vector3.new(0, -1, 0.1)),
	},
	-- The axes: the shaft back over the right shoulder, the hand in front of it and the head behind the player's head,
	-- blade up. A swing (Config.ToolHolds.Shoulder.swing, seconds from the click) goes A: back up over the
	-- shoulder, B: forward and starting down over the head, C: across and down to the left hip, then home; the hit
	-- lands at `impact`, when the axe reaches C.
	Shoulder = {
		rest = pose(Vector3.new(1.2, 0.95, -0.55), Vector3.new(-0.65, 0.45, 0.6), Vector3.new(0, 1, 0)),
		swing = {
			{ at = 0.08, pose = pose(Vector3.new(0.7, 2.2, 0.15), Vector3.new(0.2, 0.55, 0.8), Vector3.new(-0.2, 1, -0.4)) },
			{ at = 0.13, pose = pose(Vector3.new(0.55, 1.75, -0.95), Vector3.new(-0.3, 0.9, -0.35), Vector3.new(-0.3, 0.2, -1)), ease = "in" },
			{ at = 0.18, pose = pose(Vector3.new(-0.45, 0.4, -1.0), Vector3.new(-0.5, -0.2, -0.85), Vector3.new(-0.6, -0.8, 0)), ease = "in" },
			{ at = 0.21, pose = pose(Vector3.new(-0.45, 0.4, -1.0), Vector3.new(-0.5, -0.2, -0.85), Vector3.new(-0.6, -0.8, 0)) },
		},
		back = 0.09, -- seconds from the last key home to rest (0.3 s in all: under the steel axe's cooldown)
		impact = 0.18,
	},
}
Config.Bridges = {
	{ x = -Config.PlotSpacing, z = -1 },
	{ x = Config.PlotSpacing, z = 1 },
	{ x = 450, z = 1 }, -- lands on the hub
}
Config.BridgeHalfWidth, Config.BridgeHalfLength = 6, 50

-- The lane's direction for a player at position standing on floor, or nil off the lanes.
function Config.LaneDirection(position: Vector3, floor: Enum.Material): Vector3?
	if floor == Enum.Material.Ground then
		return Vector3.new(if position.Z < 0 then 1 else -1, 0, 0)
	elseif floor == Enum.Material.WoodPlanks and math.abs(position.Z) <= Config.BridgeHalfLength then
		for _, bridge in Config.Bridges do
			if math.abs(position.X - bridge.x) <= Config.BridgeHalfWidth + 1 then
				return Vector3.new(0, 0, bridge.z)
			end
		end
	end
	return nil
end
local middle = (Config.GridSize + 1) / 2
Config.StartingTiles = { `{middle},{middle}` } -- the middle tile: room for one small rack

----- Items -----
Config.Items = {
	-- Racks: hold servers; a server in a rack of its own tier earns MatchBonus
	{ id = "rack_frame", category = "Rack", name = "Open Frame Rack", cost = 10, tier = 1, slots = 4, size = { 1, 1 }, color = Color3.fromRGB(120, 120, 125) },
	{ id = "rack_small", category = "Rack", name = "Small Rack", cost = 100, tier = 2, slots = 8, size = { 1, 1 }, color = Color3.fromRGB(95, 95, 105) },
	{ id = "rack_standard", category = "Rack", name = "Standard Rack", cost = 1000, tier = 3, slots = 12, size = { 1, 2 }, color = Color3.fromRGB(70, 70, 85) },
	{ id = "rack_dense", category = "Rack", name = "High-Density Rack", cost = 12000, tier = 4, slots = 16, size = { 1, 2 }, color = Color3.fromRGB(50, 50, 65) },
	{ id = "rack_quantum", category = "Rack", name = "Quantum Rack", cost = 150000, tier = 5, slots = 20, size = { 2, 2 }, color = Color3.fromRGB(35, 30, 55) },

	-- Servers: the design doc's five tiers
	{ id = "srv_basic", category = "Server", name = "Basic Server", cost = 25, tier = 1, slots = 1, income = 1, powerDraw = 1, heat = 1, color = Color3.fromRGB(0, 170, 255) },
	{ id = "srv_blade", category = "Server", name = "Blade Server", cost = 250, tier = 2, slots = 2, income = 8, powerDraw = 5, heat = 6, color = Color3.fromRGB(0, 255, 140) },
	{ id = "srv_gpu", category = "Server", name = "GPU Cluster", cost = 2500, tier = 3, slots = 3, income = 60, powerDraw = 30, heat = 40, color = Color3.fromRGB(170, 90, 255) },
	{ id = "srv_ai", category = "Server", name = "AI Supercomputer", cost = 30000, tier = 4, slots = 4, income = 500, powerDraw = 200, heat = 260, color = Color3.fromRGB(255, 200, 0) },
	{ id = "srv_quantum", category = "Server", name = "Quantum Core", cost = 400000, tier = 5, slots = 5, income = 5000, powerDraw = 1500, heat = 1800, color = Color3.fromRGB(255, 80, 200) },

	-- Power
	{ id = "gen_diesel", category = "Power", name = "Diesel Generator", cost = 20, powerOutput = 5, color = Color3.fromRGB(200, 160, 60) },
	{ id = "gen_solar", category = "Power", name = "Solar Array", cost = 400, powerOutput = 40, color = Color3.fromRGB(40, 70, 140) },
	{ id = "gen_gas", category = "Power", name = "Gas Turbine", cost = 5000, powerOutput = 400, color = Color3.fromRGB(150, 150, 160) },
	{ id = "gen_nuclear", category = "Power", name = "Mini Reactor", cost = 80000, powerOutput = 5000, color = Color3.fromRGB(90, 220, 90) },

	-- Cooling
	-- Cooling: fitted to racks, side by side, and cools only its rack (CoolerOutput: full on its own tier or
	-- lower, half per tier above). A full rack of matching servers makes about 4, 24, 160, 1040 and 7200 heat by
	-- tier; each tier's cooler covers that with about a quarter to spare.
	{ id = "cool_fan", category = "Cooling", name = "Box Fan", cost = 15, tier = 1, coolingOutput = 5, modelFace = "top", mount = "top", unit = Vector3.new(2.5, 2.5, 0.9), color = Color3.fromRGB(200, 220, 235) },
	{ id = "cool_ac", category = "Cooling", name = "Air Conditioner", cost = 400, tier = 2, coolingOutput = 50, modelFace = "side", mount = "top", unit = Vector3.new(2.5, 1.875, 0.8), color = Color3.fromRGB(220, 205, 170) },
	{ id = "cool_immersion", category = "Cooling", name = "Immersion Tank", cost = 6000, tier = 3, coolingOutput = 200, modelFace = "back", mount = "floor", unit = Vector3.new(4, 4, 3.5), color = Color3.fromRGB(40, 60, 80) },
	{ id = "cool_liquid", category = "Cooling", name = "Liquid Cooling", cost = 100000, tier = 4, coolingOutput = 4000, modelFace = "side", mount = "middle", unit = Vector3.new(3.6, 4.95, 0.675), color = Color3.fromRGB(0, 230, 255) },
	{ id = "cool_thermo", category = "Cooling", name = "Thermonuclear Cooling", cost = 1500000, tier = 5, coolingOutput = 16000, modelFace = "back", mount = "floor", unit = Vector3.new(4.5, 4.5, 2.7), color = Color3.fromRGB(190, 90, 255) },

	-- Tools (v0.3): buying one sets data.tool; never sold
	{ id = "axe_hand", category = "Tool", name = "Hand Axe", cost = 0, damage = 1, cooldown = 0.4, color = Color3.fromRGB(140, 100, 60) },
	{ id = "axe_steel", category = "Tool", name = "Steel Axe", cost = 500, damage = 2, cooldown = 0.35, color = Color3.fromRGB(170, 175, 185) },
	{ id = "chainsaw", category = "Tool", name = "Chainsaw", cost = 5000, damage = 4, cooldown = 0.25, color = Color3.fromRGB(230, 120, 20) },
} :: { Item }

-- Walls and roofs: one item per tier and kind, e.g. wall_stone_window ("Stone Window Wall"), roof_industrial_skylight
local TIER_COLOURS = { wood = Color3.fromRGB(150, 110, 70), stone = Color3.fromRGB(130, 130, 135), industrial = Color3.fromRGB(120, 70, 55) }
local ROOF_NAMES = { flat = "Flat Roof", skylight = "Skylight", slope = "Roof Slope", ridge = "Roof Ridge", outer = "Outer Roof Corner", inner = "Inner Roof Corner", gable = "Gable", eave = "Eave" }
for _, tier in Config.BuildingTiers do
	local price = Config.PiecePrice[tier]
	local tierName = string.upper(string.sub(tier, 1, 1)) .. string.sub(tier, 2)
	for _, kind in Config.WallKinds do
		local kindName = string.upper(string.sub(kind, 1, 1)) .. string.sub(kind, 2)
		table.insert(Config.Items, { id = `wall_{tier}_{kind}`, category = "Wall", name = `{tierName} {kindName} Wall`, cost = price.cash or 0, woodCost = price.wood, buildTier = tier, kind = kind, color = TIER_COLOURS[tier] })
	end
	for _, kind in Config.RoofKinds do
		table.insert(Config.Items, { id = `roof_{tier}_{kind}`, category = "Roof", name = `{tierName} {ROOF_NAMES[kind]}`, cost = price.cash or 0, woodCost = price.wood, buildTier = tier, kind = kind, color = TIER_COLOURS[tier] })
	end
end

----- Load-time checks -----
local CATEGORIES = { Rack = true, Server = true, Power = true, Cooling = true, Tool = true, Wall = true, Roof = true }

Config.ItemsById = {} :: { [string]: Item }
local rackTiers: { [number]: boolean } = {}
for _, item in Config.Items do
	assert(Config.ItemsById[item.id] == nil, `duplicate item id {item.id}`)
	assert(CATEGORIES[item.category], `{item.id}: unknown category {item.category}`)
	assert(item.cost >= 0, `{item.id}: negative cost`)
	if item.category == "Server" then
		assert(item.tier and item.slots == item.tier, `{item.id}: server needs a tier and slots == tier`)
	elseif item.category == "Rack" then
		assert(item.tier, `{item.id}: rack has no tier`)
		assert(item.slots == item.tier * Config.RackBays, `{item.id}: rack slots must be RackBays × tier`)
		local size = item.size or {}
		local footprint = `{size[1]}x{size[2]}`
		assert(footprint == "1x1" or footprint == "1x2" or footprint == "2x2", `{item.id}: unknown footprint {footprint}`)
		assert(not rackTiers[item.tier], `{item.id}: two racks of tier {item.tier}`)
		rackTiers[item.tier] = true
	elseif item.category == "Cooling" then
		assert(item.tier and item.coolingOutput and item.unit, `{item.id}: cooler needs a tier, coolingOutput and a unit`)
		assert(item.modelFace == "top" or item.modelFace == "side" or item.modelFace == "back", `{item.id}: unknown modelFace`)
		assert(item.mount == "floor" or item.mount == "middle" or item.mount == "top", `{item.id}: unknown mount`)
	elseif item.category == "Tool" then
		assert(item.damage and item.cooldown, `{item.id}: tool needs damage and a cooldown`)
	elseif item.category == "Wall" or item.category == "Roof" then
		assert(item.buildTier and Config.TierIndex[item.buildTier] and item.kind, `{item.id}: piece needs a buildTier and a kind`)
	end
	Config.ItemsById[item.id] = item
end
for tier = 1, 5 do
	assert(rackTiers[tier], `no rack for server tier {tier}`)
end
for id in Config.StartingItems do
	assert(Config.ItemsById[id], `unknown starting item {id}`)
end
assert(Config.ItemsById[Config.StartingTool], "unknown starting tool")

----- Shared maths -----

-- A tile's grid position from its key, or nil if the key isn't a tile on the grid.
function Config.TileXY(key: string): (number?, number?)
	local x, y = string.match(key, "^(%d+),(%d+)$")
	local tx, ty = tonumber(x), tonumber(y)
	if tx and ty and tx >= 1 and ty >= 1 and tx <= Config.GridSize and ty <= Config.GridSize then
		return tx, ty
	end
	return nil, nil
end

-- Every tile key, row by row: "1,1", "2,1", ... "7,7". Lowest first, for picking a free rack tile.
Config.TileKeys = {} :: { string }
for y = 1, Config.GridSize do
	for x = 1, Config.GridSize do
		table.insert(Config.TileKeys, `{x},{y}`)
	end
end

-- A tile's centre relative to the plot centre, at y = 0. Nil if the key isn't a tile.
function Config.TileOffset(key: string): Vector3?
	local x, y = Config.TileXY(key)
	if not x or not y then
		return nil
	end
	local centre = (Config.GridSize + 1) / 2
	return Vector3.new((x - centre) * Config.TileSize, 0, (y - centre) * Config.TileSize)
end

-- A rack's facing: where its open front points. 0 = +Z (toward the plot's front edge), 1 = +X, 2 = -Z,
-- 3 = -X. An odd facing is a quarter turn, which swaps the footprint's x and y.
function Config.ValidFacing(facing: any): boolean
	return type(facing) == "number" and facing % 1 == 0 and facing >= 0 and facing <= 3
end

-- The tiles a rack covers from its anchor, in grid order. Nil if the id isn't a rack, the anchor
-- isn't a tile, or any covered tile is off the grid.
function Config.RackTiles(rackId: string, anchorKey: string, facing: number?): { string }?
	local item = if type(rackId) == "string" then Config.ItemsById[rackId] else nil
	local ax, ay
	if type(anchorKey) == "string" then
		ax, ay = Config.TileXY(anchorKey)
	end
	if not item or item.category ~= "Rack" or not ax or not ay then
		return nil
	end
	local size = item.size :: { number }
	local w, h = size[1], size[2]
	if (facing or 0) % 2 == 1 then
		w, h = h, w
	end
	if ax + w - 1 > Config.GridSize or ay + h - 1 > Config.GridSize then
		return nil
	end
	local tiles = {}
	for y = ay, ay + h - 1 do
		for x = ax, ax + w - 1 do
			table.insert(tiles, `{x},{y}`)
		end
	end
	return tiles
end

-- Each tile covered by a rack, mapped to that rack's anchor. Racks with invalid tiles are skipped.
function Config.TakenTiles(placements: { [string]: Placement }): { [string]: string }
	local taken = {}
	for anchor, contents in placements do
		if type(contents) == "table" then
			for _, tile in Config.RackTiles(contents.rack, anchor, contents.facing) or {} do
				taken[tile] = anchor
			end
		end
	end
	return taken
end

-- A rack slot's bay (1..RackBays; Config.BayCell says where each sits) and shelf (1 = top). Slots run down bay 1, then bay 2, ...
function Config.SlotBay(rack: Item, slot: number): (number, number)
	local tier = rack.tier :: number
	return (slot - 1) // tier + 1, (slot - 1) % tier + 1
end

-- Where a bay sits in a shelf's opening (width, height, depth; front at -Z): the opening is split into
-- RackBays cells as columns × layers × rows, whichever split makes cells closest to a flat rack unit, twice
-- as wide and deep as tall, the shape the server models are built in. So shallow shelves split side by side
-- and tall ones stack in layers. Ties go to the squarer footprint. Bays fill the bottom layer's front row
-- left to right, then the rows behind, then the layer above, so servers stack up from the shelf. Returns
-- the cell's size and its centre's offset from the opening's centre.
local UNIT_SHAPE = Vector3.new(2, 1, 2)
function Config.BayCell(opening: Vector3, bay: number): (Vector3, Vector3)
	local grid, best = Vector3.one, math.huge
	for columns = 1, Config.RackBays do
		for layers = 1, Config.RackBays do
			local rows = Config.RackBays / (columns * layers)
			if rows % 1 == 0 then
				local cell = opening / Vector3.new(columns, layers, rows)
				local shape = cell / cell.Y / UNIT_SHAPE -- (1, 1, 1) for a perfect rack unit
				-- squared, so one badly stretched side outweighs two slightly stretched ones
				local miss =math.log(shape.X) ^ 2 + math.log(shape.Z) ^ 2 + 1e-3 * math.abs(math.log(cell.X / cell.Z))
				if miss < best then
					grid, best = Vector3.new(columns, layers, rows), miss
				end
			end
		end
	end
	local cell = opening / grid
	local i = bay - 1
	local column, row, layer = i % grid.X, (i // grid.X) % grid.Z, i // (grid.X * grid.Z)
	return cell,
		Vector3.new(-opening.X / 2 + cell.X * (column + 0.5), -opening.Y / 2 + cell.Y * (layer + 0.5), -opening.Z / 2 + cell.Z * (row + 0.5))
end

-- True if the server can start at startSlot: a whole number, the server ends inside the rack and
-- inside one bay, and no server already in the rack covers any of its slots.
function Config.ServerFits(contents: RackPlacement, serverId: string, startSlot: number): boolean
	local rack = Config.ItemsById[contents.rack]
	local server = if type(serverId) == "string" then Config.ItemsById[serverId] else nil
	if not rack or not server or server.category ~= "Server" then
		return false
	end
	if type(startSlot) ~= "number" or startSlot % 1 ~= 0 or startSlot < 1 then
		return false
	end
	local last = startSlot + (server.slots :: number) - 1
	if last > (rack.slots :: number) or Config.SlotBay(rack, startSlot) ~= Config.SlotBay(rack, last) then
		return false
	end
	for key, id in contents.servers do
		local start = tonumber(key)
		local other = Config.ItemsById[id]
		if start and other and other.slots then
			local otherLast = start + other.slots - 1
			if start <= last and otherLast >= startSlot then
				return false
			end
		end
	end
	return true
end

-- The rack model's centre (relative to the plot centre; y measured up from the floor top) and size.
local RACK_SIZES = { ["1x1"] = Vector3.new(5, 9, 3), ["1x2"] = Vector3.new(5, 10, 15), ["2x2"] = Vector3.new(15, 12, 15) }
local RACK_SIZE_BY_ID = { rack_small = Vector3.new(5.25, 9, 3), rack_dense = Vector3.new(5.83, 10, 15.83) } -- racks whose mesh doesn't match their footprint's size
function Config.RackModel(rackId: string, anchorKey: string, facing: number?): (Vector3?, Vector3?)
	local tiles = Config.RackTiles(rackId, anchorKey, facing)
	if not tiles then
		return nil, nil
	end
	local size = Config.ItemsById[rackId].size :: { number }
	local modelSize = RACK_SIZE_BY_ID[rackId] or RACK_SIZES[`{size[1]}x{size[2]}`]
	if (facing or 0) % 2 == 1 then -- a quarter turn, square footprint or not: the model isn't square
		modelSize = Vector3.new(modelSize.Z, modelSize.Y, modelSize.X)
	end
	local sum = Vector3.zero
	for _, tile in tiles do
		sum += Config.TileOffset(tile) :: Vector3
	end
	return sum / #tiles + Vector3.new(0, modelSize.Y / 2, 0), modelSize
end

-- The trees a tile starts with: count, hits each and wood each, by its ring out from the centre tile.
function Config.TreesFor(key: string): (number, number, number)
	local x, y = Config.TileXY(key)
	local centre = (Config.GridSize + 1) / 2
	local ring = math.max(math.abs((x :: number) - centre), math.abs((y :: number) - centre))
	local rule = Config.TreeRings[math.clamp(ring, 1, #Config.TreeRings)]
	return rule.trees[((x :: number) + (y :: number)) % #rule.trees + 1], rule.hits, rule.wood
end

-- A cooler's cooling on a rack: full on a rack of its own tier or lower, half as much per tier above.
function Config.CoolerOutput(coolerId: string, rackId: string): number
	local cooler, rack = Config.ItemsById[coolerId], Config.ItemsById[rackId]
	if not cooler or cooler.category ~= "Cooling" then
		return 0
	end
	local gap = if rack and rack.tier then math.max(0, rack.tier - (cooler.tier :: number)) else 0
	return (cooler.coolingOutput :: number) * 0.5 ^ gap
end

export type CoolerSpot = { id: string, offset: Vector3, size: Vector3 }

-- Where each of a rack's coolers sits on its back, in the order given. Each keeps to its own place (mount):
-- floor (tanks, reactors): one row standing on the floor, side by side, never stacked;
-- top (fans, air conditioners): rows hung from the top edge down, the tallest (fans) highest;
-- middle (loops): rows halfway between the two.
-- offset is from the rack model's centre in its own frame (front -Z, back +Z) and size is the spot's box in that
-- frame. nil when one isn't a cooler or there's no room left for it.
function Config.CoolerLayout(rackId: string, coolers: { string }): { CoolerSpot }?
	local rack = Config.ItemsById[rackId]
	if not rack or rack.category ~= "Rack" then
		return nil
	end
	local footprint = rack.size :: { number }
	local rackSize = RACK_SIZE_BY_ID[rackId] or RACK_SIZES[`{footprint[1]}x{footprint[2]}`]
	local units: { Vector3 }, order: { number } = {}, {}
	for i, id in coolers do
		local cooler = Config.ItemsById[id]
		if not cooler or cooler.category ~= "Cooling" then
			return nil
		end
		units[i], order[i] = cooler.unit :: Vector3, i
	end
	table.sort(order, function(a, b)
		return if units[a].Y ~= units[b].Y then units[a].Y > units[b].Y else a < b
	end)
	local places: { [string]: { rows: { { items: { number }, width: number, height: number } }, height: number } } =
		{ floor = { rows = {}, height = 0 }, middle = { rows = {}, height = 0 }, top = { rows = {}, height = 0 } }
	for _, i in order do
		local u = units[i]
		local mount = Config.ItemsById[coolers[i]].mount :: string
		local place = places[mount]
		local row
		for _, candidate in place.rows do
			if candidate.width + u.X <= rackSize.X + 1e-6 then
				row = candidate
				break
			end
		end
		if not row then
			if mount == "floor" and #place.rows > 0 then
				return nil
			end
			row = { items = {}, width = 0, height = u.Y }
			table.insert(place.rows, row)
			place.height += u.Y
		end
		table.insert(row.items, i)
		row.width += u.X
	end
	local spare = rackSize.Y - places.floor.height - places.middle.height - places.top.height
	if spare < -1e-6 then
		return nil
	end
	local spots: { CoolerSpot } = {}
	local tops = { -- the top edge of each place, from the rack's centre
		floor = places.floor.height - rackSize.Y / 2,
		middle = rackSize.Y / 2 - places.top.height - spare / 2,
		top = rackSize.Y / 2,
	}
	for mount, place in places do
		local y = tops[mount]
		for _, row in place.rows do
			local x = -row.width / 2
			for _, i in row.items do
				local u = units[i]
				-- shorter ones in a row hang level with the top, or stand on the floor
				local centre = if mount == "floor" then y - row.height + u.Y / 2 else y - u.Y / 2
				spots[i] = { id = coolers[i], offset = Vector3.new(x + u.X / 2, centre, (rackSize.Z + u.Z) / 2), size = u }
				x += u.X
			end
			y -= row.height
		end
	end
	return spots
end

-- The coolers fitted to a rack placement (an empty list for none).
function Config.RackCoolers(contents: any): { string }
	return if type(contents.coolers) == "table" then contents.coolers else {}
end

-- How badly a rack overheats, from its efficiency: 0 when cool enough, 1 at MinEfficiency.
function Config.HeatLevel(efficiency: number): number
	return (1 - efficiency) / (1 - Config.MinEfficiency)
end

-- Income, power and heat from what is placed. Items in the inventory count for nothing.
-- Each rack's heat is checked against its own coolers (CoolerOutput, added up): a hot rack earns at
-- cooling / heat (never below MinEfficiency); a rack with servers and no cooler earns at MinEfficiency.
function Config.ComputeStats(placements: { [string]: Placement }): Stats
	local stats: Stats = { income = 0, rawIncome = 0, powerUsed = 0, powerCap = 0, heat = 0, cooling = 0, efficiency = 1, racks = {} }
	for anchor, contents in placements do
		if type(contents) == "string" then
			local item = Config.ItemsById[contents]
			if item then
				stats.powerCap += item.powerOutput or 0
			end
		else
			local rack = Config.ItemsById[contents.rack]
			local rackStats: RackStats = { heat = 0, cooling = 0, efficiency = 1 }
			for _, coolerId in Config.RackCoolers(contents) do
				rackStats.cooling += Config.CoolerOutput(coolerId, contents.rack)
			end
			local income = 0
			for _, serverId in contents.servers do
				local server = Config.ItemsById[serverId]
				if rack and server then
					local bonus = if server.tier == rack.tier then Config.MatchBonus else 1
					income += (server.income or 0) * bonus
					stats.powerUsed += server.powerDraw or 0
					rackStats.heat += server.heat or 0
				end
			end
			if rackStats.heat > rackStats.cooling then
				rackStats.efficiency = math.max(Config.MinEfficiency, rackStats.cooling / rackStats.heat)
			end
			stats.racks[anchor] = rackStats
			stats.heat += rackStats.heat
			stats.cooling += rackStats.cooling
			stats.rawIncome += income
			stats.income += income * rackStats.efficiency
		end
	end
	if stats.rawIncome > 0 then
		stats.efficiency = stats.income / stats.rawIncome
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
