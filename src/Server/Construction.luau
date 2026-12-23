--!strict
-- Construction: floors, walls and roofs (v0.5), as plain functions on a save, like Inventory.
-- Wall and roof pieces are ordinary items: data.items counts them, data.building says where they're placed,
-- and a piece that's owned but not placed is in the inventory. So taking a piece down never needs to
-- "give it back": it's back as soon as it's no longer placed.
-- Functions that can be refused return (ok, message); the message is shown to the player. Only storey "0" is used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Building = require(ReplicatedStorage.Building)
local Config = require(ReplicatedStorage.DataCenterConfig)

local Construction = {}

local STOREY = "0"

local function storeyOf(data: any): Building.Storey
	return data.building.storeys[STOREY]
end

local function wallHeight(wallId: string): number
	local item = Config.ItemsById[wallId]
	return if item and item.buildTier then Config.WallHeight[item.buildTier] else math.huge
end

local function tierName(tier: string): string
	return string.upper(string.sub(tier, 1, 1)) .. string.sub(tier, 2)
end

-- How many of a wall or roof item are placed, on every storey.
function Construction.placedPieces(data: any, id: string): number
	local count = 0
	if type(data.building) ~= "table" then
		return 0
	end
	for _, storey in data.building.storeys do
		for _, wall in storey.walls do
			if wall == id then
				count += 1
			end
		end
		for _, edge in storey.edges do
			if edge == id then
				count += 1
			end
		end
		for _, roof in storey.roofs do
			if roof.id == id then
				count += 1
			end
		end
	end
	return count
end

-- True if one more of id can be placed where `replacing` (the id now there, if any) comes out.
local function canPlace(data: any, id: string, replacing: string?): boolean
	local spare = (data.items[id] or 0) - Construction.placedPieces(data, id)
	return spare + (if replacing == id then 1 else 0) >= 1
end

-- A wall or roof item id of the given category, edge kind or not; nil for anything else.
local function piece(id: any, category: string, edgeKind: boolean?): Config.Item?
	local item = if type(id) == "string" then Config.ItemsById[id] else nil
	if not item or item.category ~= category then
		return nil
	end
	if category == "Roof" and (Config.RoofEdgeKinds[item.kind :: string] == true) ~= edgeKind then
		return nil
	end
	return item
end

-- Pays a price ({ wood = n } or { cash = n }), or says what's short.
local function pay(data: any, price: { wood: number?, cash: number? }): (boolean, string)
	if (price.wood or 0) > data.wood then
		return false, "Not enough wood"
	end
	if (price.cash or 0) > data.cash then
		return false, "Not enough cash"
	end
	data.wood -= price.wood or 0
	data.cash -= price.cash or 0
	return true, ""
end

local function floorCount(data: any): number
	local n = 0
	for _ in storeyOf(data).floors do
		n += 1
	end
	return n
end

-- Takes down every roof tile and edge piece nothing holds up. Returns how many went back to the inventory.
function Construction.dropUnheld(data: any): number
	local storey = storeyOf(data)
	local tiles, edges = Building.UnheldRoofs(storey, wallHeight)
	for _, tile in tiles do
		storey.roofs[tile] = nil
	end
	for _, edge in edges do
		storey.edges[edge] = nil
	end
	return #tiles + #edges
end

function Construction.floor(data: any, tile: string): (boolean, string)
	if type(tile) ~= "string" or not Config.TileXY(tile) or not data.clearedTiles[tile] then
		return false, "Clear the trees first"
	end
	local floors = storeyOf(data).floors
	if floors[tile] then
		return false, "Already floored"
	end
	local ok, message = pay(data, Config.FloorPrice[data.building.tier])
	if not ok then
		return false, message
	end
	floors[tile] = true
	return true, "Floor laid"
end

-- Refunds half the current tier's floor price, in wood at the Wood tier.
function Construction.removeFloor(data: any, tile: string): (boolean, string)
	local storey = storeyOf(data)
	if type(tile) ~= "string" or not storey.floors[tile] then
		return false, "No floor there"
	end
	if Config.TakenTiles(data.placements)[tile] then
		return false, "A rack is on it"
	end
	if storey.roofs[tile] then
		return false, "Pick up the roof first"
	end
	for _, edge in Building.TileEdges(tile) do
		if storey.walls[edge] or storey.edges[edge] then
			local a, b = Building.EdgeTiles(edge)
			local other = if a == tile then b else a
			if not (other and storey.floors[other]) then
				return false, "A wall stands on it"
			end
		end
	end
	storey.floors[tile] = nil
	local price = Config.FloorPrice[data.building.tier]
	data.wood += (price.wood or 0) * 0.5
	data.cash += (price.cash or 0) * 0.5
	return true, "Floor removed"
end

-- Moves every floor up a tier. On success the message is the new tier's banner text.
function Construction.upgradeFloors(data: any): (boolean, string)
	local next = Config.BuildingTiers[Config.TierIndex[data.building.tier] + 1]
	if not next then
		return false, "Already the top tier"
	end
	local need, have = Config.FloorsToUpgrade[next], floorCount(data)
	if have < need then
		return false, `Lay {need} floors to upgrade ({have}/{need})`
	end
	if data.cash < Config.UpgradePrice[next] then
		return false, "Not enough cash"
	end
	data.cash -= Config.UpgradePrice[next]
	data.building.tier = next
	return true, Config.TierBanner[next]
end

local function insideRack(data: any, edge: string): boolean
	for anchor, contents in data.placements do
		if type(contents) == "table" and table.find(Building.RackEdges(contents.rack, anchor, contents.facing or 0), edge) then
			return true
		end
	end
	return false
end

-- Places a wall on an edge with its front toward facing (none: out of the building), swapping out any wall there
-- (it goes back to the inventory).
function Construction.placeWall(data: any, edge: string, wallId: string, facing: number?): (boolean, string)
	local item = piece(wallId, "Wall")
	if not item then
		return false, "Unknown item"
	end
	local storey = storeyOf(data)
	if not canPlace(data, wallId, storey.walls[edge]) then
		return false, "None in inventory"
	end
	local a, b = Building.EdgeTiles(edge)
	if not a and not b then
		return false, "Doesn't fit there"
	end
	if not ((a and storey.floors[a]) or (b and storey.floors[b])) then
		return false, "Floor a tile beside it first"
	end
	if insideRack(data, edge) then
		return false, "A rack is in the way"
	end
	if facing and not Building.ValidWallFacing(edge, facing) then
		return false, "Bad facing"
	end
	storey.walls[edge] = wallId
	storey.wallFacings = storey.wallFacings or {}
	storey.wallFacings[edge] = facing
	Construction.dropUnheld(data) -- a taller wall can leave a roof with nothing under it
	return true, `Placed {item.name}`
end

-- Places a roof piece over a tile at a height, swapping out any piece there.
function Construction.placeRoof(data: any, tile: string, roofId: string, height: number, facing: number): (boolean, string)
	local item = piece(roofId, "Roof", false)
	if not item then
		return false, "Unknown item"
	end
	local storey = storeyOf(data)
	local old = if type(tile) == "string" then storey.roofs[tile] else nil
	if not canPlace(data, roofId, old and old.id) then
		return false, "None in inventory"
	end
	if type(tile) ~= "string" or not storey.floors[tile] then
		return false, "Floor this tile first"
	end
	if not Building.ValidRoofHeight(height) then
		return false, "Bad height"
	end
	if not Config.ValidFacing(facing) then
		return false, "Bad facing"
	end
	storey.roofs[tile] = { id = roofId, height = height, facing = facing }
	local unheld = Building.UnheldRoofs(storey, wallHeight)
	if table.find(unheld, tile) then
		storey.roofs[tile] = old
		return false, "Needs a wall to hold it up"
	end
	Construction.dropUnheld(data)
	return true, `Placed {item.name}`
end

-- Places a gable or eave on an edge beside a roof, swapping out any there.
function Construction.placeEdge(data: any, edge: string, roofId: string): (boolean, string)
	local item = piece(roofId, "Roof", true)
	if not item then
		return false, "Unknown item"
	end
	local storey = storeyOf(data)
	if not canPlace(data, roofId, storey.edges[edge]) then
		return false, "None in inventory"
	end
	local a, b = Building.EdgeTiles(edge)
	if not a and not b then
		return false, "Doesn't fit there"
	end
	if not ((a and storey.roofs[a]) or (b and storey.roofs[b])) then
		return false, "Needs a roof beside it"
	end
	storey.edges[edge] = roofId
	return true, `Placed {item.name}`
end

-- Moves a placed wall, roof tile or edge piece back to the inventory; anything it held up comes down too.
function Construction.pickUp(data: any, key: string, what: string): (boolean, string)
	local storey = storeyOf(data)
	local map: { [string]: any }? = if what == "wall" then storey.walls elseif what == "roof" then storey.roofs elseif what == "edge" then storey.edges else nil
	if not map or type(key) ~= "string" or map[key] == nil then
		return false, "Nothing there"
	end
	map[key] = nil
	if what == "wall" and storey.wallFacings then
		storey.wallFacings[key] = nil
	end
	Construction.dropUnheld(data)
	return true, "Moved to inventory"
end

-- The building's rules for a rack: tier 2+ racks stand on floors, the biggest need a floor tier, and no wall
-- may stand inside the footprint. Placing itself (cleared land, room) is Inventory.placeRack's.
function Construction.rackAllowed(data: any, rackId: string, anchor: string, facing: number): (boolean, string)
	if type(data.building) ~= "table" then
		return true, "" -- shortcut: fake saves in the pre-building self-checks have no building; real saves always do (Reconcile)
	end
	local item = Config.ItemsById[rackId]
	local storey = storeyOf(data)
	if (item.tier :: number) >= 2 then
		for _, tile in Config.RackTiles(rackId, anchor, facing) or {} do
			if not storey.floors[tile] then
				return false, "Floor these tiles first (Build → Floor)"
			end
		end
	end
	local need = Config.RackNeedsTier[item.tier :: number]
	if need and Config.TierIndex[data.building.tier] < Config.TierIndex[need] then
		return false, `Upgrade floors to {tierName(need)} first`
	end
	for _, edge in Building.RackEdges(rackId, anchor, facing) do
		if storey.walls[edge] then
			return false, "A wall is in the way"
		end
	end
	return true, ""
end

return Construction
