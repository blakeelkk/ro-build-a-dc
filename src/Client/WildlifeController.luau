--!strict
-- WildlifeController: brings the forest's animals to life (Workspace.Map.Wildlife, placed by WildlifeService), on
-- each client, so it's smooth and costs no network; players may see an animal in slightly different places,
-- which doesn't matter for scenery.
-- - Wandering: each animal strolls to a random spot within Radius of where the server put it, following the
--   ground, rests, and picks again. A short sphere check ahead turns it away from players, racks, trunks and
--   other things in its way, so it never walks through them (they can still walk across plots).
-- - Animation: the models are jointed (ServerStorage.AnimalModels: a Body plus LegFL/LegFR/LegBL/LegBR, Head,
--   Tail, WingL/WingR, each with a "Joint" attachment; parts with Follow = "Head" move with the head). Walking
--   swings the legs in diagonal pairs and nods the head; idling lowers grazers' heads, looks about and flicks
--   tails; hoppers (Hop > 0) bounce. Only animals near the camera are animated; the rest just move.
-- - Owls (Flies): perched, they turn their heads; now and then they take off, circle their tree flapping, and land.
-- - Calls: now and then an animal near the camera makes its noise (free Creator Store sounds), in the Animals
--   sound group, so the settings menu's Animals slider sets their volume (AudioController).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent.AudioController)

local WildlifeController = {}

local ANIMATE_RANGE = 160 -- studs from the camera
local CALL_RANGE = 90
-- sound id, playback speed (pitch), volume
local CALLS: { [string]: { id: string, speed: number, volume: number } } = {
	Moose = { id = "9113630441", speed = 0.8, volume = 0.8 }, -- Pro Sound Effects: bull bellow
	Bear = { id = "9120038597", speed = 0.8, volume = 0.8 }, -- guttural growl
	Deer = { id = "335349790", speed = 1.15, volume = 0.4 }, -- elk bugle
	Boar = { id = "9117352464", speed = 1, volume = 0.6 }, -- pig grunts
	Wolf = { id = "9120790529", speed = 1, volume = 0.6 }, -- howl
	Owl = { id = "9117181540", speed = 1, volume = 0.6 }, -- hooting
	Fox = { id = "9113950627", speed = 1.25, volume = 0.5 }, -- coyote yips, higher
	Squirrel = { id = "9117008419", speed = 1.2, volume = 0.4 }, -- squeaky chatter
	Raccoon = { id = "9117006460", speed = 0.75, volume = 0.4 }, -- chitter, lower
	Rabbit = { id = "9119235894", speed = 1.3, volume = 0.25 }, -- soft squeak
}
local GRAZERS = { Moose = true, Deer = true, Rabbit = true, Boar = true }

type Limb = { part: BasePart, rest: CFrame, joint: CFrame, side: number }
type Animal = {
	body: BasePart,
	bodyFromPivot: CFrame,
	limbs: { [string]: Limb },
	followers: { Limb },
	home: Vector3,
	target: Vector3?,
	rest: number,
	yaw: number,
	pitch: number, -- tilted to the slope it stands on
	phase: number, -- walk cycle
	clock: number, -- idle time, for idle motions
	moving: number, -- 0 standing .. 1 walking, eased
	height: number,
	halfLength: number,
	radius: number,
	nextCall: number,
	nextCheck: number,
	flight: number?, -- owls: seconds into a flight
	call: Sound?,
}

local animals: { [Model]: Animal } = {}
local random = Random.new()
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { Workspace.Terrain }
local blocking = RaycastParams.new()
blocking.FilterType = Enum.RaycastFilterType.Exclude

local function track(model: Instance)
	if not model:IsA("Model") or animals[model] or not model.PrimaryPart then
		return
	end
	local body = model.PrimaryPart :: BasePart
	local pivot = model:GetPivot()
	local _, yaw = pivot:ToOrientation()
	local limbs, followers = {}, {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= body then
			local joint = part:FindFirstChild("Joint")
			local limb = {
				part = part,
				rest = body.CFrame:ToObjectSpace(part.CFrame),
				joint = if joint and joint:IsA("Attachment") then joint.CFrame else CFrame.identity,
				side = if body.CFrame:PointToObjectSpace(part.Position).X > 0 then 1 else -1,
			}
			if part:GetAttribute("Follow") then
				table.insert(followers, limb)
			else
				limbs[part.Name] = limb
			end
		end
	end
	local _, size = model:GetBoundingBox()
	local call: Sound? = nil
	local sound = CALLS[model.Name]
	if sound then
		call = Instance.new("Sound")
		call.SoundId = "rbxassetid://" .. sound.id
		call.PlaybackSpeed, call.Volume = sound.speed, sound.volume
		call.RollOffMaxDistance, call.RollOffMinDistance = CALL_RANGE, 8
		call.SoundGroup = AudioController.groups.animals -- the settings menu's Animals volume
		call.Parent = body
	end
	animals[model] = {
		body = body,
		bodyFromPivot = pivot:ToObjectSpace(body.CFrame),
		limbs = limbs,
		followers = followers,
		home = pivot.Position,
		target = nil,
		rest = if model:GetAttribute("Flies") then random:NextNumber(8, 30) else random:NextNumber(0, 4),
		yaw = yaw,
		pitch = 0,
		phase = random:NextNumber(0, 6),
		clock = random:NextNumber(0, 100),
		moving = 0,
		height = size.Y,
		halfLength = math.max(size.X, size.Z) / 2,
		radius = math.max(0.4, math.min(size.X, size.Z) * 0.35),
		nextCall = random:NextNumber(5, 30),
		nextCheck = 0,
		flight = nil,
		call = call,
	}
end

-- The ground's height under (x, z) and whether it's water, or nil if the terrain there hasn't streamed in.
local function groundAt(x: number, z: number, from: number): (number?, boolean)
	local hit = Workspace:Raycast(Vector3.new(x, from + 40, z), Vector3.new(0, -160, 0), ground)
	return hit and hit.Position.Y, hit ~= nil and hit.Material == Enum.Material.Water
end

-- A limb's turn about its joint, as a change in the body's frame.
local function turned(limb: Limb, rotation: CFrame): CFrame
	return limb.rest * limb.joint * rotation * limb.joint:Inverse() * limb.rest:Inverse()
end

-- Places the body at pivot, then every limb from the body: legs, head (with its followers), tail and wings.
local function pose(model: Model, animal: Animal, pivot: CFrame, near: boolean)
	local body = pivot * animal.bodyFromPivot
	animal.body.CFrame = body
	local walk, swing = animal.moving, math.sin(animal.phase)
	local t = animal.clock
	local headTurn = CFrame.identity
	for name, limb in animal.limbs do
		local rotation = CFrame.identity
		if near then
			if string.sub(name, 1, 3) == "Leg" then
				local diagonal = (name == "LegFL" or name == "LegBR") and 1 or -1
				rotation = CFrame.Angles(swing * 0.55 * walk * diagonal, 0, 0)
			elseif name == "Head" then
				local graze = if GRAZERS[model.Name] then math.clamp(math.sin(t * 0.25) * 2 - 1, 0, 1) * 0.6 else 0
				local look = math.sin(t * 0.4) * 0.45 * (1 - walk)
				local nod = math.sin(animal.phase * 2) * 0.06 * walk
				rotation = CFrame.Angles(-graze * (1 - walk) + nod, look, 0)
				headTurn = rotation
			elseif name == "Tail" then
				rotation = CFrame.Angles(0, math.sin(t * (2 + walk * 4)) * (0.25 + 0.15 * walk), 0)
			elseif name == "WingL" or name == "WingR" then
				local flap = if animal.flight then math.sin(t * 14) * 0.9 + 0.3 else 0
				rotation = CFrame.Angles(0, 0, flap * limb.side)
			end
		end
		limb.part.CFrame = body * turned(limb, rotation) * limb.rest
	end
	local head = animal.limbs.Head
	for _, follower in animal.followers do
		follower.part.CFrame = body * (if head then turned(head, headTurn) else CFrame.identity) * follower.rest
	end
end

-- Owls: perched most of the time; now and then a lap round the tree, flapping, back to the perch.
local function fly(model: Model, animal: Animal, dt: number, near: boolean)
	local flight = animal.flight
	if not flight then
		animal.rest -= dt
		if animal.rest <= 0 then
			animal.flight = 0 -- take off
		elseif near then
			pose(model, animal, CFrame.new(animal.home) * CFrame.Angles(0, animal.yaw, 0), true)
		end
		return
	end
	flight += dt
	animal.flight = flight
	local LAP, RADIUS, CLIMB = 14, 26, 9
	if flight >= LAP then
		animal.flight = nil
		animal.rest = random:NextNumber(15, 45)
		pose(model, animal, CFrame.new(animal.home) * CFrame.Angles(0, animal.yaw, 0), near)
		return
	end
	local a = flight / LAP * 2 * math.pi
	local rise = math.sin(flight / LAP * math.pi) -- up from the perch and back down
	local centre = animal.home + Vector3.new(-RADIUS, 0, 0) -- the lap starts and ends at the perch
	local at = centre + Vector3.new(math.cos(a) * RADIUS, rise * CLIMB, math.sin(a) * RADIUS)
	local floor = groundAt(at.X, at.Z, at.Y)
	if floor and at.Y < floor + 6 then
		at = Vector3.new(at.X, floor + 6, at.Z) -- clear of the hillside
	end
	animal.yaw = math.atan2(math.sin(a), -math.cos(a)) -- facing along the circle (models face -Z)
	pose(model, animal, CFrame.new(at) * CFrame.Angles(0, animal.yaw, 0), near)
end

local function walk(model: Model, animal: Animal, dt: number, near: boolean)
	local speed = model:GetAttribute("Speed") :: number? or 0
	local radius = model:GetAttribute("Radius") :: number? or 0
	local at = model:GetPivot().Position
	local function stand()
		animal.moving = math.max(0, animal.moving - dt * 3)
		if near then
			pose(model, animal, CFrame.new(at) * CFrame.Angles(0, animal.yaw, 0) * CFrame.Angles(animal.pitch, 0, 0), true)
		end
	end
	if animal.rest > 0 or speed <= 0 or radius <= 0 then
		animal.rest -= dt
		if speed > 0 and radius <= 0 and animal.rest <= 0 then
			animal.yaw += random:NextNumber(-1.2, 1.2) -- hemmed in: it turns about where it stands
			animal.rest = random:NextNumber(3, 8)
		end
		stand()
		return
	end
	local target = animal.target
	if not target then
		local angle, distance = random:NextNumber(0, 2 * math.pi), random:NextNumber(radius * 0.3, radius)
		target = animal.home + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		animal.target = target
	end
	local flat = Vector3.new(target.X - at.X, 0, target.Z - at.Z)
	if flat.Magnitude < 1 then
		animal.target = nil
		animal.rest = random:NextNumber(3, 9)
		stand()
		return
	end
	local direction = flat.Unit
	animal.nextCheck -= dt
	if animal.nextCheck <= 0 then
		animal.nextCheck = 0.15
		-- something in the way (a player, a rack, a trunk)? stop and go another way
		local from = at + Vector3.new(0, math.max(animal.height * 0.5, animal.radius + 0.2), 0)
		if Workspace:Spherecast(from, animal.radius, direction * (animal.halfLength + 1.5), blocking) then
			animal.target = nil
			animal.rest = random:NextNumber(1, 3)
			stand()
			return
		end
	end
	local move = direction * math.min(speed * dt, flat.Magnitude)
	local x, z = at.X + move.X, at.Z + move.Z
	local y, wet = groundAt(x, z, at.Y)
	if not y then
		return -- no ground streamed in here yet: wait
	end
	if wet or y < at.Y - 6 or y > at.Y + 6 then
		animal.target = nil -- water, a drop or a cliff ahead: turn back another way
		stand()
		return
	end
	animal.moving = math.min(1, animal.moving + dt * 3)
	animal.phase += speed * dt * (2 * math.pi) / math.max(1, animal.height * 0.9) -- strides scale with the animal
	local hop = model:GetAttribute("Hop") :: number? or 0
	local lift = if hop > 0 then math.abs(math.sin(animal.phase)) * hop else 0
	animal.yaw = math.atan2(-move.X, -move.Z) -- models face -Z
	if near then
		-- on a slope, tilt to it and stand on the higher of the middle and the two ends' average, so neither the
		-- front nor the back legs sink into the hill
		local reach = animal.halfLength * 0.7
		local front = groundAt(x + direction.X * reach, z + direction.Z * reach, y)
		local back = groundAt(x - direction.X * reach, z - direction.Z * reach, y)
		if front and back then
			animal.pitch = math.clamp(math.atan2(front - back, 2 * reach), -0.6, 0.6)
			y = math.max(y, (front + back) / 2)
		end
	end
	pose(model, animal, CFrame.new(x, y + lift, z) * CFrame.Angles(0, animal.yaw, 0) * CFrame.Angles(animal.pitch, 0, 0), near)
end

local function call(animal: Animal, dt: number, distance: number)
	animal.nextCall -= dt
	if animal.nextCall <= 0 then
		animal.nextCall = random:NextNumber(12, 40)
		if animal.call and distance < CALL_RANGE then
			animal.call:Play()
		end
	end
end

function WildlifeController.start()
	task.spawn(function()
		local map = Workspace:WaitForChild("Map", 60)
		local wildlife = map and map:WaitForChild("Wildlife", 60)
		if not wildlife then
			return
		end
		blocking.FilterDescendantsInstances = { Workspace.Terrain, wildlife }
		for _, model in wildlife:GetChildren() do
			track(model)
		end
		wildlife.ChildAdded:Connect(track)
		wildlife.ChildRemoved:Connect(function(model)
			animals[model :: Model] = nil
		end)
		RunService.Heartbeat:Connect(function(dt)
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			for model, animal in animals do
				if animal.body.Parent then -- nil while streamed out
					animal.clock += dt
					local distance = (animal.body.Position - eye).Magnitude
					local near = distance < ANIMATE_RANGE
					if model:GetAttribute("Flies") then
						fly(model, animal, dt, near)
					else
						walk(model, animal, dt, near)
					end
					call(animal, dt, distance)
				end
			end
		end)
	end)
end

return WildlifeController
