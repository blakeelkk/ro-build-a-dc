--!strict
-- LandmarkService: what players look up at, west past the waterfall: a huge futuristic data centre on a plateau
-- cut into the hill behind it, and the rich guy, a giant, on a rock in the stream above the falls. MapService
-- builds the land and says where they go. Scenery only, beyond the walls: nobody can reach them, and nothing
-- collides. The client's SkylineController animates the data centre. They face the valley (+X). Made of plain parts and Roblox's own catalogue items: no uploads.

local Players = game:GetService("Players")

local Log = require(script.Parent.Parent.Log)

local LandmarkService = {}

local DARK, PANEL, TRIM = Color3.fromRGB(30, 33, 44), Color3.fromRGB(122, 130, 146), Color3.fromRGB(58, 64, 82)
local WHITE, CYAN, GOLD = Color3.fromRGB(225, 240, 255), Color3.fromRGB(60, 215, 255), Color3.fromRGB(255, 190, 50)
local SOLAR = Color3.fromRGB(34, 62, 120)

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cframe, color, material
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CastShadow = material ~= Enum.Material.Neon
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- The data centre. origin: the middle of its front edge, on the ground. In here a place is (back, up, across):
-- studs behind the front edge, above the ground and along the front.
function LandmarkService.buildDataCentre(origin: Vector3, parent: Instance)
	local model = Instance.new("Model")
	model.Name = "DataCentre"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- never half a building

	local function at(back: number, up: number, across: number): Vector3
		return origin + Vector3.new(-back, up, across)
	end
	-- a box standing on `up`, its front face `back` studs behind the front edge
	local function box(name: string, back: number, up: number, across: number, depth: number, height: number, width: number, color: Color3, material: Enum.Material?): Part
		return part(model, name, Vector3.new(depth, height, width), CFrame.new(at(back + depth / 2, up + height / 2, across)), color, material or Enum.Material.SmoothPlastic)
	end
	-- a light the client changes, by its tag
	local function lit(light: Part, tag: string)
		light:SetAttribute("Lit", light.Color)
		light:AddTag(tag)
	end
	-- a light strip on a front face, through { up, across } points: straight runs with kinks, like a circuit board
	local function trace(back: number, points: { { number } }, color: Color3)
		for i = 1, #points - 1 do
			local from, to = at(back, points[i][1], points[i][2]), at(back, points[i + 1][1], points[i + 1][2])
			lit(part(model, "Trace", Vector3.new(0.8, 1.3, (to - from).Magnitude + 1), CFrame.lookAt((from + to) / 2, to, Vector3.xAxis) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon), "SkylineLine")
		end
	end
	-- turn: how fast it spins (radians a second), with four gaps so the spin shows; 0 is a whole ring that rides the core
	local function ring(centre: CFrame, radius: number, thick: number, color: Color3, turn: number)
		local SIDES = 28
		for i = 1, SIDES do
			if turn ~= 0 and i % 7 == 0 then
				continue
			end
			local length = 2 * radius * math.tan(math.pi / SIDES) + 0.3
			local side = part(model, "Ring", Vector3.new(thick, thick, length), centre * CFrame.Angles(0, i * 2 * math.pi / SIDES, 0) * CFrame.new(radius, 0, 0), color, Enum.Material.Neon)
			side:SetAttribute("Home", side.CFrame)
			side:SetAttribute("Centre", centre)
			side:SetAttribute("Turn", turn)
			side:AddTag("SkylineRing")
		end
	end
	local function cylinder(name: string, back: number, up: number, height: number, diameter: number, color: Color3, material: Enum.Material): Part
		local c = part(model, name, Vector3.new(height, diameter, diameter), CFrame.new(at(back, up + height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material)
		c.Shape = Enum.PartType.Cylinder
		return c
	end

	-- the podium, with a line of light round its lip
	box("Podium", 0, -6, 0, 108, 11, 240, TRIM)
	box("PodiumLight", -0.4, 3.4, 0, 0.8, 1.2, 240, CYAN, Enum.Material.Neon)

	for _, side in { -1, 1 } do
		-- a wing: a dark hall with pale panels between fins, lit from below, and the light traces up it
		box("Hall", 10, 5, side * 60, 88, 48, 76, DARK)
		box("HallRoof", 8, 53, side * 60, 92, 3, 80, TRIM)
		box("HallLight", 7.6, 54, side * 60, 0.8, 1.2, 80, WHITE, Enum.Material.Neon)
		for i = 0, 3 do
			local across = side * (32 + i * 18.5)
			box("Panel", 9, 8, across, 1.2, 42, 11, PANEL, Enum.Material.Metal)
			local lamp = box("Uplight", 6.5, 5, across, 1.5, 0.8, 5, Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
			-- its glow up the panel: a beam that fades out, as real lights aren't drawn from this far away
			local glow = Instance.new("Beam")
			for end_ = 0, 1 do
				local a = Instance.new("Attachment")
				a.Parent = lamp
				a.WorldCFrame = CFrame.fromMatrix(at(8.4, 5 + end_ * 36, across), Vector3.xAxis, Vector3.zAxis) -- its width runs along Y
				if end_ == 0 then
					glow.Attachment0 = a
				else
					glow.Attachment1 = a
				end
			end
			glow.FaceCamera, glow.Texture = false, ""
			glow.Width0, glow.Width1 = 8, 11
			glow.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170))
			glow.LightEmission, glow.LightInfluence = 0.6, 0
			glow.Transparency = NumberSequence.new(0.1, 1)
			glow.Parent = lamp
			if i < 3 then -- three lines between the panels, jogging sideways at different heights
				for line = -1, 1 do
					local z, jog = across + side * 9.25 + line * 2.3, 24 + 5 * line + 3 * i
					trace(8.6, { { 6, z }, { jog, z }, { jog + 3, z + side * 2 }, { 52, z + side * 2 } }, WHITE)
				end
			end
		end
		-- the upper floor, set back: a band of blue glass between dark slabs
		box("Upper", 26, 56, side * 58, 62, 22, 58, DARK)
		for floor = 0, 2 do
			box("Glass", 25.2, 58.5 + floor * 6.5, side * 58, 1, 3.4, 54, Color3.fromRGB(110, 200, 240), Enum.Material.Neon).Transparency = 0.35
		end
		-- on its roof: rows of solar panels tilted to the valley, and coolers with glowing fans on the hall below
		for row = 0, 2 do
			for column = -1, 1 do
				part(model, "Solar", Vector3.new(15, 0.8, 16), CFrame.new(at(38 + row * 19, 82, side * 58 + column * 18)) * CFrame.Angles(0, 0, math.rad(-22)), SOLAR, Enum.Material.Glass)
			end
		end
		for i = 0, 2 do
			box("Chiller", 12, 56, side * (36 + i * 22), 10, 7, 14, PANEL, Enum.Material.Metal)
			box("ChillerLight", 11.4, 58, side * (36 + i * 22), 0.8, 3, 10, CYAN, Enum.Material.Neon)
		end

		-- the end tower: three stacked blocks, each narrower, with lines all the way up and a lit crown
		local z = side * 109
		box("Tower", 4, 5, z, 40, 62, 26, DARK)
		box("Tower", 8, 67, z, 32, 34, 20, TRIM)
		box("Tower", 12, 101, z, 24, 20, 14, DARK)
		box("TowerBand", 3.2, 64, z, 41.6, 1.6, 27.6, CYAN, Enum.Material.Neon)
		box("TowerBand", 7.2, 98, z, 33.6, 1.6, 21.6, CYAN, Enum.Material.Neon)
		box("Crown", 11, 121, z, 26, 2, 16, GOLD, Enum.Material.Neon)
		box("Mast", 23, 123, z, 1.6, 34, 1.6, TRIM)
		lit(box("MastLight", 22, 157, z, 3.6, 3.6, 3.6, Color3.fromRGB(255, 70, 60), Enum.Material.Neon), "SkylineMast")
		trace(3.6, { { 6, z - 8 }, { 28, z - 8 }, { 34, z - 3 }, { 63, z - 3 } }, WHITE)
		trace(3.6, { { 6, z + 8 }, { 18, z + 8 }, { 24, z + 3 }, { 63, z + 3 } }, WHITE)
		trace(7.6, { { 68, z - 6 }, { 82, z - 6 }, { 86, z - 2 }, { 97, z - 2 } }, WHITE)
		trace(7.6, { { 68, z + 6 }, { 76, z + 6 }, { 80, z + 2 }, { 97, z + 2 } }, WHITE)
	end

	-- the heart, between the wings: a glowing core in a glass tower, ringed with light, and a halo over it all
	local CORE = 48
	box("Heart", 20, 5, 0, 70, 40, 46, TRIM)
	box("Entrance", 16, 5, 0, 4.5, 34, 30, DARK) -- a tall lit doorway in a gold frame, steps down to the edge
	box("Doorway", 15.4, 5, 0, 1, 26, 18, Color3.fromRGB(150, 225, 255), Enum.Material.Neon)
	for _, side in { -1, 1 } do
		box("Frame", 14.8, 5, side * 10, 1.6, 30, 2, GOLD, Enum.Material.Neon)
		trace(19.6, { { 6, side * 19 }, { 26, side * 19 }, { 30, side * 16.5 }, { 44, side * 16.5 } }, CYAN)
	end
	box("Frame", 14.8, 33, 0, 1.6, 2, 22, GOLD, Enum.Material.Neon)
	for step = 0, 2 do
		box("Step", 6 + step * 3, 5 + step * 0.8, 0, 9.4 - step * 3, 0.8, 26 - step * 3, PANEL)
	end
	cylinder("CoreBase", CORE, 45, 8, 44, DARK, Enum.Material.SmoothPlastic)
	cylinder("Core", CORE, 53, 82, 12, CYAN, Enum.Material.Neon)
	cylinder("CoreGlass", CORE, 53, 82, 30, Color3.fromRGB(150, 220, 255), Enum.Material.Glass).Transparency = 0.7
	cylinder("CoreCap", CORE, 135, 7, 38, DARK, Enum.Material.SmoothPlastic)
	cylinder("Spire", CORE, 142, 52, 3, TRIM, Enum.Material.Metal)
	for i = 0, 7 do -- ribs up the glass
		local angle = (i + 0.5) * math.pi / 4
		part(model, "Rib", Vector3.new(2, 84, 2), CFrame.new(at(CORE, 95, 0) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 16), DARK, Enum.Material.SmoothPlastic)
	end
	for i, up in { 66, 94, 122 } do
		ring(CFrame.new(at(CORE, up, 0)), 22, 1.8, if i == 2 then GOLD else WHITE, 0)
	end
	ring(CFrame.new(at(CORE, 156, 0)) * CFrame.Angles(math.rad(12), 0, math.rad(-18)), 50, 3, CYAN, 0.25) -- tipped towards the valley
	ring(CFrame.new(at(CORE, 172, 0)) * CFrame.Angles(math.rad(-10), 0, math.rad(-18)), 32, 2.2, GOLD, -0.4)

	model.Parent = parent
end

-- The rich guy: Roblox's own "Golden Suit of Bling Squared", with its staff and the Golden Top Hat of Bling Bling.
local OUTFIT, HAT = 131929393, "6552812"
local STAFF_MESH, STAFF_TEXTURE = "rbxassetid://235729263", "rbxassetid://227623411"
local SCALE = 9 -- times a player: small enough to stand on the falls, big enough to know him from the plots
local SKIN = Color3.fromRGB(234, 184, 146)

-- feet: where he stands. Fetches the outfit from Roblox, so it yields; without it the map just has no rich guy.
function LandmarkService.buildRichGuy(feet: Vector3, parent: Instance)
	local ok, result = pcall(function(): Model
		local look = Players:GetHumanoidDescriptionFromOutfitIdAsync(OUTFIT)
		look.HatAccessory = HAT
		look.HeadColor, look.TorsoColor, look.LeftArmColor, look.RightArmColor, look.LeftLegColor, look.RightLegColor = SKIN, SKIN, SKIN, SKIN, SKIN, SKIN
		return Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R6)
	end)
	if not ok then
		Log.warn("Landmark", "rich guy not loaded", { error = tostring(result) })
		return
	end
	local model = result :: Model
	model.Name = "RichGuy"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:ScaleTo(SCALE)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid -- the suit only draws on a Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
	-- the model's pivot is his head, 4.5 studs over his feet before scaling
	model:PivotTo(CFrame.lookAlong(feet + Vector3.new(0, 4.5 * SCALE, 0), Vector3.xAxis))
	-- the hat, put on by hand: its weld only works once it's in the world
	local head, handle = model:FindFirstChild("Head") :: BasePart, (model:FindFirstChildOfClass("Accessory") :: Instance):FindFirstChild("Handle") :: BasePart
	handle.CFrame = head.CFrame * (head:FindFirstChild("HatAttachment") :: Attachment).CFrame * (handle:FindFirstChild("HatAttachment") :: Attachment).CFrame:Inverse()
	for _, side in { -1, 1 } do -- a gentleman's moustache
		part(model, "Moustache", Vector3.new(0.3, 0.1, 0.06) * SCALE, head.CFrame * CFrame.new(Vector3.new(side * 0.14, -0.03, -0.6) * SCALE) * CFrame.Angles(0, -side * 0.24, -side * 0.3), Color3.fromRGB(36, 26, 20), Enum.Material.SmoothPlastic)
	end
	-- the right arm straight out to his side, holding the staff upright on the ground
	local torso, arm = model:FindFirstChild("Torso") :: BasePart, model:FindFirstChild("Right Arm") :: BasePart;
	(torso:FindFirstChild("Right Shoulder") :: Instance):Destroy()
	arm.CFrame = torso.CFrame * CFrame.new(1 * SCALE, 0.5 * SCALE, 0) * CFrame.Angles(0, math.rad(-20), math.rad(90)) * CFrame.new(0, -1 * SCALE, 0)
	local staff = part(model, "Staff", Vector3.one, CFrame.new((arm.CFrame * CFrame.new(0, -0.9 * SCALE, 0)).Position - Vector3.new(0, 1.7 * SCALE, 0)), GOLD, Enum.Material.SmoothPlastic)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, STAFF_MESH, STAFF_TEXTURE
	mesh.Scale = Vector3.one * 3 * SCALE
	mesh.Parent = staff
	model.Parent = parent
end

return LandmarkService
