--!strict
-- Save upgrade steps, run in order by DataService when a save is older than Config.SaveVersion.
--
-- RULE: a step that has shipped is never edited. To fix one, add a new step.
-- Each step turns a save into version `to`: { to = 2, run = function(data) ... end }.
export type Step = { to: number, run: (data: any) -> () }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.DataCenterConfig)

-- Tile keys move two tiles in on each axis, so an 11 x 11 base keeps its place in the middle of the 15 x 15 grid.
local function shiftTileKeys(data: any)
	local function shifted(tiles: { [string]: any }): { [string]: any }
		local moved = {}
		for key, value in tiles do
			local x, y = string.match(key, "^(%d+),(%d+)$")
			moved[if x and y then `{tonumber(x) :: number + 2},{tonumber(y) :: number + 2}` else key] = value -- wall slots (p1, c1) stay
		end
		return moved
	end
	data.clearedTiles = shifted(data.clearedTiles or {})
	data.placements = shifted(data.placements or {})
end

-- An empty building, as in DataService's template (kept here too: a shipped step must not change with it).
local function newBuilding(): any
	return { tier = "wood", storeys = { ["0"] = { floors = {}, walls = {}, edges = {}, roofs = {} } } }
end

-- Racks of tier 2 and up now need a floor, and the big ones a floor tier: floor every tile under a placed rack,
-- and start the tier at the highest one any owned rack needs, so no rack an old player has stops working.
-- Runs before Reconcile, so it makes the building itself.
local function floorUnderRacks(data: any)
	data.building = if type(data.building) == "table" then data.building else newBuilding()
	local floors = data.building.storeys["0"].floors
	for tile in Config.TakenTiles(data.placements or {}) do
		floors[tile] = true
	end
	local best = 1
	for id, count in data.items or {} do
		local item = Config.ItemsById[id]
		local need = if item and item.category == "Rack" and type(count) == "number" and count > 0 then Config.RackNeedsTier[item.tier :: number] else nil
		if need then
			best = math.max(best, Config.TierIndex[need])
		end
	end
	data.building.tier = Config.BuildingTiers[best]
end

local steps: { Step } = {
	{ to = 2, run = shiftTileKeys }, -- plots grew from 11 x 11 to 15 x 15 tiles (river valley map)
	{ to = 3, run = floorUnderRacks }, -- v0.5 building: floors under racks, tier from racks
}

return steps
