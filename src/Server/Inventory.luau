--!strict
-- Inventory: every change to what a player owns, as plain functions on a save table.
-- No players, parts or yields, so SelfChecks can run them on fake saves (review C1)
-- and a save can never capture half a change.
--
-- data.items counts what is owned; data.placements says what sits where.
-- Owned but not placed is the player's inventory. Functions that can be refused
-- return (ok, message); the message is shown to the player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig)
local Construction = require(script.Parent.Construction)

local Inventory = {}

-- Wall slots: generators along the back wall (p1..p12). Coolers are fitted to racks (contents.coolers).
local WALL_PREFIX: { [string]: string } = { Power = "p" }

-- The wall slot keys for a category, in order.
function Inventory.slotsFor(category: string): { string }
	local prefix = WALL_PREFIX[category]
	assert(prefix, `no wall slots for {category}`)
	local slots = {}
	for i = 1, Config.MaxPerSupportCategory do
		slots[i] = prefix .. i
	end
	return slots
end

-- Anchors of placed racks, in Config.TileKeys order.
function Inventory.rackAnchors(data: any): { string }
	local anchors = {}
	for _, key in Config.TileKeys do
		if type(data.placements[key]) == "table" then
			table.insert(anchors, key)
		end
	end
	return anchors
end

-- Clears a tile, so a rack can stand on it. False if it isn't a tile or is already clear.
function Inventory.clearTile(data: any, key: string): boolean
	if not Config.TileXY(key) or data.clearedTiles[key] then
		return false
	end
	data.clearedTiles[key] = true
	return true
end

-- Every filled slot, wall slots first, then rack anchors in grid order.
local function allSlots(data: any): { string }
	local slots = table.clone(Inventory.slotsFor("Power"))
	local racks = Inventory.rackAnchors(data)
	table.move(racks, 1, #racks, #slots + 1, slots)
	return slots
end

-- A rack's start slots, highest first (only whole-number keys).
local function startSlotsDescending(contents: any): { number }
	local starts = {}
	for key in contents.servers do
		local n = tonumber(key)
		if n then
			table.insert(starts, n)
		end
	end
	table.sort(starts, function(a, b)
		return a > b
	end)
	return starts
end

-- How many of an item are placed, counting racks, the servers and coolers on them, and building pieces.
function Inventory.placedCount(data: any, id: string): number
	local count = Construction.placedPieces(data, id)
	for _, contents in data.placements do
		if contents == id then
			count += 1
		elseif type(contents) == "table" then
			if contents.rack == id then
				count += 1
			end
			for _, coolerId in Config.RackCoolers(contents) do
				if coolerId == id then
					count += 1
				end
			end
			for _, serverId in contents.servers do
				if serverId == id then
					count += 1
				end
			end
		end
	end
	return count
end

-- Owned but not placed, per item id.
function Inventory.unplaced(data: any): { [string]: number }
	local result = {}
	for id, count in data.items do
		if Config.ItemsById[id] and type(count) == "number" then
			local spare = count - Inventory.placedCount(data, id)
			if spare > 0 then
				result[id] = spare
			end
		end
	end
	return result
end

-- Puts one generator in its lowest free wall slot. items is not changed.
local function placeFree(data: any, id: string): string?
	local item = Config.ItemsById[id]
	for _, slot in Inventory.slotsFor(item.category) do
		if data.placements[slot] == nil then
			data.placements[slot] = id
			return slot
		end
	end
	return nil
end

-- Adds one item: a generator goes in the lowest free wall slot (nil if none is free, and nothing
-- is added); anything else goes to the inventory.
function Inventory.addItem(data: any, id: string): string?
	local slot = if WALL_PREFIX[Config.ItemsById[id].category] then placeFree(data, id) else "inventory"
	if slot then
		data.items[id] = (data.items[id] or 0) + 1
	end
	return slot
end

-- Removes one placed rack or generator from the last slot holding it.
-- A rack's servers stay counted in items, so they move to the inventory.
function Inventory.removeItem(data: any, id: string): boolean
	local slots = allSlots(data)
	for i = #slots, 1, -1 do
		local contents = data.placements[slots[i]]
		if contents == id or (type(contents) == "table" and contents.rack == id) then
			data.placements[slots[i]] = nil
			data.items[id] -= 1
			return true
		end
	end
	return false
end

-- Places a rack from the inventory with its anchor (lowest x, lowest y) on anchorKey, its front facing
-- `facing` (Config.ValidFacing).
function Inventory.placeRack(data: any, rackId: string, anchorKey: string, facing: number): (boolean, string)
	local item = if type(rackId) == "string" then Config.ItemsById[rackId] else nil
	if not item or item.category ~= "Rack" then
		return false, "Unknown item"
	end
	if not Config.ValidFacing(facing) then
		return false, "Doesn't fit there"
	end
	if (Inventory.unplaced(data)[rackId] or 0) < 1 then
		return false, "None in inventory"
	end
	local tiles = Config.RackTiles(rackId, anchorKey, facing)
	if not tiles then
		return false, "Doesn't fit there"
	end
	for _, tile in tiles do
		if not data.clearedTiles[tile] then
			return false, "Clear the trees first"
		end
	end
	local taken = Config.TakenTiles(data.placements)
	for _, tile in tiles do
		if taken[tile] or data.placements[tile] ~= nil then
			return false, "Something's already there"
		end
	end
	local allowed, why = Construction.rackAllowed(data, rackId, anchorKey, facing)
	if not allowed then
		return false, why
	end
	data.placements[anchorKey] = { rack = rackId, facing = facing, servers = {} }
	return true, `Placed {item.name}`
end

-- Moves the rack anchored at anchorKey, and its servers, back to the inventory.
function Inventory.pickUpRack(data: any, anchorKey: string): (boolean, string)
	if type(anchorKey) ~= "string" or type(data.placements[anchorKey]) ~= "table" then
		return false, "No rack there"
	end
	data.placements[anchorKey] = nil
	return true, "Moved to inventory"
end

-- Fits a cooler from the inventory to the back of the rack at anchorKey.
function Inventory.fitCooler(data: any, coolerId: string, anchorKey: string): (boolean, string)
	local item = if type(coolerId) == "string" then Config.ItemsById[coolerId] else nil
	if not item or item.category ~= "Cooling" then
		return false, "Unknown item"
	end
	if (Inventory.unplaced(data)[coolerId] or 0) < 1 then
		return false, "None in inventory"
	end
	local contents = if type(anchorKey) == "string" then data.placements[anchorKey] else nil
	if type(contents) ~= "table" then
		return false, "No rack there"
	end
	local coolers = table.clone(Config.RackCoolers(contents))
	table.insert(coolers, coolerId)
	if not Config.CoolerLayout(contents.rack, coolers) then
		return false, "No room on this rack"
	end
	contents.coolers = coolers
	return true, `Fitted {item.name}`
end

-- Moves the index-th cooler on the rack at anchorKey back to the inventory; the rest close up.
function Inventory.removeCooler(data: any, anchorKey: string, index: number): (boolean, string)
	local contents = if type(anchorKey) == "string" then data.placements[anchorKey] else nil
	local coolers = if type(contents) == "table" then Config.RackCoolers(contents) else {}
	if type(index) ~= "number" or coolers[index] == nil then
		return false, "No cooler there"
	end
	table.remove(coolers, index)
	return true, "Moved to inventory"
end

-- Moves a server from the inventory into the rack at anchorKey, filling slots from startSlot.
function Inventory.placeServer(data: any, id: string, anchorKey: string, startSlot: number): (boolean, string)
	local item = if type(id) == "string" then Config.ItemsById[id] else nil
	if not item or item.category ~= "Server" then
		return false, "Unknown item"
	end
	if (Inventory.unplaced(data)[id] or 0) < 1 then
		return false, "None in inventory"
	end
	local contents = if type(anchorKey) == "string" then data.placements[anchorKey] else nil
	if type(contents) ~= "table" then
		return false, "No rack there"
	end
	if not Config.ServerFits(contents, id, startSlot) then
		return false, "Doesn't fit there"
	end
	if Config.PowerAndHeat then
		local stats = Config.ComputeStats(data.placements)
		if stats.powerCap - stats.powerUsed < (item.powerDraw or 0) then
			return false, "Not enough power"
		end
	end
	contents.servers[tostring(startSlot)] = id
	return true, `Placed {item.name}`
end

-- Moves the server starting at startSlot of the rack at anchorKey back to the inventory.
function Inventory.unplaceServer(data: any, anchorKey: string, startSlot: number): (boolean, string)
	local contents = if type(anchorKey) == "string" then data.placements[anchorKey] else nil
	local key = if type(startSlot) == "number" then tostring(startSlot) else nil
	if type(contents) ~= "table" or not key or contents.servers[key] == nil then
		return false, "No server there"
	end
	contents.servers[key] = nil
	return true, "Moved to inventory"
end

-- Removes one owned server: from the inventory if there is one, otherwise from the last
-- rack in grid order holding it, at its highest start slot.
function Inventory.removeServer(data: any, id: string): boolean
	if (data.items[id] or 0) < 1 then
		return false
	end
	if (Inventory.unplaced(data)[id] or 0) < 1 then
		local racks = Inventory.rackAnchors(data)
		local taken = false
		for i = #racks, 1, -1 do
			local contents = data.placements[racks[i]]
			for _, start in startSlotsDescending(contents) do
				if contents.servers[tostring(start)] == id then
					contents.servers[tostring(start)] = nil
					taken = true
					break
				end
			end
			if taken then
				break
			end
		end
		if not taken then
			return false
		end
	end
	data.items[id] -= 1
	return true
end

-- How many items of a category are owned, placed or not.
function Inventory.categoryCount(data: any, category: string): number
	local count = 0
	for id, n in data.items do
		local item = Config.ItemsById[id]
		if item and item.category == category and type(n) == "number" then
			count += n
		end
	end
	return count
end

-- Buys one item. Generators go on the wall; everything else goes to the inventory.
function Inventory.buy(data: any, id: string): (boolean, string)
	local item = Config.ItemsById[id]
	if not item or not Config.ShopCategories[item.category] then
		return false, "Unknown item"
	end
	if item.category == "Tool" and Config.ItemsById[data.tool].cost >= item.cost then
		return false, "You already have this axe or a better one"
	end
	local building = item.category == "Wall" or item.category == "Roof"
	if building and Config.TierIndex[item.buildTier :: string] > Config.TierIndex[data.building.tier] then
		return false, "Upgrade floors first"
	end
	if data.cash < item.cost then
		return false, "Not enough cash"
	end
	if item.woodCost and item.woodCost > data.wood then
		return false, "Not enough wood"
	end
	if WALL_PREFIX[item.category] and Inventory.categoryCount(data, item.category) >= Config.MaxPerSupportCategory then
		return false, "Limit reached"
	end
	if item.category == "Tool" then
		data.tool = id
	else
		data.items[id] = (data.items[id] or 0) + 1
		if WALL_PREFIX[item.category] then
			placeFree(data, id) -- the limit keeps a wall slot free; if not, it waits in the inventory
		end
	end
	data.cash -= item.cost
	if item.woodCost then
		data.wood -= item.woodCost
	end
	return true, `Bought {item.name}`
end

-- The tools a player has: every tool up to their best one (data.tool), cheapest first, so they can switch
-- between them. Buying a better tool never takes the older ones away.
function Inventory.ownedTools(data: any): { string }
	local best = Config.ItemsById[data.tool]
	local owned = {}
	for _, item in Config.Items do
		if item.category == "Tool" and best and item.cost <= best.cost then
			table.insert(owned, item)
		end
	end
	table.sort(owned, function(a, b)
		return a.cost < b.cost
	end)
	local ids = {}
	for _, item in owned do
		table.insert(ids, item.id)
	end
	return ids
end

function Inventory.ownsTool(data: any, id: string): boolean
	return table.find(Inventory.ownedTools(data), id) ~= nil
end

-- Sells one item for Config.SellRefund of its price. An unplaced rack goes first; selling a placed
-- one picks up the last in grid order and moves its servers to the inventory.
function Inventory.sell(data: any, id: string): (boolean, string)
	local item = Config.ItemsById[id]
	if not item or not Config.ShopCategories[item.category] then
		return false, "Unknown item"
	end
	if item.category == "Tool" then
		return false, "Axes can't be sold"
	end
	if (data.items[id] or 0) < 1 then
		return false, "None owned"
	end
	if Config.PowerAndHeat and item.category == "Power" and not Inventory.unplaced(data)[id] then
		local stats = Config.ComputeStats(data.placements)
		if stats.powerCap - (item.powerOutput or 0) < stats.powerUsed then
			return false, "Servers need this power"
		end
	end
	local removed
	if item.category == "Wall" or item.category == "Roof" then
		if not Inventory.unplaced(data)[id] then
			return false, "Pick it up first" -- never take a placed piece down by selling it
		end
		data.items[id] -= 1
		removed = true
	elseif item.category == "Server" then
		removed = Inventory.removeServer(data, id)
	elseif (item.category == "Rack" or item.category == "Cooling") and Inventory.unplaced(data)[id] then
		data.items[id] -= 1
		removed = true
	elseif item.category == "Cooling" then
		local racks = Inventory.rackAnchors(data)
		for i = #racks, 1, -1 do
			local coolers = Config.RackCoolers(data.placements[racks[i]])
			for j = #coolers, 1, -1 do
				if not removed and coolers[j] == id then
					table.remove(coolers, j)
					data.items[id] -= 1
					removed = true
				end
			end
		end
	else
		removed = Inventory.removeItem(data, id)
	end
	if not removed then
		return false, "None owned"
	end
	data.cash += item.cost * Config.SellRefund
	if item.woodCost then
		data.wood += item.woodCost * Config.SellRefund
	end
	return true, `Sold {item.name}`
end

-- Sells all held wood at Config.WoodValue each. The range check is the caller's.
function Inventory.sellWood(data: any): (boolean, string)
	if data.wood <= 0 then
		return false, "No wood to sell"
	end
	local amount = data.wood * Config.WoodValue
	data.wood = 0
	data.cash += amount
	return true, `Sold wood for ${amount}`
end

-- Gives a brand-new player their starting cash and items. Called once per player (review C9).
function Inventory.setupNewPlayer(data: any)
	data.cash = Config.StartingCash
	for id, count in Config.StartingItems do
		for _ = 1, count do
			Inventory.addItem(data, id)
		end
	end
end

local function describe(contents: any): string
	return if type(contents) == "table" then tostring(contents.rack) else tostring(contents)
end

-- Makes placements agree with item counts; counts win. Returns one line per fix, for logging.
-- Never deletes an owned item: anything it can't keep placed goes back to the inventory.
-- Racks and servers are never placed by repair.
function Inventory.repair(data: any): { string }
	local fixes = {}
	-- 0. Forest fields: the starting clearing is always open, and the axe must be a real tool
	for _, key in Config.StartingTiles do
		if not data.clearedTiles[key] then
			data.clearedTiles[key] = true
			table.insert(fixes, `opened starting tile {key}`)
		end
	end
	for key in data.clearedTiles do
		if not Config.TileXY(key) then
			data.clearedTiles[key] = nil
			table.insert(fixes, `removed unknown tile {tostring(key)}`)
		end
	end
	local tool = Config.ItemsById[data.tool]
	if not tool or tool.category ~= "Tool" then
		table.insert(fixes, `replaced tool {tostring(data.tool)}`)
		data.tool = Config.StartingTool
	end
	local wallCategory: { [string]: string } = {}
	for category in WALL_PREFIX do
		for _, slot in Inventory.slotsFor(category) do
			wallCategory[slot] = category
		end
	end

	-- 1. Wall slots keep their own kind of item; anything else that isn't a tile goes
	for slot, contents in data.placements do
		local category = wallCategory[slot]
		local valid
		if category then
			local item = if type(contents) == "string" then Config.ItemsById[contents] else nil
			valid = item ~= nil and item.category == category
		else
			valid = type(slot) == "string" and Config.TileXY(slot) ~= nil and type(contents) == "table"
		end
		if not valid then
			data.placements[slot] = nil
			table.insert(fixes, `removed {describe(contents)} from {tostring(slot)}`)
		end
	end
	-- 1. Racks, in grid order: on cleared tiles of the grid, not overlapping an earlier rack
	local taken: { [string]: boolean } = {}
	for _, anchor in Config.TileKeys do
		local contents = data.placements[anchor]
		if contents == nil then
			continue
		end
		local rack = if type(contents.rack) == "string" then Config.ItemsById[contents.rack] else nil
		if not Config.ValidFacing(contents.facing) then
			contents.facing = if contents.turned == true then 1 else 0 -- racks saved before facing could only turn once
		end
		contents.turned = nil
		local tiles = if rack and rack.category == "Rack" then Config.RackTiles(contents.rack, anchor, contents.facing) else nil
		local fits = tiles ~= nil
		for _, tile in tiles or {} do
			if not data.clearedTiles[tile] or taken[tile] then
				fits = false
			end
		end
		if not fits then
			data.placements[anchor] = nil
			table.insert(fixes, `removed {describe(contents)} from {anchor}`)
			continue
		end
		for _, tile in tiles :: { string } do
			taken[tile] = true
		end
		-- Servers in a kept rack, by start slot: string keys of whole numbers that fit beside the ones kept
		local servers = if type(contents.servers) == "table" then contents.servers else {}
		local keys = {}
		for key in servers do
			table.insert(keys, key)
		end
		table.sort(keys, function(a, b)
			return (tonumber(a) or math.huge) < (tonumber(b) or math.huge)
		end)
		local kept = { rack = contents.rack, servers = {} }
		for _, key in keys do
			local id = servers[key]
			local start = if type(key) == "string" then tonumber(key) else nil
			local server = if type(id) == "string" then Config.ItemsById[id] else nil
			if start and tostring(start) == key and server and server.category == "Server" and Config.ServerFits(kept :: any, id, start) then
				kept.servers[key] = id
			else
				table.insert(fixes, `removed {tostring(id)} from rack {anchor}`)
			end
		end
		contents.servers = kept.servers
		-- coolers: an old single cooler becomes a list; keep coolers while each still has a spot
		local listed = if type(contents.coolers) == "table" then contents.coolers else {}
		if contents.cooler ~= nil then
			listed = { contents.cooler }
			contents.cooler = nil
		end
		if not Config.CoolerLayout(contents.rack, listed) then -- something has to come off: keep the strongest
			local function tier(id: any): number
				local item = if type(id) == "string" then Config.ItemsById[id] else nil
				return item and item.tier or 0
			end
			listed = table.clone(listed)
			table.sort(listed, function(a, b)
				return tier(a) > tier(b)
			end)
		end
		local coolers = {}
		for _, id in listed do
			local candidate = table.clone(coolers)
			table.insert(candidate, id)
			if type(id) == "string" and Config.CoolerLayout(contents.rack, candidate) then
				coolers = candidate
			else
				table.insert(fixes, `removed cooler {tostring(id)} from rack {anchor}`)
			end
		end
		contents.coolers = coolers
	end

	-- 2. More placed than owned: take out from the last slot down
	local slots = allSlots(data)
	local placedIds: { [string]: boolean } = {}
	for _, contents in data.placements do
		if type(contents) == "table" then
			placedIds[contents.rack] = true
			for _, coolerId in Config.RackCoolers(contents) do
				placedIds[coolerId] = true
			end
			for _, serverId in contents.servers do
				placedIds[serverId] = true
			end
		else
			placedIds[contents] = true
		end
	end
	for id in placedIds do
		local extra = Inventory.placedCount(data, id) - (data.items[id] or 0)
		for i = #slots, 1, -1 do
			if extra <= 0 then
				break
			end
			local contents = data.placements[slots[i]]
			if contents == id or (type(contents) == "table" and contents.rack == id) then
				data.placements[slots[i]] = nil
				extra -= 1
				table.insert(fixes, `removed extra {id} from {slots[i]}`)
			elseif type(contents) == "table" then
				local coolers = Config.RackCoolers(contents)
				for j = #coolers, 1, -1 do
					if extra > 0 and coolers[j] == id then
						table.remove(coolers, j)
						extra -= 1
						table.insert(fixes, `removed extra {id} from rack {slots[i]}`)
					end
				end
				for _, start in startSlotsDescending(contents) do
					if extra > 0 and contents.servers[tostring(start)] == id then
						contents.servers[tostring(start)] = nil
						extra -= 1
						table.insert(fixes, `removed extra {id} from rack {slots[i]}`)
					end
				end
			end
		end
	end

	-- 3. Generators owned but not placed: fill free wall slots; with none free they stay in the inventory
	for id, spare in Inventory.unplaced(data) do
		if WALL_PREFIX[Config.ItemsById[id].category] then
			for _ = 1, spare do
				local slot = placeFree(data, id)
				if not slot then
					break
				end
				table.insert(fixes, `placed {id} in {slot}`)
			end
		end
	end
	-- 4. Building pieces placed more than owned (or not pieces at all) come down; then whatever they held up
	if type(data.building) == "table" then
		for _, storey in data.building.storeys do
			for _, kind in { "walls", "edges", "roofs" } do
				local pieces = storey[kind]
				local keys = {}
				for key in pieces do
					table.insert(keys, key)
				end
				table.sort(keys)
				for i = #keys, 1, -1 do
					local entry = pieces[keys[i]]
					local id = if kind == "roofs" then (if type(entry) == "table" then entry.id else nil) else entry
					local item = if type(id) == "string" then Config.ItemsById[id] else nil
					local valid = item ~= nil and (item.category == "Wall") == (kind == "walls")
						and (item.category == "Wall" or (Config.RoofEdgeKinds[item.kind :: string] == true) == (kind == "edges"))
						and (kind ~= "roofs" or (type(entry.height) == "number" and Config.ValidFacing(entry.facing)))
					if not valid or Inventory.placedCount(data, id) > (data.items[id] or 0) then
						pieces[keys[i]] = nil
						table.insert(fixes, `removed {tostring(id)} from {kind} {keys[i]}`)
					end
				end
			end
		end
		if data.building.storeys["0"] then
			local dropped = Construction.dropUnheld(data)
			if dropped > 0 then
				table.insert(fixes, `took down {dropped} roof pieces nothing held up`)
			end
		end
	end
	-- 5. Servers drawing more power than is made: take them out, last rack first, highest start slot first
	if Config.PowerAndHeat then
		local stats = Config.ComputeStats(data.placements)
		local racks = Inventory.rackAnchors(data)
		for i = #racks, 1, -1 do
			local contents = data.placements[racks[i]]
			for _, start in startSlotsDescending(contents) do
				if stats.powerUsed <= stats.powerCap then
					break
				end
				local id = contents.servers[tostring(start)]
				contents.servers[tostring(start)] = nil
				stats.powerUsed -= Config.ItemsById[id].powerDraw or 0
				table.insert(fixes, `took {id} out of {racks[i]}: not enough power`)
			end
		end
	end
	return fixes
end

return Inventory
