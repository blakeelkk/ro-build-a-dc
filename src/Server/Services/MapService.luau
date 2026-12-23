--!strict
-- MapService: builds the river valley the plots sit in, once, when the server starts (before PlotService).
-- A rectangle of flat land, a river along X through the middle (z = 0, meandering a little, pinned straight at
-- each bridge), the plots on either bank (Config.PlotFrames), a dirt speed path along each bank (terrain Ground),
-- three arched bridges (two between plot columns, one from the south bank to the hub), a flat landing for the hub
-- at the east end, and impassable forested hills all round, held by invisible walls. Upstream (west) the river
-- falls off a cliff as a waterfall; downstream (east) it opens into a lake ringed by hills, so neither end shows
-- the edge of the world. Same seed, same map, on every server.
-- Everything comes from heightAt, which SelfChecks tests.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local LandmarkService = require(script.Parent.LandmarkService)

local MapService = {}

local SEED = 7.31 -- offsets the noise; change it for a different (but still fixed) map
local VOXEL = 4
-- The valley floor players can reach: a meadow VALLEY_MARGIN wide round the plots' back and west edges, then the
-- hills. The east end (past the hub, to the lake) is unchanged.
local VALLEY_MARGIN = 60
local INNER_MIN_X, INNER_MAX_X = -2 * Config.PlotSpacing - VALLEY_MARGIN, 540
local INNER_HALF_Z = Config.PlotRowZ + Config.PlotSize / 2 + VALLEY_MARGIN
local GROUND = 1 -- the valley floor, flush with the (hidden) plot floors' tops
local HILL_WIDTH, HILL_HEIGHT = 300, 200 -- wide enough to stay under about 45 degrees: steeper grass draws as lines
-- Terrain runs this far past the hills' crest, so no camera inside the walls can see over it to the map's end.
local BEYOND_CREST = 60
-- How far the hills take to climb back from the river and the lake outside the walls: wide, so those slopes stay
-- gentle grass like the rest of the hills (a steep wall flickers between grass and rock in patches)
local GORGE_WIDTH = 300
local CAMERA_MAX_ZOOM = 80 -- studs; from the walls at this zoom the camera stays below the crest
local WALL_MARGIN = 50 -- invisible walls stand this far up the hills
-- River: water surface at WATER_LEVEL, bed at BED, banks sloping back up to GROUND.
local WATER_LEVEL, BED = -4, -26
local WATER_HALF, BANK = 20, 16 -- a wide, gentle bank: about 17 degrees down to the water
local MEANDER = 6 -- studs either side of z = 0: with the banks, keeps 4 studs clear of the speed paths
local BRIDGE_X = {} -- on plot boundaries; the last one lands on the hub (Config.Bridges)
for _, bridge in Config.Bridges do
	table.insert(BRIDGE_X, bridge.x)
end
local BRIDGE_LENGTH, BRIDGE_WIDTH = 100, 12
local ARCH = 9 -- the deck's rise at mid-river
local PATH_Z = Config.PlotRowZ - Config.PlotSize / 2 - 18 -- along each bank, between plot fronts and the river
local PATH_WIDTH = 12
local PATH_X = { INNER_MIN_X, 456 } -- the west hills, and past the hub bridge
local HUB = Vector3.new(450, GROUND, -130) -- north bank, east end; nothing on it yet
local HUB_RADIUS = 75
local SCENERY_TREES = 1100 -- every hill to the crests, and round the lake
-- Upstream: a pool at the foot of a cliff, FALL_HEIGHT tall, fed by a short channel on top. Downstream: a lake.
local FALL_X = INNER_MIN_X - 60 -- beyond the west wall: seen, not reached
local FALL_HEIGHT = 90
local UPPER_LENGTH = 70
local CHUTE_HALF = 12 -- the stream above narrows to this half-width at the lip: exactly the falls' width
-- Behind the falls: a plateau cut flat into the hill for the data centre (LandmarkService), high enough that it
-- shows over the lip of the falls from the plots. Broken crags in front, long gentle slopes at the sides and back.
local PLATEAU = { height = 134, minX = -748, maxX = -610, halfZ = 128 }
local PLATEAU_STEP, PLATEAU_BLEND = 32, 75 -- how far the slope runs, in front and at the sides (give or take)
local LAKE_X, LAKE_RADIUS = INNER_MAX_X + 100, 60 -- water's edge; a beach rings it

MapService.HubOrigin = HUB
MapService.BridgeX = BRIDGE_X
MapService.WaterLevel = WATER_LEVEL
MapService.Ground = GROUND
MapService.FallX = FALL_X
MapService.PathZ, MapService.PathWidth, MapService.PathX = PATH_Z, PATH_WIDTH, PATH_X
MapService.InnerMinX, MapService.InnerMaxX, MapService.InnerHalfZ = INNER_MIN_X, INNER_MAX_X, INNER_HALF_Z -- the valley floor
MapService.FallHeight = FALL_HEIGHT
MapService.Plateau = PLATEAU

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The river's centre line: a gentle meander, straightened near each bridge so the decks cross square on.
local function riverZ(x: number): number
	local pin = 1
	for _, bridgeX in BRIDGE_X do
		pin = math.min(pin, smoothstep((math.abs(x - bridgeX) - 10) / 50))
	end
	return pin * (MEANDER * 0.7 * math.sin(x / 70 + SEED) + MEANDER * 0.3 * math.noise(x / 40, SEED))
end

-- 1 on flat ground (plots, paths, hub), easing to 0 over 20 studs.
local function flatness(x: number, z: number): number
	local outside = math.huge
	local function box(cx: number, cz: number, halfX: number, halfZ: number)
		outside = math.min(outside, math.max(math.abs(x - cx) - halfX, math.abs(z - cz) - halfZ, 0))
	end
	for _, origin in Config.PlotOrigins do
		box(origin.X, origin.Z, Config.PlotSize / 2 + 6, Config.PlotSize / 2 + 6)
	end
	for _, side in { -1, 1 } do
		box((PATH_X[1] + PATH_X[2]) / 2, side * PATH_Z, (PATH_X[2] - PATH_X[1]) / 2 + 4, PATH_WIDTH / 2 + 4)
	end
	outside = math.min(outside, math.max(Vector2.new(x - HUB.X, z - HUB.Z).Magnitude - HUB_RADIUS, 0))
	return 1 - smoothstep(outside / 20)
end

-- 1 on the plateau, easing to 0 round it. The edge wanders (only ever outwards, so the flat part stays flat) and
-- the slope is long in some places and short in others, with rounded corners, so it reads as part of the hill.
local function onPlateau(x: number, z: number): number
	local dx, dz = math.max(x - PLATEAU.maxX, PLATEAU.minX - x, 0), math.max(math.abs(z) - PLATEAU.halfZ, 0)
	local out = math.sqrt(dx * dx + dz * dz)
	if out == 0 then
		return 1
	end
	local wander = 6 + 14 * math.noise(x / 34, z / 34, SEED + 30) + 6 * math.noise(x / 13, z / 13, SEED + 31)
	local front = if x > PLATEAU.maxX then dx / out else 0 -- 1 straight out in front, 0 at the sides
	local run = (PLATEAU_BLEND + (PLATEAU_STEP - PLATEAU_BLEND) * front) * (1 + 0.9 * math.noise(z / 30, x / 60, SEED + 32))
	return 1 - smoothstep((out - math.max(wander, 0)) / run)
end

-- A channel's bed height at distance d from its centre line, for water `half` wide with a `bank` back up to
-- GROUND: deep in the middle, a shallow shelf at the edge (no cliff at the waterline). Nil past the bank.
local function profile(d: number, half: number, bank: number): number?
	if d < half then
		local t = 1 - d / half -- smoothstep: flat at the edge, deepest mid-river
		return WATER_LEVEL + (BED - WATER_LEVEL) * t * t * (3 - 2 * t)
	elseif d < half + bank then
		return WATER_LEVEL + (GROUND - WATER_LEVEL) * (d - half) / bank
	end
	return nil
end

-- The river's width and bank at x on one side (+1 or -1), varying along it and differently on each side, like a
-- real bank: wide shallow stretches, narrow steeper ones, coves. Never past MAX_REACH, so the speed paths stay level.
local MAX_REACH = 40 -- the path's inner edge less the meander
local function bankShape(x: number, z: number, side: number): (number, number)
	local half = WATER_HALF + 3 * math.noise(x / 55, side * 3.7, SEED) + 1.5 * math.noise(x / 23, side * 5.1, SEED) + 1.2 * math.noise(x / 9, z / 9, SEED + 6)
	local bank = BANK + 7 * math.noise(x / 40, side * 2.3, SEED + 4)
	return half, math.clamp(bank, 6, MAX_REACH - half)
end

local LAKE_Z = riverZ(LAKE_X)
local LAKE_SCALE = WATER_HALF / LAKE_RADIUS -- the lake is the river's profile, stretched round
local ISLAND, ISLAND_RADIUS = Vector2.new(LAKE_X + 16, LAKE_Z - 14), 11
MapService.Island = ISLAND

-- The ground's height at (x, z), how far that is past the nearest water's edge (negative in the water; for
-- materials and scenery), and the water level over it (nil where no water can stand).
function MapService.heightAt(x: number, z: number): (number, number, number?)
	-- the main river runs from the waterfall's pool to the lake's centre, rounded at both ends
	local riverX = math.clamp(x, FALL_X, LAKE_X)
	local offset = z - riverZ(riverX)
	local main = Vector2.new(x - riverX, offset).Magnitude
	local half, bank = bankShape(riverX, z, if offset < 0 then -1 else 1)
	-- the lake: the river's profile stretched round, its radius and beach varying with direction (coves, points)
	local lakeDx, lakeDz = x - LAKE_X, z - LAKE_Z
	local fromLake = math.sqrt(lakeDx * lakeDx + lakeDz * lakeDz)
	local lakeAngle = math.atan2(lakeDz, lakeDx)
	local cosA, sinA = math.cos(lakeAngle), math.sin(lakeAngle)
	local lakeRadius = LAKE_RADIUS * (1 + 0.3 * math.noise(cosA * 1.3, sinA * 1.3, SEED + 7) + 0.12 * math.noise(cosA * 4, sinA * 4, SEED + 8))
	local lake = fromLake * WATER_HALF / lakeRadius
	local lakeBank = BANK * (1 + 0.8 * math.noise(cosA * 2, sinA * 2, SEED + 9))
	-- the hills step back from the river (a gorge) and from the lake's beach
	local open = math.min(main, math.max(0, fromLake - (WATER_HALF + lakeBank) * lakeRadius / WATER_HALF) + WATER_HALF + BANK)
	local outside = math.max(INNER_MIN_X - x, x - INNER_MAX_X, math.abs(z) - INNER_HALF_Z, 0)
	local hills = math.max(0, HILL_HEIGHT * smoothstep(outside / HILL_WIDTH) + 25 * math.noise(x / 140, z / 140, SEED) * smoothstep(outside / 60))
	local land = GROUND + 1.5 * math.noise(x / 60, z / 60, SEED) * (1 - flatness(x, z)) + hills * smoothstep((open - 20) / GORGE_WIDTH)
	local height, water: number? = land, nil
	local function carve(bed: number?, level: number)
		if bed and bed < height then
			height, water = bed, level
		end
	end
	local shore = math.min(main - half, (lake - WATER_HALF) * lakeRadius / WATER_HALF)
	local fallZ = riverZ(FALL_X)
	local fromFall = math.abs(z - fallZ)
	if x < FALL_X + 60 then
		-- the mountain the river falls from, FALL_HEIGHT up: sheer only right round the falls (behind the pool),
		-- everywhere else rising smoothly out of the hills over about 160 studs, so it never stands as a block. Kept
		-- gentle (under 45 degrees): steeper grass draws as steps on 4-stud voxels, which read as lines
		local shoulder = 1 - smoothstep((fromFall - 70) / 150)
		local sheer = if x < FALL_X then 1 - smoothstep((fromFall - 18) / 22) else 0
		local rise = smoothstep((FALL_X + 60 - x) / 160) * (if x < FALL_X then 1 else smoothstep((fromFall - 30) / 30))
		local top = GROUND + FALL_HEIGHT + 6 * math.noise(x / 25, z / 25, SEED + 2) + 6 * math.noise(x / 11, z / 11, SEED + 12)
		height = math.max(height, top * shoulder * math.max(sheer, rise))
		local plateau = onPlateau(x, z)
		height += (PLATEAU.height - height) * plateau
		-- crags and gullies down its slopes, none on the flat or at the foot
		height += 4 * plateau * (1 - plateau) * (11 * math.noise(x / 17, z / 17, SEED + 33) + 6 * math.noise(x / 8, z / 8, SEED + 34))
	end
	if x < FALL_X then
		-- the pool: round where the water falls, ragged elsewhere, so the cliff face juts in and out
		local poolAngle = math.atan2(z - fallZ, x - FALL_X)
		local ragged = smoothstep((math.abs(z - fallZ) - 12) / 12)
		local poolRadius = WATER_HALF * (1 + 0.35 * ragged * math.noise(math.cos(poolAngle) * 2.5, math.sin(poolAngle) * 2.5, SEED + 10))
		if main < poolRadius then
			carve(profile(main * WATER_HALF / poolRadius, WATER_HALF, BANK), WATER_LEVEL)
		end
		-- the channel on top, as uneven as the river's banks
		local upperOffset = z - fallZ
		local upperHalf, upperBank = bankShape(x + 1000, z, if upperOffset < 0 then -1 else 1)
		-- narrowing into a chute at the lip, so the water going over is exactly as wide as the falls
		upperHalf = CHUTE_HALF + (upperHalf - CHUTE_HALF) * smoothstep((FALL_X - WATER_HALF - 2 - x) / 35)
		local upper = Vector2.new(x - math.max(x, FALL_X - UPPER_LENGTH), upperOffset).Magnitude
		local upperBed = profile(upper, upperHalf, upperBank)
		carve(if upperBed then upperBed + FALL_HEIGHT else nil, WATER_LEVEL + FALL_HEIGHT)
		shore = math.min(main - poolRadius, upper - upperHalf)
	else
		carve(profile(main, half, bank), WATER_LEVEL)
		carve(profile(lake, WATER_HALF, lakeBank), WATER_LEVEL)
		-- a small wooded island off the lake's centre
		local fromIsland = Vector2.new(x - ISLAND.X, z - ISLAND.Y).Magnitude
		local island = GROUND + 2.5 - 9 * (fromIsland / ISLAND_RADIUS) ^ 2 + 1.2 * math.noise(x / 5, z / 5, SEED + 14)
		if water and island > height then
			height = island
			shore = math.max(shore, 0.9 * ISLAND_RADIUS - fromIsland)
		end
	end
	return height, shore, water
end

local function onPath(x: number, z: number): boolean
	return x >= PATH_X[1] and x <= PATH_X[2] and math.abs(math.abs(z) - PATH_Z) <= PATH_WIDTH / 2
end
MapService.onPath = onPath

-- Under a bridge's deck, where grass would poke through.
local function underBridge(x: number, z: number): boolean
	for _, bridgeX in BRIDGE_X do
		if math.abs(x - bridgeX) <= BRIDGE_WIDTH / 2 + 2 and math.abs(z) <= BRIDGE_LENGTH / 2 + 2 then
			return true
		end
	end
	return false
end

-- The look: Grass's own texture (short, speckled, no blades: Terrain.Decoration is off) tinted a fresh green,
-- which sits with the voxel trees. Slate is used for its blocky texture only.
local SURFACES = {
	grass = { material = Enum.Material.Grass, color = Color3.fromRGB(88, 136, 52) },
	rock = { material = Enum.Material.Slate, color = Color3.fromRGB(86, 90, 84) }, -- Slate renders light: tinted well down
	path = { material = Enum.Material.Ground, color = Color3.fromRGB(140, 104, 66) }, -- the speed paths: Ground is used nowhere else
	bank = { material = Enum.Material.Mud, color = Color3.fromRGB(132, 110, 78) }, -- a light, damp-earth strip at the waterline
}

local CLIFF_SLOPE = 2.2 -- rise per stud (about 65 degrees): steeper is bare rock; the hills themselves stay grass

local function materialAt(x: number, z: number, height: number, shore: number, slope: number): Enum.Material
	-- a damp-earth edge that comes and goes: wide muddy patches, and stretches where the grass runs into the water
	local mud = math.clamp(2 + 7 * math.noise(x / 16, z / 16, SEED + 5), 0, 7)
	if onPath(x, z) then
		return SURFACES.path.material
	elseif slope > CLIFF_SLOPE then
		return SURFACES.rock.material -- cliffs: one material all the way up, even at the water, so no streaks
	elseif x < FALL_X + 30 and shore < 4 and math.abs(z - riverZ(FALL_X)) < 45 then
		return SURFACES.rock.material -- the pool's and the stream's beds: the cliff walls blend with them, so rock
	elseif x < FALL_X and slope > 1.2 + 0.9 * math.noise(x / 14, z / 14, SEED + 35) and onPlateau(x, z) > 0 then
		return SURFACES.rock.material -- the plateau's slopes: rock where they're steep, grass between, no hard line
	elseif shore < mud or underBridge(x, z) then
		return SURFACES.bank.material
	end
	return SURFACES.grass.material
end

-- The terrain, written in slabs along X with WriteVoxelChannels, each cell's fill set from the height so slopes
-- are smooth. Cells under the water level hold water as well as ground, so the water meets the bank's slope
-- instead of stopping a cell short of it.
-- The terrain's extent: past the hills' crests on every side, round the falls' channel and behind the lake.
local function mapBounds(): (number, number, number)
	local minX = math.floor(math.min(FALL_X - UPPER_LENGTH - 100, INNER_MIN_X - HILL_WIDTH - BEYOND_CREST) / VOXEL) * VOXEL
	local lakeCrest = LAKE_X + (WATER_HALF + BANK) / LAKE_SCALE * 1.3 + GORGE_WIDTH + BEYOND_CREST
	local maxX = math.ceil(math.max(lakeCrest, INNER_MAX_X + HILL_WIDTH + BEYOND_CREST) / VOXEL) * VOXEL
	local halfZ = math.ceil((INNER_HALF_Z + HILL_WIDTH + BEYOND_CREST) / VOXEL) * VOXEL
	return minX, maxX, halfZ
end

local function writeTerrain()
	local terrain = Workspace.Terrain
	terrain:Clear()
	terrain.WaterColor = Color3.fromRGB(70, 128, 118) -- a clear green-teal, so the river never reads as another dirt path
	terrain.WaterTransparency = 0.6 -- the shallow shelf shows through near the banks
	terrain.WaterReflectance = 0.6
	-- Grass blades (Terrain.Decoration) are off, set by hand in Studio: scripts can't write it.
	for _, surface in SURFACES do
		terrain:SetMaterialColor(surface.material, surface.color)
	end
	local minX, maxX, halfZ = mapBounds()
	local minY = math.floor((BED - 8) / VOXEL) * VOXEL
	local cellsY, cellsZ = (HILL_HEIGHT + 32 - minY) // VOXEL, 2 * halfZ // VOXEL
	local maxY = minY + cellsY * VOXEL -- above the highest hill (HILL_HEIGHT + 25 of noise)
	local SLAB = 32
	for slabX = minX, maxX - 1, SLAB * VOXEL do
		local cellsX = math.min(SLAB, (maxX - slabX) // VOXEL)
		local materials, occupancies, liquids = table.create(cellsX), table.create(cellsX), table.create(cellsX)
		-- every column's height first, one past the slab on every side, so each column knows its steepness both
		-- ways along each axis (one side only misses ridges, which then streak a cliff with another material)
		local heights, shores, waters = {}, {}, {}
		for i = 0, cellsX + 1 do
			heights[i], shores[i], waters[i] = {}, {}, {}
			for k = 0, cellsZ + 1 do
				heights[i][k], shores[i][k], waters[i][k] = MapService.heightAt(slabX + (i - 0.5) * VOXEL, -halfZ + (k - 0.5) * VOXEL)
			end
		end
		for i = 1, cellsX do
			local x = slabX + (i - 0.5) * VOXEL
			local columnMaterials, columnOccupancies, columnLiquids = table.create(cellsY), table.create(cellsY), table.create(cellsY)
			for j = 1, cellsY do
				columnMaterials[j], columnOccupancies[j], columnLiquids[j] = table.create(cellsZ), table.create(cellsZ), table.create(cellsZ)
			end
			for k = 1, cellsZ do
				local z = -halfZ + (k - 0.5) * VOXEL
				local height, shore, water = heights[i][k], shores[i][k], waters[i][k]
				local slope = math.max(
					math.abs(heights[i + 1][k] - height),
					math.abs(heights[i - 1][k] - height),
					math.abs(heights[i][k + 1] - height),
					math.abs(heights[i][k - 1] - height)
				) / VOXEL
				local material = materialAt(x, z, height, shore, slope)
				for j = 1, cellsY do
					local bottom = minY + (j - 1) * VOXEL
					-- shifted half a cell: smooth terrain draws a full cell's surface half a cell above its top
					local fill = math.clamp((height - bottom) / VOXEL - 0.5, 0, 1)
					columnMaterials[j][k] = if fill > 0 then material else Enum.Material.Air
					columnOccupancies[j][k] = fill
					columnLiquids[j][k] = if water and fill < 1 and bottom + VOXEL <= water then 1 else 0
				end
			end
			materials[i], occupancies[i], liquids[i] = columnMaterials, columnOccupancies, columnLiquids
		end
		local region = Region3.new(Vector3.new(slabX, minY, -halfZ), Vector3.new(slabX + cellsX * VOXEL, maxY, halfZ))
		terrain:WriteVoxelChannels(region, VOXEL, { SolidMaterial = materials, SolidOccupancy = occupancies, LiquidOccupancy = liquids })
		task.wait() -- one slab a frame keeps the server responsive and clear of the script timeout
	end
end

-- Scatters rocks round a spot, where nobody walks (outside the walls): boulders on the shore (some half in the
-- water) and on the slopes, and rock ledges jutting from the slopes, laid along them like shelves of bedrock.
-- What a height map can't make, carved into the terrain once it's written.
local function scatterRocks(random: Random, centreX: number, centreZ: number, inner: number, outer: number, count: number, keepOut: ((number, number) -> boolean)?)
	local terrain = Workspace.Terrain
	local placed, tries = 0, 0
	while placed < count and tries < count * 60 do
		tries += 1
		local angle, distance = random:NextNumber(0, 2 * math.pi), random:NextNumber(inner, outer)
		local x, z = centreX + math.cos(angle) * distance, centreZ + math.sin(angle) * distance
		local height, shore = MapService.heightAt(x, z)
		local outsideWalls = x < INNER_MIN_X - WALL_MARGIN or x > INNER_MAX_X + WALL_MARGIN
		if outsideWalls and shore > -4 and not (keepOut and keepOut(x, z)) then
			local dx, dz = MapService.heightAt(x + 2, z) - height, MapService.heightAt(x, z + 2) - height
			local slope = math.sqrt(dx * dx + dz * dz) / 2
			if shore < 14 then -- in the shallows or on the shore
				local radius = random:NextNumber(2, 5)
				terrain:FillBall(Vector3.new(x, height + radius * random:NextNumber(0.1, 0.4), z), radius, SURFACES.rock.material)
				placed += 1
			elseif slope > 0.3 and slope < CLIFF_SLOPE and random:NextNumber() < 0.5 then
				-- a ledge: long along the slope's contour, half buried uphill, so it juts out as a shelf
				local along = Vector3.new(-dz, 0, dx).Unit
				local shelf = CFrame.lookAt(Vector3.new(x, height - 0.5, z), Vector3.new(x, height - 0.5, z) + along)
					* CFrame.Angles(random:NextNumber(-0.15, 0.15), 0, random:NextNumber(-0.1, 0.1))
				terrain:FillBlock(shelf, Vector3.new(random:NextNumber(5, 9), random:NextNumber(2.5, 4.5), random:NextNumber(10, 24)), SURFACES.rock.material)
				placed += 1
			elseif slope > 0.15 then
				local radius = random:NextNumber(3, 8)
				terrain:FillBall(Vector3.new(x, height + radius * random:NextNumber(-0.2, 0.3), z), radius, SURFACES.rock.material)
				placed += 1
			end
		end
	end
end

-- The rocks round the lake and a small cave in the cliff behind it.
local function dressLake()
	local terrain = Workspace.Terrain
	local random = Random.new(SEED * 31) -- same rocks on every server
	scatterRocks(random, LAKE_X, LAKE_Z, 40, 200, 70)
	-- the cave: find where the ground behind the lake becomes cliff, then bore in, narrowing and climbing a little
	local mouth = LAKE_X + 60
	while mouth < LAKE_X + 300 and MapService.heightAt(mouth, LAKE_Z) < 24 do
		mouth += 2
	end
	local bore = {}
	for i = 0, 6 do
		local radius = 11 - i * 0.9
		table.insert(bore, { at = Vector3.new(mouth - 8 + i * 7, GROUND + radius * 0.7 + i * 0.8, LAKE_Z + 3 * math.noise(i / 3, SEED)), radius = radius })
	end
	for _, ball in bore do -- a rock shell first, so the mouth reads as a rocky opening, not a hole in the grass
		terrain:FillBall(ball.at, ball.radius + 4, SURFACES.rock.material)
	end
	for _, ball in bore do
		terrain:FillBall(ball.at, ball.radius, Enum.Material.Air)
	end
	-- a few fallen rocks at its mouth
	for _ = 1, 4 do
		local x, z = mouth - random:NextNumber(4, 14), LAKE_Z + random:NextNumber(-10, 10)
		terrain:FillBall(Vector3.new(x, (MapService.heightAt(x, z)), z), random:NextNumber(1.5, 3), SURFACES.rock.material)
	end
	MapService.CaveMouth = Vector3.new(mouth, GROUND, LAKE_Z)
end

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Color, part.Material = name, size, cframe, color, material
	part.Anchored = true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A glowing green chevron lying on the ground at cframe, its tip pointing along cframe's look direction (-Z): a
-- speed lane's arrow, wide across the lane like a conveyor's. Decoration only. A LaneArrow model pivoted at
-- cframe; SpeedPathController slides it forward up to `spacing` (the gap to the next arrow) and back, so the lane's
-- arrows look like they're moving.
local function chevron(cframe: CFrame, spacing: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "LaneArrow"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- both arms or neither, so it moves whole
	model:SetAttribute("Spacing", spacing)
	for _, side in { -1, 1 } do
		local tip, back = cframe * Vector3.new(0, 0, -2), cframe * Vector3.new(side * 3.6, 0, 1.6)
		local arm = makePart("Arrow", Vector3.new(1.3, 0.2, (back - tip).Magnitude + 1.3), CFrame.lookAt((tip + back) / 2, back, cframe.UpVector), Color3.fromRGB(70, 255, 90), Enum.Material.Neon, model)
		arm.CanCollide, arm.CanQuery, arm.CanTouch, arm.CastShadow = false, false, false, false
		arm.Transparency = 0.35
	end
	model.WorldPivot = cframe
	model.Parent = parent
end

local function buildBridge(x: number, direction: number, parent: Instance)
	local model = Instance.new("Model")
	model.Name = `Bridge{x}`
	local wood, dark = Color3.fromRGB(140, 100, 62), Color3.fromRGB(95, 66, 40)
	-- An arch: the deck's top follows a parabola from the path on one bank, ARCH up over mid-river, to the other,
	-- built as straight segments (steepest at the ends, about 20 degrees: walkable).
	local SEGMENTS, half = 16, BRIDGE_LENGTH / 2
	local function deckTop(z: number): Vector3
		return Vector3.new(x, GROUND + 0.3 + ARCH * (1 - (z / half) ^ 2), z)
	end
	-- arrows up and over the arch, the way the lane runs (Config.Bridges)
	for z = -half + 8, half - 8, 6 do
		local at = deckTop(z) + Vector3.new(0, 0.1, 0)
		chevron(CFrame.lookAt(at, deckTop(z + direction) + Vector3.new(0, 0.1, 0)), 6, model)
	end
	for i = 0, SEGMENTS - 1 do
		local from, to = deckTop(-half + i * BRIDGE_LENGTH / SEGMENTS), deckTop(-half + (i + 1) * BRIDGE_LENGTH / SEGMENTS)
		local along = CFrame.lookAt((from + to) / 2, to)
		local length = (to - from).Magnitude + 0.4 -- a little overlap so the joints don't gap
		makePart("Deck", Vector3.new(BRIDGE_WIDTH, 1, length), along * CFrame.new(0, -0.5, 0), wood, Enum.Material.WoodPlanks, model)
		for _, side in { -1, 1 } do
			local offset = side * (BRIDGE_WIDTH / 2 - 0.3)
			makePart("Rail", Vector3.new(0.6, 0.6, length), along * CFrame.new(offset, 3.5, 0), dark, Enum.Material.Wood, model)
			local post = CFrame.new(from + Vector3.new(offset, 1.75, 0))
			makePart("Post", Vector3.new(0.8, 3.5, 0.8), post, dark, Enum.Material.Wood, model)
			if i == SEGMENTS - 1 then
				makePart("Post", Vector3.new(0.8, 3.5, 0.8), CFrame.new(to + Vector3.new(offset, 1.75, 0)), dark, Enum.Material.Wood, model)
			end
		end
	end
	model.Parent = parent
end

local MIST = "rbxasset://textures/particles/smoke_main.dds" -- ships with every client: no upload needed

-- The waterfall at the west end. Water terrain can't flow, so the falling water is Beams: soft-edged ribbons that
-- scroll a cloudy texture downwards (it reads as tumbling white water), bowing out from the lip and widening as
-- they fall, in two layers that move at different speeds so the flow never looks like a repeating pattern. No
-- solid parts, so there are no hard edges or seams. Spray off the lip, foam and a cloud of mist at the bottom.
local function buildWaterfall(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Waterfall"
	local random = Random.new(SEED * 77) -- same falls on every server
	local z = riverZ(FALL_X)
	local lipX = FALL_X - WATER_HALF -- the pool's far edge: the cliff face
	local top, bottom = WATER_LEVEL + FALL_HEIGHT, WATER_LEVEL
	local ribbon = 2 * CHUTE_HALF -- the chute's width: narrower than the pool, like a real plunge falls

	-- the river's own teal where it tips over the lip, breaking to white within the first stretch of the drop
	local WATER_TO_WHITE = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 156, 146)),
		ColorSequenceKeypoint.new(0.14, Color3.fromRGB(212, 234, 232)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 246, 245)),
	})
	local anchor = makePart("Anchor", Vector3.one, CFrame.new(lipX, top, z), Color3.new(), Enum.Material.SmoothPlastic, model)
	anchor.Transparency, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = 1, false, false, false
	-- The falls hang this far out from the face: the terrain face is drawn on a 4-stud grid, so it bulges up to a
	-- cell past its true curve, and a curtain any closer passes through the rock. A short roll of water carries
	-- the stream from the lip out to it.
	local HANG = 5
	local function attachment(at: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Parent = anchor -- before WorldCFrame, which is relative to the parent
		-- X out over the pool (where the beam bows), Y across the falls (the way a fixed beam's width runs)
		a.WorldCFrame = CFrame.fromMatrix(at, Vector3.xAxis, Vector3.zAxis)
		return a
	end
	-- one layer of beams across the ribbon: overlapping, each its own speed, width and bow
	local function layer(count: number, widthTop: number, widthBottom: number, speed: number, transparency: number, out: number, length: number)
		for i = 1, count do
			local across = (i - 0.5) / count - 0.5 -- -0.5 .. 0.5 across the ribbon
			local beam = Instance.new("Beam")
			-- whole beam inside the chute at the top (centres spread over the ribbon less a beam's width)
			beam.Attachment0 = attachment(Vector3.new(lipX + HANG, top - 2.5, z + across * (ribbon - widthTop)))
			beam.Attachment1 = attachment(Vector3.new(lipX + HANG + out + random:NextNumber(0, 2), bottom, z + across * (ribbon - widthTop) * 1.25))
			beam.CurveSize0 = random:NextNumber(0.5, 1.5)
			beam.CurveSize1 = 0
			beam.FaceCamera = false -- fixed in the falls' plane, so it lines up with the chute from every angle
			beam.Segments = 20
			beam.Width0, beam.Width1 = widthTop, widthBottom
			beam.Texture = MIST
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = length * random:NextNumber(0.8, 1.2) -- long: a smooth body; short: broken white streaks
			beam.TextureSpeed = speed * random:NextNumber(0.85, 1.15)
			beam.Color = WATER_TO_WHITE
			beam.LightEmission, beam.LightInfluence = 0.3, 0.7 -- bright enough that the texture's grey reads as foam, not shadow
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, transparency + 0.15), -- thinner as it tips over
				NumberSequenceKeypoint.new(0.15, transparency),
				NumberSequenceKeypoint.new(0.9, transparency),
				NumberSequenceKeypoint.new(1, 0.6), -- lost in the mist at the bottom
			})
			beam.Parent = anchor
		end
	end
	-- the body: one solid beam (no texture) the shape of the falls, so the cloudy texture's thin spots show white
	-- water behind them, not dark rock. Narrower than the textured layers, whose soft edges hide its own.
	local body = Instance.new("Beam")
	body.Attachment0 = attachment(Vector3.new(lipX + HANG, top - 2.5, z))
	body.Attachment1 = attachment(Vector3.new(lipX + HANG + 3, bottom, z))
	body.CurveSize0, body.CurveSize1 = 1, 0
	body.FaceCamera, body.Segments = false, 20
	body.Width0, body.Width1 = ribbon, ribbon + 6
	body.Texture = ""
	body.Color = WATER_TO_WHITE
	body.LightEmission, body.LightInfluence = 0.1, 0.8
	body.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.1, 0.05), NumberSequenceKeypoint.new(1, 0.15) })
	body.Parent = anchor
	-- the roll over the lip: from just under the stream's surface, out and over to where the falls hang, in the
	-- river's teal, solid underneath and with moving water on top, like the falls
	for _, textured in { false, true } do
		local roll = Instance.new("Beam")
		roll.Attachment0 = attachment(Vector3.new(lipX - 3, top - 0.3, z))
		roll.Attachment1 = attachment(Vector3.new(lipX + HANG, top - 2.5, z))
		roll.CurveSize0, roll.CurveSize1 = 4, 0 -- leaves the stream heading out, curls down into the falls
		roll.FaceCamera, roll.Segments = false, 10
		roll.Width0, roll.Width1 = ribbon, ribbon
		roll.Color = ColorSequence.new(Color3.fromRGB(84, 144, 134), Color3.fromRGB(96, 156, 146))
		roll.LightEmission, roll.LightInfluence = 0.1, 0.8
		if textured then
			roll.Texture, roll.TextureMode, roll.TextureLength, roll.TextureSpeed = MIST, Enum.TextureMode.Wrap, 6, 0.9
			roll.Color = ColorSequence.new(Color3.fromRGB(180, 220, 214))
			roll.Transparency = NumberSequence.new(0.6)
		else
			roll.Texture = ""
			roll.Transparency = NumberSequence.new(0.1)
		end
		roll.Parent = anchor
	end
	-- moving water over it, mostly see-through: stacked beams add up their brightness, and fully opaque layers
	-- wash the whole falls out to flat white
	-- the cloud texture is stretched far along each beam (one repeat is 25-60 studs, the beam a few wide), so its
	-- puffs become long vertical streaks, as falling water looks, instead of round blotches
	-- each layer one beam the full width of the falls: side-by-side beams show a seam wherever one ends
	layer(1, ribbon, ribbon + 6, 0.6, 0.55, 3, 60) -- slow
	layer(1, ribbon, ribbon + 6, 1.1, 0.6, 3, 40) -- faster
	layer(1, ribbon, ribbon + 6, 1.8, 0.65, 3, 25) -- fastest

	local function emitter(name: string, size: Vector3, at: Vector3, setup: (ParticleEmitter) -> ())
		local part = makePart(name, size, CFrame.new(at), Color3.new(), Enum.Material.SmoothPlastic, model)
		part.Transparency, part.CanCollide, part.CanQuery, part.CanTouch = 1, false, false, false
		local particles = Instance.new("ParticleEmitter")
		particles.Texture = MIST
		particles.Shape = Enum.ParticleEmitterShape.Box
		particles.Color = ColorSequence.new(Color3.fromRGB(240, 246, 245))
		setup(particles)
		particles.Parent = part
	end
	emitter("Spray", Vector3.new(1, 1, ribbon - 2), Vector3.new(lipX + 2, top, z), function(p)
		p.EmissionDirection = Enum.NormalId.Right -- off the lip; gravity pulls it down the falls
		p.Rate, p.Lifetime, p.Speed = 60, NumberRange.new(1.9, 2.1), NumberRange.new(2, 4)
		p.Acceleration = Vector3.new(0, -45, 0)
		p.Size = NumberSequence.new(2, 4)
		p.Transparency = NumberSequence.new(0.55, 1)
		p.LightEmission = 0.2
	end)
	emitter("Mist", Vector3.new(14, 1, ribbon + 10), Vector3.new(lipX + 8, bottom + 1, z), function(p)
		p.EmissionDirection = Enum.NormalId.Top -- a thick cloud boiling up where the water lands
		p.Rate, p.Lifetime, p.Speed = 45, NumberRange.new(3, 5), NumberRange.new(3, 7)
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 22) })
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		p.RotSpeed = NumberRange.new(-25, 25)
		p.Drag = 1
	end)
	-- foam: flat, ragged white patches where the water lands
	for _ = 1, 9 do
		local size = random:NextNumber(5, 12)
		local foam = makePart(
			"Foam",
			Vector3.new(0.3, size, size * random:NextNumber(0.6, 1)),
			CFrame.new(lipX + random:NextNumber(3, 14), WATER_LEVEL + 0.05, z + random:NextNumber(-ribbon / 2, ribbon / 2))
				* CFrame.Angles(0, random:NextNumber(0, math.pi), math.pi / 2),
			Color3.fromRGB(236, 244, 242),
			Enum.Material.SmoothPlastic,
			model
		)
		foam.Shape = Enum.PartType.Cylinder
		foam.Transparency = random:NextNumber(0.35, 0.6)
		foam.CanCollide, foam.CanQuery, foam.CanTouch, foam.CastShadow = false, false, false, false
	end
	model.Parent = parent
end

-- Tall see-through walls round the valley, a little way up the hills: climbing or swimming out stops there.
local function buildWalls(parent: Instance)
	local minX, maxX = INNER_MIN_X - WALL_MARGIN, INNER_MAX_X + WALL_MARGIN
	local halfZ, height, thick = INNER_HALF_Z + WALL_MARGIN, 600, 4
	local centreX, lengthX = (minX + maxX) / 2, maxX - minX + thick
	local walls = {
		{ Vector3.new(lengthX, height, thick), Vector3.new(centreX, height / 2 - 50, -halfZ) },
		{ Vector3.new(lengthX, height, thick), Vector3.new(centreX, height / 2 - 50, halfZ) },
		{ Vector3.new(thick, height, 2 * halfZ), Vector3.new(minX, height / 2 - 50, 0) },
		{ Vector3.new(thick, height, 2 * halfZ), Vector3.new(maxX, height / 2 - 50, 0) },
	}
	for _, wall in walls do
		local part = makePart("Boundary", wall[1], CFrame.new(wall[2]), Color3.new(), Enum.Material.SmoothPlastic, parent)
		part.Transparency, part.CanQuery, part.CanTouch, part.CastShadow = 1, false, false, false
	end
end

-- Trees on the hills for the look of the valley: not choppable, not on any plot.
local function plantHills(parent: Instance)
	local templates = ServerStorage:FindFirstChild("TreeModels")
	local kinds = if templates then templates:GetChildren() else {}
	table.sort(kinds, function(a, b)
		return a.Name < b.Name
	end)
	if #kinds == 0 then
		return
	end
	local random = Random.new(SEED * 1000)
	local function place(x: number, z: number, height: number, tall: number, sink: number): boolean
		local template = kinds[random:NextInteger(1, #kinds)]
		if not template:IsA("Model") then
			return false
		end
		local tree = template:Clone()
		local _, size = tree:GetBoundingBox()
		tree:ScaleTo(tall / size.Y)
		tree:PivotTo(CFrame.new(x, height - sink, z) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
		for _, part in tree:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			end
		end
		-- an invisible trunk, as on the plots' trees, so players and animals go round it, not through it
		local trunkHeight, trunkWidth = tall * 0.5, math.max(1.5, tall * 0.055)
		local trunk = Instance.new("Part")
		trunk.Name = "Trunk"
		trunk.Size = Vector3.new(trunkWidth, trunkHeight, trunkWidth)
		trunk.CFrame = CFrame.new(x, height - sink + trunkHeight / 2, z)
		trunk.Anchored, trunk.Transparency, trunk.CanTouch, trunk.CastShadow = true, 1, false, false
		trunk.Parent = tree
		tree.Parent = parent
		return true
	end
	-- over every hill out to the crests and round the lake, in woods and clearings (a noise mask), never on
	-- bare cliffs or the falls' face
	local minX, maxX, halfZ = mapBounds()
	local fallZ = riverZ(FALL_X)
	local planted, tries = 0, 0
	while planted < SCENERY_TREES and tries < SCENERY_TREES * 30 do
		tries += 1
		local x, z = random:NextNumber(minX + 20, maxX - 20), random:NextNumber(-halfZ + 20, halfZ - 20)
		local height, shore = MapService.heightAt(x, z)
		local wooded = math.noise(x / 110, z / 110, SEED + 20) > -0.15
		local onFalls = x > FALL_X - 60 and x < FALL_X + 10 and math.abs(z - fallZ) < 40
		-- nor on the plateau or in front of it, where they'd hide the data centre
		local hidesLandmark = x > PLATEAU.minX - 10 and x < FALL_X - 20 and math.abs(z) < PLATEAU.halfZ + 10
		if height > 8 and shore > BANK and wooded and not onFalls and not hidesLandmark then
			local slope = math.max(math.abs(MapService.heightAt(x + 3, z) - height), math.abs(MapService.heightAt(x, z + 3) - height)) / 3
			if slope < 1.6 and place(x, z, height, random:NextNumber(28, 48), 1 + slope * 2) then -- sunk more on slopes
				planted += 1
			end
		end
	end
	-- low shrubs down the plateau's slopes: small, so they soften it without hiding the data centre
	local shrubs = 0
	for _ = 1, 2000 do
		local x, z = random:NextNumber(PLATEAU.minX, PLATEAU.maxX + 50), random:NextNumber(-PLATEAU.halfZ - 60, PLATEAU.halfZ + 60)
		local height, shore = MapService.heightAt(x, z)
		local plateau = onPlateau(x, z)
		if plateau > 0.05 and plateau < 0.85 and shore > 10 and place(x, z, height, random:NextNumber(7, 15), 1.5) then
			shrubs += 1
			if shrubs == 45 then
				break
			end
		end
	end
	-- a small cluster on the lake's island
	for i = 1, 3 do
		local x, z = ISLAND.X + (i - 2) * 5, ISLAND.Y + random:NextNumber(-3, 3)
		place(x, z, (MapService.heightAt(x, z)), random:NextNumber(18, 26), 1)
	end
end

-- Builds the whole map. Call once, before PlotService.init. Yields for a few frames while writing terrain.
function MapService.build()
	-- Zoomed out further, the camera could rise over the hills and see where the map ends.
	StarterPlayer.CameraMaxZoomDistance = CAMERA_MAX_ZOOM
	for _, player in Players:GetPlayers() do
		player.CameraMaxZoomDistance = CAMERA_MAX_ZOOM
	end
	-- The template's baseplate and default spawn: players start on their own plot (PlotService), not here.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	writeTerrain()
	dressLake()
	local fallZ = riverZ(FALL_X)
	scatterRocks(Random.new(SEED * 53), FALL_X, fallZ, 30, 170, 60, function(x, z) -- round the falls, but not on its
		return (x > FALL_X - 60 and math.abs(z - fallZ) < 45) or onPlateau(x, z) > 0 -- face, where they'd show through the curtain
	end)
	-- fallen boulders and shelves down the plateau's slopes, clear of the stream
	scatterRocks(Random.new(SEED * 59), PLATEAU.maxX + 10, 0, 4, 175, 55, function(x, z)
		local plateau = onPlateau(x, z)
		return x < PLATEAU.maxX - 40 or plateau > 0.9 or plateau < 0.03 or math.abs(z - fallZ) < 24
	end)
	-- a flat-topped rock in the stream just back from the lip, for the rich guy, and one beside it for his staff
	local perch = Vector3.new(FALL_X - WATER_HALF - 20, WATER_LEVEL + FALL_HEIGHT + 4, fallZ)
	Workspace.Terrain:FillCylinder(CFrame.new(perch - Vector3.new(0, 14, 0)), 28, 14, SURFACES.rock.material)
	Workspace.Terrain:FillCylinder(CFrame.new(perch + Vector3.new(-6, -10, 26)), 20, 6, SURFACES.rock.material)

	local map = Instance.new("Folder")
	map.Name = "Map"
	for _, bridge in Config.Bridges do
		buildBridge(bridge.x, bridge.z, map)
	end
	-- the speed paths' arrows: east along the north bank, west along the south (Config.LaneDirection)
	local arrows = Instance.new("Folder")
	arrows.Name = "LaneArrows"
	for _, side in { -1, 1 } do
		for x = PATH_X[1] + 10, PATH_X[2] - 10, 7 do
			local at = Vector3.new(x, GROUND + 0.1, side * PATH_Z)
			chevron(CFrame.lookAt(at, at + Vector3.new(-side, 0, 0)), 7, arrows)
		end
	end
	arrows.Parent = map
	buildWaterfall(map)
	local hub = makePart("HubLanding", Vector3.new(4, 1, 4), CFrame.new(HUB), Color3.new(), Enum.Material.SmoothPlastic, map)
	hub.Transparency, hub.CanCollide, hub.CanQuery, hub.CanTouch = 1, false, false, false -- a marker for the hub, later
	buildWalls(map)
	local scenery = Instance.new("Folder")
	scenery.Name = "Scenery"
	scenery.Parent = map
	plantHills(scenery)
	LandmarkService.buildDataCentre(Vector3.new(PLATEAU.maxX - 12, PLATEAU.height, 0), map)
	map.Parent = Workspace
	task.spawn(LandmarkService.buildRichGuy, perch + Vector3.new(0, 2, 0), map) -- fetched from Roblox: nothing waits for him
end

return MapService
