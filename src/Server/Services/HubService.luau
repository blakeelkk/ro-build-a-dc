--!strict
-- HubService: the town square on the hub landing, over the bridge at the east end. A paved circle with a plinth in
-- the middle that shows the server's top earner as a statue, a notice board, benches, lamps and trees. Two more
-- benches by the speed path look up the river at the skyline. MapService builds the land and calls build; Main calls start.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local Log = require(script.Parent.Parent.Log)

local HubService = {}

HubService.Radius = 54 -- the paving's edge

local STONE, PALE, DARK = Color3.fromRGB(120, 126, 140), Color3.fromRGB(176, 180, 190), Color3.fromRGB(58, 64, 82)
local WOOD, WOOD_DARK = Color3.fromRGB(140, 100, 62), Color3.fromRGB(95, 66, 40)
local GOLD, CYAN, LAMP = Color3.fromRGB(242, 178, 46), Color3.fromRGB(60, 215, 255), Color3.fromRGB(255, 226, 170)
-- the UI style (docs/ui-style-guide.md) set by hand, since server code can't require the client's Theme
local INK, NAVY, WHITE = Color3.fromHex("141623"), Color3.fromHex("1E2235"), Color3.new(1, 1, 1)

local NOTICES = {
	"Lay floors to fit bigger racks",
	"Hot racks earn less: fit coolers",
	"Follow the green arrows to run faster",
	"Someone rich watches from the falls",
}

local STATUE_SCALE = 2.6 -- times a player
local CHECK_SECONDS = 5 -- how often the plinth is brought up to date
local RETRY_SECONDS = 60 -- after a statue fails to load

local top: Vector3 -- where the statue stands
local square: Model
local names: { TextLabel }, amounts: { TextLabel } = {}, {} -- one of each on every side of the plinth

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cframe, color, material
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = square
	return p
end

-- an upright cylinder standing on `foot`
local function disc(name: string, foot: Vector3, radius: number, height: number, color: Color3, material: Enum.Material): Part
	local p = part(name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(foot + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sign(on: Part, face: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.MaxDistance = 250
	gui.Parent = on
	return gui
end

-- a line of text filling a band of the sign: its top and height as fractions
local function write(gui: SurfaceGui, text: string, y: number, height: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Position, label.Size = UDim2.fromScale(0.05, y), UDim2.fromScale(0.9, height)
	label.BackgroundTransparency = 1
	label.Font, label.TextScaled, label.Text, label.TextColor3 = Enum.Font.FredokaOne, true, text, color
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness = INK, 4
	stroke.Parent = label
	label.Parent = gui
	return label
end

-- Builds the square. centre: the middle of the landing, on the ground. pathZ: the near edge of the speed path.
function HubService.build(centre: Vector3, pathZ: number, parent: Instance)
	square = Instance.new("Model")
	square.Name = "TownSquare"

	-- the place `radius` studs out at `degrees` (0 east, 90 the river and the way in, 180 west), looking at the middle
	local function around(degrees: number, radius: number): CFrame
		local angle = math.rad(degrees)
		local at = centre + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		return CFrame.lookAt(at, centre)
	end

	-- paving: rings, each a little higher than the one round it so none flicker, and the way in from the path
	local gate = centre.Z + HubService.Radius
	part("Walk", Vector3.new(16, 1, pathZ - gate + 6), CFrame.new(centre.X, centre.Y - 0.28, (pathZ + gate - 6) / 2), PALE, Enum.Material.Cobblestone)
	for _, ring in {
		{ HubService.Radius, DARK, Enum.Material.Slate },
		{ HubService.Radius - 2.5, PALE, Enum.Material.Cobblestone },
		{ 27, CYAN, Enum.Material.Neon },
		{ 26.4, STONE, Enum.Material.Slate },
	} :: { { any } } do
		local level = 0.3 + 0.06 * (if ring[1] == HubService.Radius then 0 elseif ring[1] == 27 then 2 elseif ring[1] == 26.4 then 3 else 1)
		disc("Paving", centre - Vector3.new(0, 1, 0), ring[1], 1 + level, ring[2], ring[3])
	end
	local ground = centre + Vector3.new(0, 0.3, 0)

	-- the plinth, with the same words on all four sides
	disc("Step", ground, 14, 1.2, PALE, Enum.Material.Slate)
	disc("Step", ground, 11.5, 2.2, STONE, Enum.Material.Slate)
	local block = part("Plinth", Vector3.new(12, 7, 12), CFrame.new(ground + Vector3.new(0, 5.7, 0)), DARK, Enum.Material.SmoothPlastic)
	part("PlinthTrim", Vector3.new(12.8, 0.6, 12.8), CFrame.new(ground + Vector3.new(0, 2.5, 0)), GOLD, Enum.Material.Metal)
	part("PlinthTop", Vector3.new(13, 0.8, 13), CFrame.new(ground + Vector3.new(0, 9.6, 0)), GOLD, Enum.Material.Metal)
	top = ground + Vector3.new(0, 10, 0)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = sign(block, face)
		write(gui, "TOP EARNER", 0.08, 0.2, GOLD)
		table.insert(names, write(gui, "Nobody yet", 0.32, 0.3, WHITE))
		table.insert(amounts, write(gui, "", 0.68, 0.22, Color3.fromHex("6CC93E")))
	end

	-- the arch over the way in, high enough to see the statue under it
	for _, side in { -1, 1 } do
		part("ArchFoot", Vector3.new(3.4, 2, 3.4), CFrame.new(centre.X + side * 13, ground.Y + 1, gate - 2), STONE, Enum.Material.Slate)
		part("ArchPost", Vector3.new(2, 28, 2), CFrame.new(centre.X + side * 13, ground.Y + 14, gate - 2), WOOD_DARK, Enum.Material.Wood)
	end
	part("ArchBeam", Vector3.new(32, 1.4, 2.4), CFrame.new(centre.X, ground.Y + 28.4, gate - 2), WOOD_DARK, Enum.Material.Wood)
	local banner = part("ArchSign", Vector3.new(24, 4, 1.4), CFrame.new(centre.X, ground.Y + 25.7, gate - 2), NAVY, Enum.Material.SmoothPlastic)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		write(sign(banner, face), "TOWN SQUARE", 0.1, 0.8, WHITE)
	end

	-- the notice board: a roofed wooden frame, facing the plinth
	local stand = around(325, 38) + Vector3.new(0, 0.3, 0)
	for _, side in { -1, 1 } do
		part("BoardPost", Vector3.new(1, 13, 1), stand * CFrame.new(side * 10.5, 6.5, 0), WOOD_DARK, Enum.Material.Wood)
		part("BoardRoof", Vector3.new(24, 0.6, 3), stand * CFrame.new(0, 13.4, side * 1.2) * CFrame.Angles(side * math.rad(28), 0, 0), WOOD_DARK, Enum.Material.WoodPlanks)
	end
	part("BoardFrame", Vector3.new(21, 10, 0.6), stand * CFrame.new(0, 7.4, 0.1), WOOD, Enum.Material.WoodPlanks)
	local notices = sign(part("BoardFace", Vector3.new(19.6, 8.8, 0.4), stand * CFrame.new(0, 7.4, -0.2), NAVY, Enum.Material.SmoothPlastic), Enum.NormalId.Front)
	write(notices, "NOTICE BOARD", 0.04, 0.17, GOLD)
	for i, notice in NOTICES do
		local line = write(notices, notice, 0.06 + i * 0.18, 0.15, WHITE)
		line.TextScaled, line.TextSize = false, 38 -- all the same size
	end

	-- benches: five round the statue, and two by the path that look west up the river, where no plot's trees are in the way
	local benches = {}
	for _, degrees in { 25, 155, 200, 245, 290 } do
		table.insert(benches, around(degrees, 33) + Vector3.new(0, 0.3, 0))
	end
	for i = 0, 1 do
		table.insert(benches, CFrame.lookAlong(Vector3.new(centre.X - 12 - i * 13, centre.Y, pathZ - 5), Vector3.new(-1, 0, 0.06)))
	end
	for _, seat in benches do
		part("BenchSeat", Vector3.new(8, 0.5, 2.4), seat * CFrame.new(0, 2, 0), WOOD, Enum.Material.WoodPlanks)
		part("BenchBack", Vector3.new(8, 1.8, 0.4), seat * CFrame.new(0, 3.6, 1.2) * CFrame.Angles(math.rad(-10), 0, 0), WOOD, Enum.Material.WoodPlanks)
		for _, side in { -1, 1 } do
			part("BenchLeg", Vector3.new(0.5, 1.8, 2.2), seat * CFrame.new(side * 3.2, 0.9, 0), DARK, Enum.Material.Metal)
		end
	end

	for i = 0, 7 do -- lamps, evenly round the edge: none in the way in
		local at = around(22.5 + i * 45, 49).Position + Vector3.new(0, 0.3, 0)
		disc("LampFoot", at, 1.2, 0.8, DARK, Enum.Material.Metal)
		disc("LampPost", at, 0.35, 11, DARK, Enum.Material.Metal)
		local glass = part("LampGlass", Vector3.new(1.8, 2.2, 1.8), CFrame.new(at + Vector3.new(0, 12, 0)), LAMP, Enum.Material.Neon)
		part("LampCap", Vector3.new(2.6, 0.5, 2.6), CFrame.new(at + Vector3.new(0, 13.3, 0)), DARK, Enum.Material.Metal)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = LAMP, 30, 1
		light.Parent = glass
	end

	-- trees in stone planters
	local templates = ServerStorage:FindFirstChild("TreeModels")
	local kinds = if templates then templates:GetChildren() else {}
	table.sort(kinds, function(a, b)
		return a.Name < b.Name
	end)
	for i, degrees in { 0, 50, 130, 178, 225, 268 } do
		local at = around(degrees, 43).Position + Vector3.new(0, 0.3, 0)
		disc("Planter", at, 4, 2, STONE, Enum.Material.Slate)
		disc("Soil", at, 3.4, 2.1, WOOD_DARK, Enum.Material.Ground)
		local kind = kinds[(i - 1) % math.max(#kinds, 1) + 1]
		if kind and kind:IsA("Model") then
			local tree = kind:Clone()
			local _, size = tree:GetBoundingBox()
			tree:ScaleTo(22 / size.Y)
			tree:PivotTo(CFrame.new(at + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, i, 0))
			for _, d in tree:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				end
			end
			tree.Parent = square
		end
	end
	square.Parent = parent
end

-- Who has earned the most, given what each has. The one on the plinth keeps it in a tie. Nil if nobody has earned.
function HubService.richest(earned: { [any]: number }, holder: any?): any?
	local best = if holder ~= nil and (earned[holder] or 0) > 0 then holder else nil
	for who, amount in earned do
		if amount > 0 and (best == nil or amount > earned[best]) then
			best = who
		end
	end
	return best
end

-- The player's avatar, standing on the plinth. Fetches it from Roblox, so it yields; nil if that fails.
local function buildStatue(player: Player): Model?
	local ok, result = pcall(function(): Model
		local look = Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		return Players:CreateHumanoidModelFromDescriptionAsync(look, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		Log.warn("Hub", "statue not loaded", { user = player.UserId, error = tostring(result) })
		return nil
	end
	local model = result :: Model
	model.Name = "Statue"
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	model:ScaleTo(STATUE_SCALE)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true -- the joints hold the rest
	root.CFrame = CFrame.lookAlong(top + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0), Vector3.zAxis) -- facing the way in
	return model
end

-- Keeps the plinth showing the top earner on this server.
function HubService.start()
	task.spawn(function()
		local holder: Player?, statue: Model? = nil, nil
		while true do
			local earned: { [any]: number } = {}
			for _, player in Players:GetPlayers() do
				local stats = player:FindFirstChild("leaderstats") -- EconomyService adds it once the save has loaded
				local value = stats and stats:FindFirstChild("Earned")
				if value and value:IsA("IntValue") then
					earned[player] = value.Value
				end
			end
			local best: Player? = HubService.richest(earned, holder)
			for i, label in names do
				label.Text = if best then best.DisplayName else "Nobody yet"
				amounts[i].Text = if best then `${Config.FormatNumber(earned[best])} earned` else ""
			end
			local wait = CHECK_SECONDS
			if best ~= holder then
				if statue then
					statue:Destroy()
				end
				statue = if best then buildStatue(best) else nil
				if statue then
					statue.Parent = square
				end
				holder = if statue then best else nil
				if best and not statue then
					wait = RETRY_SECONDS
				end
			end
			task.wait(wait)
		end
	end)
end

return HubService
