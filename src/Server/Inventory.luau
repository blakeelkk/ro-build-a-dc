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

local Inventory = {}

-- Wall slots: generators along the back wall (p1..p12), cooling along the front (c1..c12).
local WALL_PREFIX: { [string]: string } = { Power = "p", Cooling = "c" }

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

-- The rack slot keys the player has, lowest first: one per cleared tile ("x,y").
function Inventory.rackSlots(data: any): { string }
	local slots = {}
	for _, key in Config.TileKeys do
		if data.clearedTiles[key] then
			table.insert(slots, key)
		end
	end
	return slots
end

-- Clears a tile, opening its rack slot. False if it isn't a tile or is already clear.
function Inventory.clearTile(data: any, key: string): boolean
	if not Config.TileXY(key) or data.clearedTiles[key] then
		return false
	end
	data.clearedTiles[key] = true
	return true
end

-- Every slot the player has, wall slots first, each list lowest first.
local function allSlots(data: any): { string }
	local slots = table.clone(Inventory.slotsFor("Power"))
	table.move(Inventory.slotsFor("Cooling"), 1, Config.MaxPerSupportCategory, #slots + 1, slots)
	local racks = Inventory.rackSlots(data)
	table.move(racks, 1, #racks, #slots + 1, slots)
	return slots
end

-- How many of an item are placed, counting racks and the servers inside them.
function Inventory.placedCount(data: any, id: string): number
	local count = 0
	for _, contents in data.placements do
		if contents == id then
			count += 1
		elseif type(contents) == "table" then
			if contents.rack == id then
				count += 1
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

-- Puts one rack, generator or cooling unit in its lowest free slot. items is not changed.
local function placeFree(data: any, id: string): string?
	local item = Config.ItemsById[id]
	local isRack = item.category == "Rack"
	for _, slot in if isRack then Inventory.rackSlots(data) else Inventory.slotsFor(item.category) do
		if data.placements[slot] == nil then
			data.placements[slot] = if isRack then { rack = id, servers = {} } else id
			return slot
		end
	end
	return nil
end

-- Adds one rack, generator or cooling unit, placed in the lowest free slot. Nil if none is free.
function Inventory.addItem(data: any, id: string): string?
	local slot = placeFree(data, id)
	if slot then
		data.items[id] = (data.items[id] or 0) + 1
	end
	return slot
end

-- Removes one rack, generator or cooling unit from the highest slot holding it.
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

-- Moves a server from the inventory into the rack at slot.
function Inventory.placeServer(data: any, id: string, slot: string): (boolean, string)
	local item = Config.ItemsById[id]
	if not item or item.category ~= "Server" then
		return false, "Unknown item"
	end
	if (Inventory.unplaced(data)[id] or 0) < 1 then
		return false, "None in inventory"
	end
	local contents = data.placements[slot]
	if type(contents) ~= "table" then
		return false, "No rack there"
	end
	if #contents.servers >= Config.ItemsById[contents.rack].spaces then
		return false, "Rack is full"
	end
	if Config.PowerAndHeat then
		local stats = Config.ComputeStats(data.placements)
		if stats.powerCap - stats.powerUsed < (item.powerDraw or 0) then
			return false, "Not enough power"
		end
	end
	table.insert(contents.servers, id)
	return true, `Placed {Config.ItemsById[id].name}`
end

-- Moves the server at space index of the rack at slot back to the inventory.
function Inventory.unplaceServer(data: any, slot: string, index: number): (boolean, string)
	local contents = data.placements[slot]
	if type(contents) ~= "table" or contents.servers[index] == nil then
		return false, "No server there"
	end
	table.remove(contents.servers, index)
	return true, "Moved to inventory"
end

-- Removes one owned server: from the inventory if there is one, otherwise the last
-- copy in the highest-numbered rack holding it.
function Inventory.removeServer(data: any, id: string): boolean
	if (data.items[id] or 0) < 1 then
		return false
	end
	if (Inventory.unplaced(data)[id] or 0) < 1 then
		local racks = Inventory.rackSlots(data)
		local taken = false
		for i = #racks, 1, -1 do
			local contents = data.placements[racks[i]]
			local index = if type(contents) == "table" then table.find(contents.servers, id) else nil
			if index then
				for j = #contents.servers, index, -1 do -- the last copy in this rack
					if contents.servers[j] == id then
						table.remove(contents.servers, j)
						break
					end
				end
				taken = true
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

-- Buys one item. Servers go to the inventory; everything else is placed in a free slot.
function Inventory.buy(data: any, id: string): (boolean, string)
	local item = Config.ItemsById[id]
	if not item or not Config.ShopCategories[item.category] then
		return false, "Unknown item"
	end
	if item.category == "Tool" and Config.ItemsById[data.tool].cost >= item.cost then
		return false, "You already have this axe or a better one"
	end
	if data.cash < item.cost then
		return false, "Not enough cash"
	end
	if WALL_PREFIX[item.category] and Inventory.categoryCount(data, item.category) >= Config.MaxPerSupportCategory then
		return false, "Limit reached"
	end
	if item.category == "Tool" then
		data.tool = id
	elseif item.category == "Server" then
		data.items[id] = (data.items[id] or 0) + 1
	elseif not Inventory.addItem(data, id) then
		return false, "No free slot"
	end
	data.cash -= item.cost
	return true, `Bought {item.name}`
end

-- Sells one item for Config.SellRefund of its price. Selling a rack moves its servers to the inventory.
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
	local removed = if item.category == "Server" then Inventory.removeServer(data, id) else Inventory.removeItem(data, id)
	if not removed then
		return false, "None owned"
	end
	data.cash += item.cost * Config.SellRefund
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
-- Servers are never placed by repair: a server with no space stays in the inventory.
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
	local slotCategory: { [string]: string } = {}
	for category in WALL_PREFIX do
		for _, slot in Inventory.slotsFor(category) do
			slotCategory[slot] = category
		end
	end
	for _, slot in Inventory.rackSlots(data) do
		slotCategory[slot] = "Rack"
	end

	-- 1. Slots the player doesn't have, unknown ids, and items in the wrong kind of slot
	for slot, contents in data.placements do
		local category = slotCategory[slot]
		local valid = false
		if category == "Rack" and type(contents) == "table" and type(contents.servers) == "table" then
			local rack = if type(contents.rack) == "string" then Config.ItemsById[contents.rack] else nil
			valid = rack ~= nil and rack.category == "Rack"
			if rack and valid then
				local kept = {}
				for _, serverId in contents.servers do
					local server = if type(serverId) == "string" then Config.ItemsById[serverId] else nil
					if server and server.category == "Server" and #kept < (rack.spaces :: number) then
						table.insert(kept, serverId)
					else
						table.insert(fixes, `removed {tostring(serverId)} from rack {slot}`)
					end
				end
				contents.servers = kept
			end
		elseif category and type(contents) == "string" then
			local item = Config.ItemsById[contents]
			valid = item ~= nil and item.category == category
		end
		if not valid then
			data.placements[slot] = nil
			table.insert(fixes, `removed {describe(contents)} from {slot}`)
		end
	end

	-- 2. More placed than owned: take out from the highest slot down
	local slots = allSlots(data)
	local placedIds: { [string]: boolean } = {}
	for _, contents in data.placements do
		if type(contents) == "table" then
			placedIds[contents.rack] = true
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
				for j = #contents.servers, 1, -1 do
					if extra > 0 and contents.servers[j] == id then
						table.remove(contents.servers, j)
						extra -= 1
						table.insert(fixes, `removed extra {id} from rack {slots[i]}`)
					end
				end
			end
		end
	end

	-- 3. Racks, generators and cooling owned but not placed: fill free slots; with none free they stay in the inventory
	for id, spare in Inventory.unplaced(data) do
		if Config.ItemsById[id].category ~= "Server" then
			for _ = 1, spare do
				local slot = placeFree(data, id)
				if not slot then
					break
				end
				table.insert(fixes, `placed {id} in {slot}`)
			end
		end
	end
	-- 4. Servers drawing more power than is made: take them out, highest rack first, into the inventory
	if Config.PowerAndHeat then
		local stats = Config.ComputeStats(data.placements)
		local racks = Inventory.rackSlots(data)
		for i = #racks, 1, -1 do
			local contents = data.placements[racks[i]]
			while stats.powerUsed > stats.powerCap and type(contents) == "table" and #contents.servers > 0 do
				local id = table.remove(contents.servers)
				stats.powerUsed -= Config.ItemsById[id].powerDraw or 0
				table.insert(fixes, `took {id} out of {racks[i]}: not enough power`)
			end
		end
	end
	return fixes
end

return Inventory
