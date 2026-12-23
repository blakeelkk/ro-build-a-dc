--!strict
-- WildlifeService: puts the forest's animals (ServerStorage.AnimalModels, built by tools/blender/models/animals.py)
-- into Workspace.Map.Wildlife once the map is built, from a fixed seed, so every server has the same herds.
-- Ground animals live round the valley (on the hills, by the river, in the hub's meadow, across the plots), never
-- on a speed path or in the water. Owls come out at night only: at dusk they appear perched on top of trees
-- anywhere (the hills' and the plots' forests), and at dawn they go; an owl whose tree is chopped flies off. Each model carries how it moves
-- (attributes Speed, Radius, Hop, Flies) and the client's WildlifeController walks, animates and voices it; the
-- server never moves them, so they cost no network. Body and head collide, so players bump into them; nothing
-- queries them, so they never get in the way of placing a rack or chopping.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DataCenterConfig)
local HubService = require(script.Parent.HubService)
local MapService = require(script.Parent.MapService)

local WildlifeService = {}

-- count, walking speed (studs/s), how far from home it wanders, hop height (0: walks)
local SPECIES = {
	Moose = { count = 4, speed = 4, radius = 40, hop = 0 },
	Bear = { count = 3, speed = 3.5, radius = 35, hop = 0 },
	Deer = { count = 8, speed = 6, radius = 45, hop = 0 },
	Boar = { count = 5, speed = 4.5, radius = 30, hop = 0 },
	Wolf = { count = 5, speed = 7, radius = 50, hop = 0 },
	Fox = { count = 6, speed = 6, radius = 30, hop = 0 },
	Raccoon = { count = 6, speed = 3, radius = 20, hop = 0 },
	Rabbit = { count = 10, speed = 5, radius = 18, hop = 0.8 },
	Squirrel = { count = 8, speed = 5, radius = 14, hop = 0.5 },
}
local OWLS = 16 -- out each night, on random trees
local OWL_CHECK = 5 -- seconds between looks at the clock and the owls' trees
local SEED = 4242
local SPREAD = 120 -- how far up the hills, past the valley floor, ground animals may live
local MAX_HEIGHT = 70
local MAX_SLOPE = 0.8 -- rise per stud: gentle ground only, so a walk never climbs a cliff

-- True if (x, z) is a good place for a ground animal: dry land on a gentle slope, off the speed paths.
-- Plots are fine: animals may wander through them, and turn away from players, racks and trunks there.
function WildlifeService.goodSpot(x: number, z: number): boolean
	local height, shore = MapService.heightAt(x, z)
	local inSquare = Vector2.new(x - MapService.HubOrigin.X, z - MapService.HubOrigin.Z).Magnitude < HubService.Radius + 4
	if shore < 6 or height > MAX_HEIGHT or MapService.onPath(x, z) or inSquare then
		return false
	end
	local slope = math.max(math.abs(MapService.heightAt(x + 4, z) - height), math.abs(MapService.heightAt(x, z + 4) - height)) / 4
	return slope <= MAX_SLOPE
end

-- How far an animal at home may wander, up to radius: shrunk until a ring of points round home, at the radius and
-- halfway in, is all good ground, so its walks stay off the river and the paths.
function WildlifeService.roamRadius(home: Vector3, radius: number): number
	while radius > 3 do
		local clear = true
		for i = 0, 15 do
			local angle = i * math.pi / 8
			local r = if i % 2 == 0 then radius else radius / 2
			if not WildlifeService.goodSpot(home.X + math.cos(angle) * r, home.Z + math.sin(angle) * r) then
				clear = false
				break
			end
		end
		if clear then
			return radius
		end
		radius *= 0.7
	end
	return 0 -- hemmed in: it stands and looks about
end

-- A random good spot near the valley, or nil after many tries.
function WildlifeService.pickSpot(random: Random): Vector3?
	for _ = 1, 200 do
		local x = random:NextNumber(MapService.InnerMinX - SPREAD, MapService.InnerMaxX + SPREAD)
		local z = random:NextNumber(-MapService.InnerHalfZ - SPREAD, MapService.InnerHalfZ + SPREAD)
		if WildlifeService.goodSpot(x, z) then
			return Vector3.new(x, (MapService.heightAt(x, z)), z)
		end
	end
	return nil
end

-- Moves a template's pivot to its feet (the bottom of its box, under the body), so an animal placed at the
-- ground's height stands on it. The imported templates have their pivot at the body's centre.
local function pivotAtFeet(template: Model)
	local body = template.PrimaryPart
	if body then
		local box, size = template:GetBoundingBox()
		local feet = CFrame.new(body.Position.X, box.Position.Y - size.Y / 2, body.Position.Z)
		body.PivotOffset = body.CFrame:ToObjectSpace(feet)
	end
end

type Perch = { tree: Model, top: Vector3, reach: number, height: number }
local CELL = 32 -- studs: the grid the perches are filed in, wider than any canopy

local function cellKey(x: number, z: number): string
	return `{math.floor(x / CELL)},{math.floor(z / CELL)}`
end

-- Every tree an owl could sit on (the hills' scenery and the plots' forests), with the top of its canopy, how far
-- the canopy reaches out and the tree's height, filed in a grid by where its top is.
local function trees(map: Instance): ({ Perch }, { [string]: { Perch } })
	local models = {}
	local scenery = map:FindFirstChild("Scenery")
	for _, tree in if scenery then scenery:GetChildren() else {} do
		table.insert(models, tree)
	end
	for _, forest in Workspace:GetDescendants() do
		if forest:IsA("Folder") and (forest.Name == "Forest" or forest.Name == "WildForest") then
			for _, tree in forest:GetChildren() do
				table.insert(models, tree)
			end
		end
	end
	local found, grid = {}, {}
	for _, tree in models do
		if tree:IsA("Model") then
			local box, size = tree:GetBoundingBox()
			local top = Vector3.new(box.Position.X, box.Position.Y + size.Y / 2, box.Position.Z)
			local perch = { tree = tree, top = top, reach = math.max(size.X, size.Z) / 2, height = size.Y }
			table.insert(found, perch)
			local key = cellKey(top.X, top.Z)
			grid[key] = grid[key] or {}
			table.insert(grid[key], perch)
		end
	end
	return found, grid
end

-- Where an owl can stand on a tree: the highest point of its leaves (a voxel canopy's top block is rarely over
-- the middle of its box), found by a grid of rays down over it, if the owl there is in the open: rays from where
-- its body would be (up, out to each side, and up at 45 degrees) hit no leaves of this tree or any near it. Nil
-- if there's no such spot. The hills' trees aren't queryable (so rays and placement checks pass them): for a moment they are.
local function perchPoint(perch: Perch, grid: { [string]: { Perch } }): Vector3?
	local near = {}
	local cx, cz = math.floor(perch.top.X / CELL), math.floor(perch.top.Z / CELL)
	for gx = cx - 1, cx + 1 do
		for gz = cz - 1, cz + 1 do
			for _, other in grid[`{gx},{gz}`] or {} do
				table.insert(near, other.tree)
			end
		end
	end
	local hidden = {}
	for _, tree in near do
		for _, part in tree:GetDescendants() do
			if part:IsA("BasePart") and not part.CanQuery then
				part.CanQuery = true
				table.insert(hidden, part)
			end
		end
	end
	local own = RaycastParams.new()
	own.FilterType = Enum.RaycastFilterType.Include
	own.FilterDescendantsInstances = { perch.tree }
	local best: Vector3? = nil
	local step = perch.reach * 0.3
	for i = -2, 2 do
		for j = -2, 2 do
			local from = perch.top + Vector3.new(i * step, 5, j * step)
			local hit = Workspace:Raycast(from, Vector3.new(0, -perch.height, 0), own)
			if hit and hit.Instance.Name ~= "Trunk" and (not best or hit.Position.Y > best.Y) then
				best = hit.Position
			end
		end
	end
	if best then
		local leaves = RaycastParams.new()
		leaves.FilterType = Enum.RaycastFilterType.Include
		leaves.FilterDescendantsInstances = near
		local body = best + Vector3.new(0, 1.2, 0)
		-- up, out to each side, and up at 45 degrees each way: in the open, not in leaves or down a gap between
		-- taller canopies, so players can see it
		for _, way in {
			Vector3.new(0, 30, 0),
			Vector3.new(2.5, 0, 0),
			Vector3.new(-2.5, 0, 0),
			Vector3.new(0, 0, 2.5),
			Vector3.new(0, 0, -2.5),
			Vector3.new(12, 12, 0),
			Vector3.new(-12, 12, 0),
			Vector3.new(0, 12, 12),
			Vector3.new(0, 12, -12),
		} do
			if Workspace:Raycast(body, way, leaves) then
				best = nil -- in among leaves
				break
			end
		end
	end
	for _, part in hidden do
		part.CanQuery = false
	end
	return best
end

-- Owls out from dusk to dawn: each on top of a random tree, gone when its tree is chopped (another comes) or the sun
-- is up.
local function owlWatch(template: Model, folder: Folder, map: Instance)
	local random = Random.new()
	local perched: { [Model]: Model } = {} -- owl -> its tree
	local count = 0
	while true do
		task.wait(OWL_CHECK) -- first, so the plots' forests are planted before the first night's owls look for trees
		local night = Config.IsNight(Config.ClockTimeAt(Workspace:GetServerTimeNow()))
		for owl, tree in perched do
			if not night or not tree:IsDescendantOf(Workspace) then
				owl:Destroy()
				perched[owl] = nil
				count -= 1
			end
		end
		if night and count < OWLS then -- dusk, or a perch was chopped: top up
			local candidates, grid = trees(map)
			local taken = {}
			for _, tree in perched do
				taken[tree] = true
			end
			local placed = 0
			while count + placed < OWLS and #candidates > 0 do
				local perch = table.remove(candidates, random:NextInteger(1, #candidates)) :: Perch
				local at = if taken[perch.tree] then nil else perchPoint(perch, grid)
				if not at then
					continue
				end
				placed += 1
				local tree = perch.tree
				local owl = template:Clone()
				owl.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
				owl:PivotTo(CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
				owl:SetAttribute("Speed", 0)
				owl:SetAttribute("Radius", 0)
				owl:SetAttribute("Hop", 0)
				owl:SetAttribute("Flies", true)
				owl.Parent = folder
				perched[owl] = tree
			end
			count += placed
		end
	end
end

function WildlifeService.populate()
	local templates = ServerStorage:FindFirstChild("AnimalModels")
	local map = Workspace:FindFirstChild("Map")
	if not templates or not map then
		return
	end
	for _, template in templates:GetChildren() do
		if template:IsA("Model") then
			pivotAtFeet(template)
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Wildlife"
	local random = Random.new(SEED)
	local names = {}
	for name in SPECIES do
		table.insert(names, name)
	end
	table.sort(names) -- the same order on every server, so the seed gives the same herds
	for _, name in names do
		local kind = SPECIES[name]
		local template = templates:FindFirstChild(name)
		if template and template:IsA("Model") then
			for _ = 1, kind.count do
				local at = WildlifeService.pickSpot(random)
				if at then
					local animal = template:Clone()
					animal.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- arrives whole, or not at all
					animal:PivotTo(CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
					animal:SetAttribute("Speed", kind.speed)
					animal:SetAttribute("Radius", WildlifeService.roamRadius(at, kind.radius))
					animal:SetAttribute("Hop", kind.hop)
					animal.Parent = folder
				end
			end
		end
	end
	folder.Parent = map
	local owl = templates:FindFirstChild("Owl")
	if owl and owl:IsA("Model") then
		task.spawn(owlWatch, owl, folder, map)
	end
end

return WildlifeService
