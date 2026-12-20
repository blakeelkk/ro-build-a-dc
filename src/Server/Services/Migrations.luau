--!strict
-- Save upgrade steps, run in order by DataService when a save is older than Config.SaveVersion.
--
-- RULE: a step that has shipped is never edited. To fix one, add a new step.
-- Each step turns a save into version `to`: { to = 2, run = function(data) ... end }.
export type Step = { to: number, run: (data: any) -> () }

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

local steps: { Step } = {
	{ to = 2, run = shiftTileKeys }, -- plots grew from 11 x 11 to 15 x 15 tiles (river valley map)
}

return steps
