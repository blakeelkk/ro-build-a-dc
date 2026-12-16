--!strict
-- Inventory: every change to what a player owns, as plain functions on a save table.
-- No players, parts or yields, so SelfChecks can run them on fake saves (review C1)
-- and a save can never capture half a change.
--
-- data.items counts what is owned; data.placements says what sits where.
-- Owned but not placed is the player's inventory.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig)

local Inventory = {}

-- Wall slots: generators along the back wall (p1..p12), cooling along the front (c1..c12).
-- Rack slots arrive in v0.1.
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
		local spare = count - Inventory.placedCount(data, id)
		if spare > 0 then
			result[id] = spare
		end
	end
	return result
end

-- Puts one wall item in its category's lowest free slot. Returns the slot, or nil if none is free.
local function placeOnWall(data: any, id: string): string?
	local item = Config.ItemsById[id]
	for _, slot in Inventory.slotsFor(item.category) do
		if data.placements[slot] == nil then
			data.placements[slot] = id
			return slot
		end
	end
	return nil
end

-- Gives a brand-new player their starting cash and items. Called once per player (review C9).
function Inventory.setupNewPlayer(data: any)
	data.cash = Config.StartingCash
	for id, count in Config.StartingItems do
		data.items[id] = (data.items[id] or 0) + count
		for _ = 1, count do
			placeOnWall(data, id)
		end
	end
end

-- Makes wall placements agree with item counts; counts win. Returns one line per fix, for logging.
function Inventory.repair(data: any): { string }
	local fixes = {}
	for category in WALL_PREFIX do
		local slots = Inventory.slotsFor(category)
		-- Unknown ids, or items in another category's slot
		for _, slot in slots do
			local id = data.placements[slot]
			if id ~= nil then
				local item = if type(id) == "string" then Config.ItemsById[id] else nil
				if not item or item.category ~= category then
					data.placements[slot] = nil
					table.insert(fixes, `removed {tostring(id)} from {slot}`)
				end
			end
		end
		-- More placed than owned: clear from the highest slot down
		for i = #slots, 1, -1 do
			local id = data.placements[slots[i]]
			if id ~= nil and Inventory.placedCount(data, id) > (data.items[id] or 0) then
				data.placements[slots[i]] = nil
				table.insert(fixes, `removed extra {id} from {slots[i]}`)
			end
		end
	end
	-- Owned but not placed: fill free slots; with none free it stays in the inventory
	for id, spare in Inventory.unplaced(data) do
		local item = Config.ItemsById[id]
		if item and WALL_PREFIX[item.category] then
			for _ = 1, spare do
				local slot = placeOnWall(data, id)
				if not slot then
					break
				end
				table.insert(fixes, `placed {id} in {slot}`)
			end
		end
	end
	return fixes
end

return Inventory
