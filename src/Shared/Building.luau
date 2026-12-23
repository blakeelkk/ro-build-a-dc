--!strict
-- Building: the geometry of floors, walls and roofs, shared by the server rules (Construction) and the
-- client preview. No state: every function takes what it needs.
--
-- Tiles are "x,y" (Config.TileKeys). An edge is "x,y,n" (the north side of tile x,y, between x,y-1 and x,y)
-- or "x,y,w" (its west side, between x-1,y and x,y). x and y run to GridSize + 1, for the grid's far edges.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig)

export type Roof = { id: string, height: number, facing: number }
export type Storey = {
	floors: { [string]: boolean },
	walls: { [string]: string }, -- edge -> wall item id
	wallFacings: { [string]: number }?, -- edge -> where the wall's front points; older walls have none (see WallFacing)
	edges: { [string]: string }, -- edge -> gable or eave item id
	roofs: { [string]: Roof }, -- tile -> roof piece
}

local Building = {}

function Building.EdgeKey(x: number, y: number, side: "n" | "w"): string
	return `{x},{y},{side}`
end

-- The two tiles beside an edge (each nil if off the grid), or nil, nil if the key isn't an edge of the grid.
function Building.EdgeTiles(key: string): (string?, string?)
	if type(key) ~= "string" then
		return nil, nil
	end
	local sx, sy, side = string.match(key, "^(%d+),(%d+),([nw])$")
	local x, y = tonumber(sx), tonumber(sy)
	if not x or not y or x < 1 or y < 1 or x > Config.GridSize + 1 or y > Config.GridSize + 1 then
		return nil, nil
	end
	local before = if side == "n" then `{x},{y - 1}` else `{x - 1},{y}`
	local a: string? = if Config.TileXY(before) then before else nil
	local b: string? = if Config.TileXY(`{x},{y}`) then `{x},{y}` else nil
	if not a and not b then
		return nil, nil
	end
	return a, b
end

-- A tile's four edge keys: north, south, west, east.
function Building.TileEdges(tileKey: string): { string }
	local x, y = Config.TileXY(tileKey)
	if not x or not y then
		return {}
	end
	return { `{x},{y},n`, `{x},{y + 1},n`, `{x},{y},w`, `{x + 1},{y},w` }
end

-- The edge on the side of a tile that a facing points to (Config.ValidFacing: 0 is +Z, 1 is +X).
function Building.FacedEdge(tileKey: string, facing: number): string
	local x, y = Config.TileXY(tileKey)
	assert(x and y, "not a tile")
	return if facing == 0 then `{x},{y + 1},n` elseif facing == 1 then `{x + 1},{y},w` elseif facing == 2 then `{x},{y},n` else `{x},{y},w`
end

-- True if a wall on this edge can face that way: across the edge, not along it.
function Building.ValidWallFacing(edge: string, facing: any): boolean
	return Config.ValidFacing(facing) and (facing % 2 == 0) == (string.sub(edge, -1) == "n")
end

-- Where a placed wall's front (its detailed side) points. Walls from before facings were saved point out of the building.
function Building.WallFacing(storey: Storey, edge: string): number
	local saved = storey.wallFacings and storey.wallFacings[edge]
	if saved then
		return saved
	end
	local a, b = Building.EdgeTiles(edge)
	local toFirst = b ~= nil and storey.floors[b] and not (a ~= nil and storey.floors[a])
	return (if string.sub(edge, -1) == "n" then 0 else 1) + (if toFirst then 2 else 0)
end

function Building.ValidRoofHeight(h: any): boolean
	return type(h) == "number" and h >= Config.RoofMin and h <= Config.RoofMax and (h - Config.RoofMin) % Config.RoofStep == 0
end

-- The edges inside a rack's footprint (between two tiles it covers), where no wall may stand.
function Building.RackEdges(rackId: string, anchor: string, facing: number): { string }
	local tiles = Config.RackTiles(rackId, anchor, facing)
	local covered = {}
	for _, tile in tiles or {} do
		covered[tile] = true
	end
	local inside, seen = {}, {}
	for tile in covered do
		for _, edge in Building.TileEdges(tile) do
			local a, b = Building.EdgeTiles(edge)
			if a and b and covered[a] and covered[b] and not seen[edge] then
				seen[edge] = true
				table.insert(inside, edge)
			end
		end
	end
	table.sort(inside)
	return inside
end

-- The roof tiles and edge pieces nothing holds up, both sorted. A roof tile is held when a wall on one of its
-- edges is no taller than the roof; joined roof tiles (at any height) stand or fall together; an edge piece
-- falls when neither tile beside it keeps a roof.
function Building.UnheldRoofs(storey: Storey, wallHeight: (wallId: string) -> number): ({ string }, { string })
	local function held(tile: string): boolean
		for _, edge in Building.TileEdges(tile) do
			local wall = storey.walls[edge]
			if wall and wallHeight(wall) <= storey.roofs[tile].height then
				return true
			end
		end
		return false
	end
	local unheld: { [string]: boolean } = {}
	local visited: { [string]: boolean } = {}
	for start in storey.roofs do
		if visited[start] then
			continue
		end
		local group, queue, anyHeld = {}, { start }, false
		visited[start] = true
		while #queue > 0 do
			local tile = table.remove(queue) :: string
			table.insert(group, tile)
			anyHeld = anyHeld or held(tile)
			local x, y = Config.TileXY(tile)
			if x and y then
				for _, n in { `{x + 1},{y}`, `{x - 1},{y}`, `{x},{y + 1}`, `{x},{y - 1}` } do
					if storey.roofs[n] and not visited[n] then
						visited[n] = true
						table.insert(queue, n)
					end
				end
			end
		end
		if not anyHeld then
			for _, tile in group do
				unheld[tile] = true
			end
		end
	end
	local tiles, edges = {}, {}
	for tile in unheld do
		table.insert(tiles, tile)
	end
	for edge in storey.edges do
		local a, b = Building.EdgeTiles(edge)
		local kept = (a ~= nil and storey.roofs[a] ~= nil and not unheld[a]) or (b ~= nil and storey.roofs[b] ~= nil and not unheld[b])
		if not kept then
			table.insert(edges, edge)
		end
	end
	table.sort(tiles)
	table.sort(edges)
	return tiles, edges
end

return Building
