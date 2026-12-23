--!strict
-- BuildingService: keeps a plot's floors, walls and roofs (v0.5) in plot.Building matching data.building. What each
-- piece looks like is in BuildingShapes, shared with the placement preview.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Building = require(ReplicatedStorage.Building)
local BuildingShapes = require(ReplicatedStorage.BuildingShapes)
local Config = require(ReplicatedStorage.DataCenterConfig)

local BuildingService = {}

-- What's drawn on each plot, by piece ("wall 3,4,n"), with a signature of everything its look depends on.
local drawn: { [Model]: { [string]: { signature: string, model: Model } } } = {}

-- Draws a plot's building into plot.Building. Only pieces whose signature changed are redrawn: a full Industrial plot
-- is about 5,000 instances, and redrawing them all froze the server for half a second per piece placed.
function BuildingService.build(plot: Model, frame: CFrame, building: any)
	if type(building) ~= "table" then
		BuildingService.clear(plot)
		return
	end
	local folder = plot:FindFirstChild("Building") or Instance.new("Folder")
	folder.Name = "Building"
	local pieces = drawn[plot] or {}
	drawn[plot] = pieces
	local seen: { [string]: boolean } = {}

	local function piece(what: string, key: string, signature: string, draw: (b: BuildingShapes.Build) -> ())
		local name = `{what} {key}`
		seen[name] = true
		local old = pieces[name]
		if old and old.signature == signature then
			return
		end
		local model = Instance.new("Model")
		model.Name = name
		if what == "wall" or what == "roof" or what == "edge" then -- the client's Pick up mode names it in a pickUpPiece request
			model:SetAttribute("PieceWhat", what)
			model:SetAttribute("PieceKey", key)
		end
		draw({ frame = frame, folder = model })
		if old then
			old.model:Destroy()
		end
		model.Parent = folder
		pieces[name] = { signature = signature, model = model }
	end

	local storey: Building.Storey = building.storeys["0"]
	local floors = {}
	for _, tile in Config.TileKeys do
		table.insert(floors, if storey.floors[tile] then "1" else "0")
	end
	piece("floors", "all", building.tier .. table.concat(floors), function(b)
		BuildingShapes.floors(b, storey, building.tier)
	end)
	local pillars: { [string]: { at: Vector3, tier: string } } = {} -- one per corner, as tall as its tallest wall
	for edge, wallId in storey.walls do
		local facing = Building.WallFacing(storey, edge)
		piece("wall", edge, `{wallId} {facing}`, function(b)
			BuildingShapes.wall(b, edge, wallId, facing)
		end)
		local tier = Config.ItemsById[wallId].buildTier :: string
		local _, c0, c1 = BuildingShapes.edgeFrame(edge)
		for _, corner in { c0, c1 } do
			local key = `{corner.X},{corner.Z}`
			local known = pillars[key]
			if not known or Config.WallHeight[known.tier] < Config.WallHeight[tier] then
				pillars[key] = { at = corner, tier = tier }
			end
		end
	end
	for key, pillar in pillars do
		piece("pillar", key, pillar.tier, function(b)
			BuildingShapes.pillar(b, pillar.at, pillar.tier)
		end)
	end
	local function roofSignature(tile: string?): string
		local roof = tile and storey.roofs[tile]
		return if roof then `{roof.id} {roof.height} {roof.facing}` else "none"
	end
	for tile, roof in storey.roofs do
		piece("roof", tile, roofSignature(tile), function(b)
			BuildingShapes.roof(b, tile, roof)
		end)
	end
	for edge, id in storey.edges do
		-- gables and eaves follow the roofs beside them, and a gable starts at the wall below
		local a, c = Building.EdgeTiles(edge)
		piece("edge", edge, `{id}|{roofSignature(a)}|{roofSignature(c)}|{storey.walls[edge] or "none"}`, function(b)
			BuildingShapes.edge(b, storey, edge, id)
		end)
	end
	for name, old in pieces do
		if not seen[name] then
			old.model:Destroy()
			pieces[name] = nil
		end
	end
	folder.Parent = plot -- a new folder is parented once, built
end

function BuildingService.clear(plot: Model)
	drawn[plot] = nil
	local old = plot:FindFirstChild("Building")
	if old then
		old:Destroy()
	end
end

return BuildingService
