--!strict
-- BuildingService: draws a plot's floors, walls and roofs (v0.5) into plot.Building, from data.building.
-- Big surfaces are parts and materials. Details come from templates in ServerStorage.BuildingModels (Models with a
-- PrimaryPart, sized for one tile, stood at the origin); a missing template is drawn as plain parts in the tier's
-- colour, so this works before the art lands.
--
-- Everything is placed in the plot's frame. Heights are studs above the floor top, where racks stand.
-- Roof pieces are built facing 0 (their low side toward local +Z), then turned by their facing (Config.ValidFacing).

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Building = require(ReplicatedStorage.Building)
local Config = require(ReplicatedStorage.DataCenterConfig)

local BuildingService = {}

local FLOOR_TOP = 1 -- PlotService's floor top: racks stand here
local SLAB = 0.5 -- floor thickness; its top sits just over FLOOR_TOP so it doesn't flicker with the grass
local ROOF = 1 -- flat roof thickness
local WALL = 1 -- wall thickness
local PILLAR = 1.5
-- Flush-looking corners for plank and stone walls, a hair proud of the wall so their faces never share a plane (flicker)
local PILLAR_SIZE = { wood = WALL + 0.06, stone = WALL + 0.06 }
local T = Config.TileSize
local MID = (Config.GridSize + 1) / 2

local FLOOR_MATERIAL = { wood = Enum.Material.WoodPlanks, stone = Enum.Material.Slate, industrial = Enum.Material.Concrete }
-- Walls are voxel templates (BuildingModels.wall_<tier>_<kind>, from tools/blender/models/walls.py). These materials and
-- colours are for what's still drawn from parts beside them: corner pillars, gables, and any wall without a template.
-- Plain SmoothPlastic in the voxel palette, so they sit with the voxel walls; Industrial keeps its corrugated metal.
local WALL_MATERIAL = { wood = Enum.Material.SmoothPlastic, stone = Enum.Material.SmoothPlastic, industrial = Enum.Material.Metal }
local PILLAR_MATERIAL = { wood = Enum.Material.SmoothPlastic, stone = Enum.Material.SmoothPlastic, industrial = Enum.Material.SmoothPlastic }
local ROOF_MATERIAL = { wood = Enum.Material.WoodPlanks, stone = Enum.Material.Slate, industrial = Enum.Material.Metal }
-- MaterialVariants used when MaterialService has them (Task 7 adds them)
local FLOOR_VARIANT = {} -- built-in materials only: the generated CrackedConcrete read too dark and photoreal
local WALL_VARIANT = { industrial = "CorrugatedWall" }
local PILLAR_VARIANT = {} -- corners use the wall's own material and colour, so the wall reads as one surface
-- Tints over the variants' textures; Industrial walls are teal up to BAND studs, orange-red above
local WALL_COLOUR = { wood = Color3.fromRGB(153, 106, 61), stone = Color3.fromRGB(142, 151, 164), industrial = Color3.fromRGB(222, 112, 60) }
local BAND, BAND_COLOUR = 8, Color3.fromRGB(70, 140, 135)
local ROOF_VARIANT = { industrial = "RustedMetal" }
local FLOOR_COLOUR = { wood = Color3.fromRGB(160, 120, 80), stone = Color3.fromRGB(110, 110, 115), industrial = Color3.fromRGB(150, 150, 145) }
local DOOR_COLOUR = Color3.fromRGB(90, 95, 100)
local PILLAR_COLOUR = { wood = Color3.fromRGB(74, 47, 29), stone = Color3.fromRGB(126, 135, 148), industrial = Color3.fromRGB(59, 55, 51) } -- the voxel walls' post colours
local GLASS_COLOUR = Color3.fromRGB(170, 200, 210)

-- What's drawn on each plot, by piece ("wall 3,4,n"), with a signature of everything its look depends on.
local drawn: { [Model]: { [string]: { signature: string, model: Model } } } = {}

-- Context for drawing one piece.
type Build = { frame: CFrame, folder: Instance }

local function tierOf(id: string): string
	return Config.ItemsById[id].buildTier :: string
end

local function kindOf(id: string): string
	return Config.ItemsById[id].kind :: string
end

local function style(part: BasePart, tier: string, materials: { [string]: Enum.Material }, variants: { [string]: string }?, colour: Color3?)
	part.Material = materials[tier]
	local variant = variants and variants[tier]
	if variant and MaterialService:FindFirstChild(variant, true) then -- generated variants sit in subfolders
		part.MaterialVariant = variant
	end
	part.Color = colour or WALL_COLOUR[tier]
end

local function part(b: Build, class: string, name: string, size: Vector3, cframe: CFrame): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = b.frame * cframe
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = b.folder
	return p
end

-- A template clone pivoted to cframe (plot space), or nil if there's no such template.
local function template(b: Build, name: string, cframe: CFrame): Model?
	local folder = ServerStorage:FindFirstChild("BuildingModels")
	local source = folder and folder:FindFirstChild(name)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	model:PivotTo(b.frame * cframe)
	local pivot = model:FindFirstChild("Pivot") -- only there to place the template: one part fewer per piece
	if pivot then
		model.PrimaryPart = nil
		pivot:Destroy()
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model.Parent = b.folder
	return model
end

-- A template's size, or nil if there's no such template. Openings take their size from it: templates are never stretched.
local function templateSize(name: string): Vector3?
	local folder = ServerStorage:FindFirstChild("BuildingModels")
	local source = folder and folder:FindFirstChild(name)
	return if source and source:IsA("Model") then source:GetExtentsSize() else nil
end

-- A tile's centre in plot space at height y (works one tile off the grid too, for edges on the border).
local function tileCentre(x: number, y: number, height: number): Vector3
	return Vector3.new((x - MID) * T, height, (y - MID) * T)
end

-- An edge's frame at height 0 (local X along the edge, local +Z toward its second tile) and its two corners, at
-- local X -6 and +6.
local function edgeFrame(edge: string): (CFrame, Vector3, Vector3)
	local sx, sy, side = string.match(edge, "^(%d+),(%d+),([nw])$")
	local c = tileCentre(tonumber(sx) :: number, tonumber(sy) :: number, 0)
	if side == "n" then
		local mid = c - Vector3.new(0, 0, T / 2)
		return CFrame.new(mid), mid - Vector3.new(T / 2, 0, 0), mid + Vector3.new(T / 2, 0, 0)
	end
	local mid = c - Vector3.new(T / 2, 0, 0)
	-- turned a quarter: local X runs along -Z, local +Z along +X
	return CFrame.new(mid) * CFrame.Angles(0, math.pi / 2, 0), mid + Vector3.new(0, 0, T / 2), mid - Vector3.new(0, 0, T / 2)
end

local function turn(facing: number): CFrame
	return CFrame.Angles(0, facing * math.pi / 2, 0)
end

----- Floors: one part per run of floored tiles along a row -----
local function drawFloors(b: Build, storey: Building.Storey, tier: string)
	for y = 1, Config.GridSize do
		local x = 1
		while x <= Config.GridSize do
			if storey.floors[`{x},{y}`] then
				local first = x
				while x + 1 <= Config.GridSize and storey.floors[`{x + 1},{y}`] do
					x += 1
				end
				local centre = (tileCentre(first, y, 0) + tileCentre(x, y, 0)) / 2
				local slab = part(b, "Part", `Floor{first}_{y}`, Vector3.new((x - first + 1) * T, SLAB, T), CFrame.new(centre + Vector3.new(0, FLOOR_TOP + 0.05 - SLAB / 2, 0)))
				style(slab, tier, FLOOR_MATERIAL, FLOOR_VARIANT, FLOOR_COLOUR[tier])
			end
			x += 1
		end
	end
end

----- Walls: a wall body along the edge, pillars at the corners (shared, one per corner) -----
-- A box of the wall in edge space: from along a to b (-6..6), from height y0 to y1.
local function wallBox(b: Build, at: CFrame, tier: string, a0: number, a1: number, y0: number, y1: number, name: string)
	if a1 - a0 < 0.05 or y1 - y0 < 0.05 then
		return
	end
	local narrow = a1 - a0 < 3 -- a jamb beside an opening: one plain block, no band (keeps a full plot under budget)
	if tier == "industrial" and not narrow and y0 < BAND and y1 > BAND then -- split at the band
		wallBox(b, at, tier, a0, a1, y0, BAND, name .. "Band")
		wallBox(b, at, tier, a0, a1, BAND, y1, name)
		return
	end
	local p = part(b, "Part", name, Vector3.new(a1 - a0, y1 - y0, WALL), at * CFrame.new((a0 + a1) / 2, FLOOR_TOP + (y0 + y1) / 2, 0))
	style(p, tier, WALL_MATERIAL, WALL_VARIANT, if tier == "industrial" and y1 <= BAND and not narrow then BAND_COLOUR else nil)
end

local function drawWall(b: Build, edge: string, wallId: string)
	local tier, kind = tierOf(wallId), kindOf(wallId)
	local height = Config.WallHeight[tier]
	local at = edgeFrame(edge)
	local half = T / 2
	if template(b, `wall_{tier}_{kind}`, at * CFrame.new(0, FLOOR_TOP, 0)) then
		-- a voxel wall: one mesh with its window, door or shutter built in
	elseif kind == "solid" then
		wallBox(b, at, tier, -half, half, 0, height, "Wall")
	elseif kind == "window" then
		local band = templateSize("window_band")
		local sill = height * 0.6
		local top = sill + (if band then band.Y else height * 0.25)
		wallBox(b, at, tier, -half, half, 0, sill, "Wall")
		wallBox(b, at, tier, -half, half, top, height, "WallTop")
		template(b, "window_band", at * CFrame.new(0, FLOOR_TOP + sill, 0)) -- a frame only: the glass is always a part
		local glass = part(b, "Part", "Window", Vector3.new(T, top - sill, 0.3), at * CFrame.new(0, FLOOR_TOP + (sill + top) / 2, 0))
		glass.Material, glass.Color, glass.Transparency = Enum.Material.Glass, GLASS_COLOUR, 0.5
	else
		local door = templateSize(if kind == "doorway" then "doorway_frame" else `door_{tier}`)
		local width = if kind == "doorway" then 4 else 10
		local tall = if kind == "loading" and door then door.Y else if kind == "doorway" then 7 else 14 -- the opening fits the door
		wallBox(b, at, tier, -half, -width / 2, 0, height, "WallLeft")
		wallBox(b, at, tier, width / 2, half, 0, height, "WallRight")
		wallBox(b, at, tier, -width / 2, width / 2, tall, height, "Lintel")
		local opening = at * CFrame.new(0, FLOOR_TOP, 0)
		if kind == "doorway" then
			template(b, "doorway_frame", opening)
		elseif not template(b, `door_{tier}`, opening) then
			local door = part(b, "Part", "Door", Vector3.new(width, tall, 0.4), at * CFrame.new(0, FLOOR_TOP + tall / 2, 0))
			door.Material, door.Color = Enum.Material.Metal, DOOR_COLOUR
		end
	end
end

local function drawPillar(b: Build, at: Vector3, tier: string)
	local size, height = PILLAR_SIZE[tier] or PILLAR, Config.WallHeight[tier]
	local p = part(b, "Part", "Pillar", Vector3.new(size, height, size), CFrame.new(at + Vector3.new(0, FLOOR_TOP + height / 2, 0)))
	style(p, tier, PILLAR_MATERIAL, PILLAR_VARIANT, PILLAR_COLOUR[tier])
end

----- Roofs -----
local function wedge(b: Build, name: string, size: Vector3, cframe: CFrame, tier: string): BasePart
	local w = part(b, "WedgePart", name, size, cframe)
	style(w, tier, ROOF_MATERIAL, ROOF_VARIANT)
	return w
end

local function drawRoof(b: Build, tile: string, roof: Building.Roof)
	local tier, kind = tierOf(roof.id), kindOf(roof.id)
	local x, y = Config.TileXY(tile)
	local base = CFrame.new(tileCentre(x :: number, y :: number, FLOOR_TOP + roof.height)) * turn(roof.facing)
	local pitch, half = Config.RoofPitch, T / 2
	-- A WedgePart is high at its +Z; turned half round, it's low at +Z, the facing side.
	local downhill = CFrame.Angles(0, math.pi, 0)
	if kind == "flat" or kind == "skylight" then
		if kind == "flat" then
			local slab = part(b, "Part", "Roof", Vector3.new(T, ROOF, T), base * CFrame.new(0, ROOF / 2, 0))
			style(slab, tier, ROOF_MATERIAL, ROOF_VARIANT)
		else
			local rim = 2
			for i, box in { { T, rim, 0, -(half - rim / 2) }, { T, rim, 0, half - rim / 2 }, { rim, T - 2 * rim, -(half - rim / 2), 0 }, { rim, T - 2 * rim, half - rim / 2, 0 } } do
				local p = part(b, "Part", `SkylightRim{i}`, Vector3.new(box[1], ROOF, box[2]), base * CFrame.new(box[3], ROOF / 2, box[4]))
				style(p, tier, ROOF_MATERIAL, ROOF_VARIANT)
			end
			local glass = part(b, "Part", "Skylight", Vector3.new(T - 2 * rim, ROOF / 2, T - 2 * rim), base * CFrame.new(0, ROOF / 2, 0))
			glass.Material, glass.Color, glass.Transparency = Enum.Material.Glass, GLASS_COLOUR, 0.5
		end
		local support = if tier == "industrial" then "truss_industrial" else "beam_timber"
		if not template(b, support, base) then
			local beam = part(b, "Part", "Beam", Vector3.new(1, 1.5, T), base * CFrame.new(0, -0.75, 0))
			style(beam, tier, PILLAR_MATERIAL, nil, if tier == "wood" then Color3.fromRGB(110, 80, 50) else DOOR_COLOUR)
		end
		if tier == "industrial" and ((x :: number) + (y :: number)) % 2 == 0 then
			local hang = base * CFrame.new(0, -3, 0)
			-- the template's pivot is the top of its hangers; it runs beside the truss, not through it
			if not template(b, "lamp_industrial", base * CFrame.new(T / 4, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)) then
				local lamp = part(b, "Part", "Lamp", Vector3.new(2, 0.4, 2), hang)
				lamp.Material, lamp.Color, lamp.CanCollide = Enum.Material.Neon, Color3.fromRGB(255, 235, 190), false
				local cord = part(b, "Part", "LampCord", Vector3.new(0.15, 3, 0.15), base * CFrame.new(0, -1.5, 0))
				cord.Color, cord.CanCollide = Color3.fromRGB(30, 30, 30), false
			end
		end
	elseif kind == "slope" then
		wedge(b, "Roof", Vector3.new(T, pitch, T), base * CFrame.new(0, pitch / 2, 0) * downhill, tier)
	elseif kind == "ridge" then
		local rise = pitch / 2
		wedge(b, "RoofFront", Vector3.new(T, rise, half), base * CFrame.new(0, rise / 2, half / 2) * downhill, tier)
		wedge(b, "RoofBack", Vector3.new(T, rise, half), base * CFrame.new(0, rise / 2, -half / 2), tier)
	elseif kind == "outer" then
		-- A CornerWedgePart peaks at its (+X, -Z) corner: low toward +Z (the facing) and -X
		local corner = part(b, "CornerWedgePart", "Roof", Vector3.new(T, pitch, T), base * CFrame.new(0, pitch / 2, 0))
		style(corner, tier, ROOF_MATERIAL, ROOF_VARIANT)
	elseif kind == "inner" then
		-- Two slopes, low toward +Z and toward -X, overlapping: high everywhere but the (-X, +Z) corner
		wedge(b, "RoofZ", Vector3.new(T, pitch, T), base * CFrame.new(0, pitch / 2, 0) * downhill, tier)
		wedge(b, "RoofX", Vector3.new(T, pitch, T), base * CFrame.new(0, pitch / 2, 0) * CFrame.Angles(0, math.pi / 2, 0), tier)
	end
end

-- The roof's rise above its base along an edge of its tile, as (rise at the edge's first corner, rise at its middle,
-- rise at its second corner), in the edge's own direction.
local function riseAlong(roof: Building.Roof, tile: string, edge: string): (number, number, number)
	local kind = kindOf(roof.id)
	local _, c0, c1 = edgeFrame(edge)
	local x, y = Config.TileXY(tile)
	local centre = tileCentre(x :: number, y :: number, 0)
	local inverse = turn(roof.facing):Inverse()
	-- The roof's height at a point (plot space), in its own frame: local z runs -6 (back) .. +6 (front, low)
	local function rise(p: Vector3): number
		local l = inverse * (p - centre)
		local lx, lz = math.clamp(l.X, -T / 2, T / 2), math.clamp(l.Z, -T / 2, T / 2)
		local slopeZ = Config.RoofPitch * (T / 2 - lz) / T -- high at the back
		local slopeX = Config.RoofPitch * (T / 2 + lx) / T -- high at +X
		if kind == "slope" then
			return slopeZ
		elseif kind == "ridge" then
			return Config.RoofPitch / 2 * (1 - math.abs(lz) / (T / 2))
		elseif kind == "outer" then
			return math.min(slopeZ, slopeX)
		elseif kind == "inner" then
			return math.max(slopeZ, slopeX)
		end
		return 0
	end
	return rise(c0), rise((c0 + c1) / 2), rise(c1)
end

-- A gable: fills the edge from the wall below (if any) up to the roof's underside, then up to its top line.
local function drawGable(b: Build, storey: Building.Storey, edge: string, gableId: string)
	local tier = tierOf(gableId)
	local a, c = Building.EdgeTiles(edge)
	local tile = if a and storey.roofs[a] then a else c
	local roof = tile and storey.roofs[tile]
	if not roof or not tile then
		return
	end
	local at = edgeFrame(edge)
	local wall = storey.walls[edge]
	local from = if wall then Config.WallHeight[tierOf(wall)] else roof.height
	wallBox(b, at, tier, -T / 2, T / 2, from, roof.height, "GableFill")
	local r0, rm, r1 = riseAlong(roof, tile, edge)
	local y0 = FLOOR_TOP + roof.height
	-- Each half of the edge: a box up to the lower end, and a thin wedge for the rest, rising toward the higher end.
	for i, span in { { -T / 2, 0, r0, rm }, { 0, T / 2, rm, r1 } } do
		local s0, s1, low, high = span[1], span[2], math.min(span[3], span[4]), math.max(span[3], span[4])
		local length = s1 - s0
		if low > 0.05 then
			local p = part(b, "Part", `GableBox{i}`, Vector3.new(length, low, WALL), at * CFrame.new((s0 + s1) / 2, y0 + low / 2, 0))
			style(p, tier, WALL_MATERIAL, WALL_VARIANT)
		end
		if high - low > 0.05 then
			-- a wedge's high end is its +Z: turn it so +Z points along the edge toward the higher end
			local toward = if span[4] >= span[3] then math.pi / 2 else -math.pi / 2
			local w = part(b, "WedgePart", `Gable{i}`, Vector3.new(WALL, high - low, length), at * CFrame.new((s0 + s1) / 2, y0 + low + (high - low) / 2, 0) * CFrame.Angles(0, toward, 0))
			style(w, tier, WALL_MATERIAL, WALL_VARIANT)
		end
	end
end

-- An eave: a trim strip along the edge at the roof's base, sticking out away from the roof.
local function drawEave(b: Build, storey: Building.Storey, edge: string, eaveId: string)
	local a, c = Building.EdgeTiles(edge)
	local tile = if a and storey.roofs[a] then a else c
	local roof = tile and storey.roofs[tile]
	if not roof or not tile then
		return
	end
	local at = edgeFrame(edge)
	-- edge-space +Z points toward the edge's second tile (c); stick out away from the roof's tile
	local out = if tile == c then -1 else 1
	local r0, _, r1 = riseAlong(roof, tile, edge)
	local strip = part(b, "Part", "Eave", Vector3.new(T, 0.6, 2), at * CFrame.new(0, FLOOR_TOP + roof.height + math.min(r0, r1) + 0.3, out * 1))
	style(strip, tierOf(eaveId), ROOF_MATERIAL, ROOF_VARIANT)
end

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

	local function piece(what: string, key: string, signature: string, draw: (b: Build) -> ())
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
		drawFloors(b, storey, building.tier)
	end)
	local pillars: { [string]: { at: Vector3, tier: string } } = {} -- one per corner, as tall as its tallest wall
	for edge, wallId in storey.walls do
		piece("wall", edge, wallId, function(b)
			drawWall(b, edge, wallId)
		end)
		local tier = tierOf(wallId)
		local _, c0, c1 = edgeFrame(edge)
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
			drawPillar(b, pillar.at, pillar.tier)
		end)
	end
	local function roofSignature(tile: string?): string
		local roof = tile and storey.roofs[tile]
		return if roof then `{roof.id} {roof.height} {roof.facing}` else "none"
	end
	for tile, roof in storey.roofs do
		piece("roof", tile, roofSignature(tile), function(b)
			drawRoof(b, tile, roof)
		end)
	end
	for edge, id in storey.edges do
		-- gables and eaves follow the roofs beside them, and a gable starts at the wall below
		local a, c = Building.EdgeTiles(edge)
		piece("edge", edge, `{id}|{roofSignature(a)}|{roofSignature(c)}|{storey.walls[edge] or "none"}`, function(b)
			if kindOf(id) == "gable" then
				drawGable(b, storey, edge, id)
			else
				drawEave(b, storey, edge, id)
			end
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
