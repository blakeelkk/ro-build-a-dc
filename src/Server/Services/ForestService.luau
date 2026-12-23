--!strict
-- ForestService (v0.3): the trees on each plot, the axe, chopping, and the wood stand.
-- The server picks which tree a swing hits (the nearest standing tree on the player's own
-- plot within Config.ChopRange), so a client can never name a tree, or one on another plot.
-- Tree health lives only on the server and resets on rejoin; felled trees are saved as
-- cleared tiles once a tile's last tree falls. Each tree is a random model from ServerStorage.TreeModels
-- (built by tools/blender/models/trees.py), turned, sized and nudged at random per player.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DataCenterConfig)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local TutorialService = require(script.Parent.TutorialService)
local Analytics = require(script.Parent.Parent.Analytics)

local ForestService = {}

type Tree = { tile: string, parts: { BasePart }, base: CFrame, health: number, wood: number }
-- cleared: the cleared tiles the trees were built for, so a reset or loaded save can be spotted and the forest regrown
type State = { folder: Folder, trees: { Tree }, cleared: string, lastChop: number, toolId: string?, connection: RBXScriptConnection? }

local states: { [Player]: State } = {}

local TRUNK_COLOR = Color3.fromRGB(105, 70, 40)
local LEAF_COLOR = Color3.fromRGB(45, 110, 45)
local CHOP_SOUND = "rbxassetid://9120950231" -- "Wood Pound Dirt Two Wood Poles 1", Pro Sound Effects (free)
-- Where trees stand inside a tile, by tree count (studs from the tile centre).
local TREE_SPOTS = {
	{ Vector2.new(0, 0) },
	{ Vector2.new(-3, -2), Vector2.new(3, 2) },
	{ Vector2.new(-3, -3), Vector2.new(3, -1), Vector2.new(-1, 3) },
}
-- Tree models (ServerStorage.TreeModels, pivot at the trunk's foot) are sized like real trees next to a
-- 5-stud player: a ring's base height, and the widest a canopy may spread by trees per tile. Canopies
-- start well above rack height, so they may overhang cleared tiles.
local RING_HEIGHT = { 30, 6 } -- studs at the centre, plus this much per ring out
local CANOPY_REACH = { 34, 30, 28 }
local SPOT_JITTER = 1.5 -- studs each tree may stray from its spot, so the rows don't show
local HEIGHT_SPREAD = { 0.6, 1.4 } -- a tree's height, times its ring's height
-- Fillers per uncleared tile, their heights (times the ring's height) and widest canopy: smaller trees
-- that thicken the forest. They're chopped like the rest, for half the tile's hits and wood.
local FILLERS = { 1, 2 }
local FILLER_HEIGHT = { 0.35, 0.75 }
local FILLER_REACH = 20
local FILLER_SEED = 1000003 -- fillers' random seeds are offset from the main trees', so each pass has its own stream
-- Spacing between trees: a trunk's foot, roots included, reaches about this times the tree's height from
-- its centre, and two feet keep this many studs of floor between them, so trunks never pile into each
-- other. Each tree tries this many spots near its own before giving up (a filler) or using its spot (a
-- main tree, which is always planted).
local FOOT_RADIUS = 0.08
local TRUNK_GAP = 2
local SPOT_TRIES = 8
local FLOOR_TOP = 1 -- the plot floor's top, as in PlotService
local WALL_MARGIN = 8 -- keeps trees off the generator and cooling rows along the plot's front and back
-- From the plot centre: just outside the front edge, on the ground, so no rack footprint can cover it.
local STAND_OFFSET = Vector3.new(0, 1.5, Config.PlotSize / 2 + 5)
local COOLDOWN_SLACK = 0.85 -- accept swings slightly early, for network jitter

-- The save's cleared tiles as one comparable string, in grid order.
local function clearedSignature(data: any): string
	local keys = {}
	for _, key in Config.TileKeys do
		if data.clearedTiles[key] then
			table.insert(keys, key)
		end
	end
	return table.concat(keys, ";")
end

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Anchored = true
	part.Parent = parent
	return part
end

-- Hit sound and wood chips at the tree. A Sound, not the Audio API: a 3D AudioEmitter needs a
-- listener, and SoundService.DefaultListenerLocation can't be set from a script.
local function playHit(trunk: BasePart)
	local sound = Instance.new("Sound")
	sound.SoundId = CHOP_SOUND
	sound:SetAttribute("Effect", true) -- each client puts it in the Effects volume group (AudioController)
	sound.RollOffMaxDistance = 80 -- only players near this plot hear it
	sound.Parent = trunk
	sound:Play()

	local chips = Instance.new("ParticleEmitter")
	chips.Color = ColorSequence.new(Color3.fromRGB(200, 160, 100))
	chips.Size = NumberSequence.new(0.35)
	chips.Lifetime = NumberRange.new(0.4, 0.7)
	chips.Speed = NumberRange.new(8, 14)
	chips.SpreadAngle = Vector2.new(70, 70)
	chips.Acceleration = Vector3.new(0, -40, 0)
	chips.Enabled = false
	chips.Parent = trunk
	chips:Emit(12)

	for _, instance in { sound, chips } :: { Instance } do
		Debris:AddItem(instance, 2)
	end
end

-- Tips the tree over around its base, then removes it.
local function fell(tree: Tree)
	local fallen = tree.base * CFrame.Angles(0, 0, math.rad(85))
	for _, part in tree.parts do
		part.CanCollide = false
		local target = fallen * tree.base:ToObjectSpace(part.CFrame)
		TweenService:Create(part, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = target }):Play()
		Debris:AddItem(part, 1.6)
	end
end

-- A short rising "tile cleared" message over the tile.
local function popTileCleared(position: Vector3, parent: Instance)
	local anchor = makePart("ClearedPop", Vector3.one, CFrame.new(position + Vector3.new(0, 6, 0)), Color3.new(), parent)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false -- not a tree to the placement check
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(260, 50)
	billboard.AlwaysOnTop = true
	billboard.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "Tile cleared! Room for a rack"
	-- the UI style (docs/ui-style-guide.md) set by hand, since server code can't require the client's UIKit
	text.TextColor3 = Color3.fromHex("F2B22E") -- Gold
	text.TextStrokeColor3 = Color3.fromHex("141623") -- Ink
	text.TextStrokeTransparency = 0
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Parent = billboard
	TweenService:Create(billboard, TweenInfo.new(2), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 2.2)
end

local function chop(player: Player, toolId: string)
	local state = states[player]
	local data = EconomyService.dataFor(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not state or not data or not root then
		return
	end
	if not Inventory.ownsTool(data, toolId) then
		Log.refuse("chop.notOwned")
		return
	end
	local tool = Config.ItemsById[toolId] -- the tool in hand, not just the best one
	local now = os.clock()
	if now - state.lastChop < (tool.cooldown :: number) * COOLDOWN_SLACK then
		Log.refuse("chop.cooldown")
		return
	end

	-- The nearest standing tree on this player's plot, measured along the ground.
	local nearest: Tree? = nil
	local best = Config.ChopRange
	for _, tree in state.trees do
		if tree.health > 0 then
			local offset = tree.base.Position - root.Position
			local distance = Vector2.new(offset.X, offset.Z).Magnitude
			if distance <= best then
				nearest, best = tree, distance
			end
		end
	end
	if not nearest then
		-- Standing on someone else's plot: their trees are never in this player's list (v0.4).
		Log.refuse(if PlotService.owns(player, root.Position) then "chop.noTree" else "chop.notOwnPlot")
		return
	end

	state.lastChop = now
	nearest.health -= tool.damage :: number
	playHit(nearest.parts[1])
	if nearest.health > 0 then
		return
	end

	data.wood += nearest.wood
	fell(nearest)
	TutorialService.trigger(player, "sellWood")
	for _, other in state.trees do
		if other.tile == nearest.tile and other.health > 0 then
			EconomyService.sync(player)
			return
		end
	end
	-- That was the tile's last tree: its rack slot opens.
	Inventory.clearTile(data, nearest.tile)
	state.cleared = clearedSignature(data) -- so the rebuild check below doesn't regrow the forest
	popTileCleared(nearest.base.Position, state.folder)
	EconomyService.changed(player)
end

-- Holds a tool whose template names a Hold (Config.ToolHolds: the axes on the shoulder, the chainsaw at the hip): a
-- weld from the root to its RightHandGrip attachment replaces the hand's grip, in the hold's rest pose. Every client
-- reaches the hands to the grips and plays the swings and the cutting pose (ToolHoldController).
local function holdTool(player: Player, tool: Tool, handle: BasePart, hold: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local grip = handle:FindFirstChild("RightHandGrip")
	if not character or not root or not grip or not grip:IsA("Attachment") then
		return
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local handGrip = hand and hand:WaitForChild("RightGrip", 1)
	if tool.Parent ~= character then
		return -- unequipped while waiting
	end
	if handGrip and handGrip:IsA("JointInstance") then
		handGrip.Enabled = false
	end
	local weld = Instance.new("Weld")
	weld.Name = "ToolHold"
	weld.Part0, weld.Part1 = root, handle
	weld.C0, weld.C1 = Config.ToolHolds[hold].rest, grip.CFrame
	weld.Parent = handle
end

-- Makes one tool: the voxel model (ServerStorage.ToolModels.<tool id>, one MeshPart; its Grip attribute is where
-- the hand holds it, its Hold attribute how: "Shoulder" or "TwoHanded"), or a plain handle and head if it's missing.
local function makeTool(player: Player, toolId: string): Tool
	local item = Config.ItemsById[toolId]
	local tool = Instance.new("Tool")
	tool.Name = item.name
	tool.CanBeDropped = false
	tool:SetAttribute("DataCenterAxe", true)
	tool:SetAttribute("ToolId", toolId)
	local models = ServerStorage:FindFirstChild("ToolModels")
	local template = models and models:FindFirstChild(toolId)
	local handle: BasePart
	local hold: string? = nil
	if template and template:IsA("BasePart") then
		handle = template:Clone()
		handle.Name = "Handle"
		handle.Anchored, handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, false, true
		handle.Parent = tool
		local grip = template:GetAttribute("Grip")
		if typeof(grip) == "CFrame" then
			tool.Grip = grip
		end
		local named = template:GetAttribute("Hold")
		if typeof(named) == "string" and Config.ToolHolds[named] then
			hold = named
			tool:SetAttribute("Hold", named)
		end
	else
		handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.35, 3, 0.35)
		handle.Color = Color3.fromRGB(120, 85, 50)
		handle.CanCollide = false
		handle.Massless = true
		handle.Parent = tool
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(0.3, 0.8, 1.3)
		head.Color = item.color
		head.CanCollide = false
		head.Massless = true
		head.CFrame = handle.CFrame * CFrame.new(0, 1.2, 0.5)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, head
		weld.Parent = head
		head.Parent = tool
	end
	if hold then
		local holdName: string = hold
		tool.Equipped:Connect(function()
			holdTool(player, tool, handle, holdName)
		end)
		tool.Unequipped:Connect(function()
			tool:SetAttribute("Cutting", false)
			local weld = handle:FindFirstChild("ToolHold")
			if weld then
				weld:Destroy()
			end
		end)
	end
	-- Activated and Deactivated fire on the server too, so no remote is needed (review: server picks the tree).
	if hold == "TwoHanded" then
		-- Held, not swung: cuts every cooldown while the button is held and the tool is in hand.
		tool.Activated:Connect(function()
			if tool:GetAttribute("Cutting") then
				return
			end
			tool:SetAttribute("Cutting", true)
			task.spawn(function()
				while tool:GetAttribute("Cutting") and tool.Parent == player.Character do
					chop(player, toolId)
					task.wait(item.cooldown :: number)
				end
				tool:SetAttribute("Cutting", false)
			end)
		end)
		tool.Deactivated:Connect(function()
			tool:SetAttribute("Cutting", false)
		end)
	elseif hold == "Shoulder" then
		-- One swing a click, at most one a cooldown; every client plays it when Swings goes up.
		local lastSwing = 0
		tool.Activated:Connect(function()
			local now = os.clock()
			-- two frames over chop's limit, so the delayed hits below are never refused for frame jitter
			if now - lastSwing < (item.cooldown :: number) * COOLDOWN_SLACK + 1 / 30 then
				return
			end
			lastSwing = now
			tool:SetAttribute("Swings", (tool:GetAttribute("Swings") or 0) + 1)
			task.delay(Config.ToolHolds.Shoulder.impact, function() -- the hit lands as the swing reaches the hip
				if tool.Parent == player.Character then
					chop(player, toolId)
				end
			end)
		end)
	else
		tool.Activated:Connect(function()
			local swing = Instance.new("StringValue") -- the default Animate script plays a slash for this
			swing.Name = "toolanim"
			swing.Value = "Slash"
			swing.Parent = tool
			Debris:AddItem(swing, 1)
			chop(player, toolId)
		end)
	end
	return tool
end

-- Gives the player every tool they own (Inventory.ownedTools), cheapest first, replacing the ones they had.
local function giveTools(player: Player, data: any)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	for _, container in { backpack, player.Character } :: { Instance? } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and child:GetAttribute("DataCenterAxe") then
					child:Destroy()
				end
			end
		end
	end
	for _, toolId in Inventory.ownedTools(data) do
		makeTool(player, toolId).Parent = backpack
	end
	states[player].toolId = data.tool
end

-- Plants every tree on the tiles not in `cleared`, in the plot's frame, into folder; returns them.
local function plantForest(folder: Folder, origin: CFrame, seed: number, cleared: { [string]: boolean }): { Tree }
	local trees: { Tree } = {}
	-- A random model, turn, size and nudge for every tree, seeded by the plot's seed and the tile, so a tile's
	-- trees are the same on every visit whatever else was cleared (rack placement checks against them).
	-- Sorted so the same seed picks the same models on every server.
	local templates = ServerStorage:FindFirstChild("TreeModels")
	local kinds = if templates then templates:GetChildren() else {}
	table.sort(kinds, function(a, b)
		return a.Name < b.Name
	end)
	local random: Random
	-- Plants a random tree model at base, about `height` tall and no wider than `reach`; returns its parts,
	-- an invisible trunk first (it does the colliding and carries the chop effects; the mesh only shows).
	local function plant(base: CFrame, height: number, reach: number): { BasePart }?
		local template = kinds[random:NextInteger(1, math.max(#kinds, 1))]
		if not template or not template:IsA("Model") then
			return nil
		end
		local model = template:Clone()
		local _, size = model:GetBoundingBox()
		local spread = math.sqrt(size.X ^ 2 + size.Z ^ 2) -- its widest, at any turn
		local scale = math.min(height / size.Y, reach / spread)
		model:ScaleTo(scale)
		model:PivotTo(base * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0))
		model.Parent = folder
		-- The mesh doesn't collide (players walk through leaves and branches, as in a real forest); this
		-- trunk does, as tall and thick as the model's trunk.
		local trunkHeight = size.Y * scale * 0.5
		local trunkWidth = math.max(1.5, size.Y * scale * 0.055) -- the models' trunks are 1 voxel, about 1/18 of their height
		local trunk = makePart("Trunk", Vector3.new(trunkWidth, trunkHeight, trunkWidth), base * CFrame.new(0, trunkHeight / 2, 0), TRUNK_COLOR, folder)
		trunk.Transparency = 1
		local parts: { BasePart } = { trunk }
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
		return parts
	end
	local half = Config.PlotSize / 2
	-- Trunk feet planted so far, so no two trees' trunks and roots run into each other.
	local feet: { { at: Vector3, radius: number } } = {}
	local function roomAt(base: CFrame, radius: number): boolean
		return ForestService.hasRoom(feet, base.Position, radius)
	end
	local function tileInfo(key: string)
		local tileCentre = (Config.TileOffset(key) :: Vector3) + Vector3.new(0, FLOOR_TOP, 0)
		local ring = math.max(math.abs(tileCentre.X), math.abs(tileCentre.Z)) / Config.TileSize
		local function at(dx: number, dz: number): CFrame
			local z = math.clamp(tileCentre.Z + dz, -half + WALL_MARGIN, half - WALL_MARGIN)
			return origin * CFrame.new(tileCentre.X + dx, tileCentre.Y, z)
		end
		return ring, RING_HEIGHT[1] + ring * RING_HEIGHT[2], at -- taller further out, as before
	end
	-- First every tile's main trees, each at its spot or a jittered spot near it with room...
	for index, key in Config.TileKeys do
		if not cleared[key] then
			random = Random.new(seed * 64 + index)
			local count, hits, wood = Config.TreesFor(key)
			local ring, ringHeight, at = tileInfo(key)
			for _, spot in TREE_SPOTS[count] do
				local height = ringHeight * random:NextNumber(HEIGHT_SPREAD[1], HEIGHT_SPREAD[2])
				local radius = height * FOOT_RADIUS
				local base = at(spot.X, spot.Y)
				for _ = 1, SPOT_TRIES do
					local try = at(spot.X + random:NextNumber(-SPOT_JITTER, SPOT_JITTER), spot.Y + random:NextNumber(-SPOT_JITTER, SPOT_JITTER))
					if roomAt(try, radius) then
						base = try
						break
					end
				end
				table.insert(feet, { at = base.Position, radius = radius })
				local parts = plant(base, height, CANOPY_REACH[count])
				if parts then
					table.insert(trees, { tile = key, parts = parts, base = base, health = hits, wood = wood })
				else
					-- no models in this place: the plain trees
					local plainHeight = 7 + ring * 2
					local trunk = makePart("Trunk", Vector3.new(2, plainHeight, 2), base * CFrame.new(0, plainHeight / 2, 0), TRUNK_COLOR, folder)
					local leaves = makePart("Leaves", Vector3.new(7, 7, 7), base * CFrame.new(0, plainHeight + 1.5, 0), LEAF_COLOR, folder)
					leaves.Shape = Enum.PartType.Ball
					leaves.CanCollide = false
					table.insert(trees, { tile = key, parts = { trunk, leaves }, base = base, health = hits, wood = wood })
				end
			end
		end
	end
	-- ...then the fillers, only where they have room; a filler with none isn't planted.
	if #kinds > 0 then
		for index, key in Config.TileKeys do
			if not cleared[key] then
				random = Random.new(seed * 64 + index + FILLER_SEED)
				local _, hits, wood = Config.TreesFor(key)
				local _, ringHeight, at = tileInfo(key)
				for _ = 1, random:NextInteger(FILLERS[1], FILLERS[2]) do
					local height = ringHeight * random:NextNumber(FILLER_HEIGHT[1], FILLER_HEIGHT[2])
					local radius = height * FOOT_RADIUS
					for _ = 1, SPOT_TRIES do
						local base = at(random:NextNumber(-5, 5), random:NextNumber(-5, 5))
						if roomAt(base, radius) then
							table.insert(feet, { at = base.Position, radius = radius })
							local parts = plant(base, height, FILLER_REACH)
							table.insert(trees, { tile = key, parts = parts :: { BasePart }, base = base, health = math.max(1, math.ceil(hits / 2)), wood = math.max(1, math.floor(wood / 2)) })
							break
						end
					end
				end
			end
		end
	end
	return trees
end

-- True when a trunk foot of this radius at `at` keeps TRUNK_GAP studs of floor from every foot already planted.
function ForestService.hasRoom(feet: { { at: Vector3, radius: number } }, at: Vector3, radius: number): boolean
	for _, foot in feet do
		if (foot.at - at).Magnitude < foot.radius + radius + TRUNK_GAP then
			return false
		end
	end
	return true
end

-- Builds the stand and every tree on uncleared tiles. Safe to call again (after /resetplot).
function ForestService.build(player: Player, data: any)
	local state = states[player]
	local model, origin = PlotService.plotOf(player)
	if not state or not model or not origin then
		return
	end
	state.folder:ClearAllChildren()
	table.clear(state.trees)
	state.cleared = clearedSignature(data)
	state.folder.Parent = model

	-- The wood stand, just outside the plot's front edge. Selling goes through its prompt. With a template
	-- (ServerStorage.WoodStand, pivot at its base) the part is the stall's invisible collider.
	local stand = makePart("WoodStand", Vector3.new(3, 3, 3), origin * CFrame.new(STAND_OFFSET), Color3.fromRGB(160, 110, 60), state.folder)
	local template = ServerStorage:FindFirstChild("WoodStand")
	if template and template:IsA("Model") then
		local foot = origin * CFrame.new(STAND_OFFSET.X, FLOOR_TOP, STAND_OFFSET.Z)
		stand.Size, stand.Transparency = template:GetExtentsSize(), 1
		stand.CFrame = foot * CFrame.new(0, stand.Size.Y / 2, 0)
		local stall = template:Clone()
		stall:PivotTo(foot * CFrame.Angles(0, math.pi, 0)) -- its front to the path, where players arrive
		stall.Parent = stand
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sell wood"
	prompt.ObjectText = "Wood stand"
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = Config.StandRange
	prompt.Style = Enum.ProximityPromptStyle.Custom -- shown on the client's prompt card, like the racks'
	prompt:SetAttribute("Icon", "wood")
	prompt:SetAttribute("Accent", "Wood")
	prompt.Parent = stand
	prompt.Triggered:Connect(function(who: Player)
		ForestService.sellWood(who, player, stand)
	end)

	state.trees = plantForest(state.folder, origin, player.UserId, data.clearedTiles)
end

-- The space a rack would take, as a part to test trees against; never parented.
local rackProbe = Instance.new("Part")
rackProbe.Anchored = true

-- True if any standing tree on the player's plot reaches into the space a rack would take
-- (Config.RackModel's box, less a half-stud margin), whichever tile the tree grows on: a low canopy or a
-- trunk in the way. Tested against the trees' collision shapes, not their bounding boxes, so the air
-- under a high canopy is free.
function ForestService.treeInRack(player: Player, rackId: string, anchor: string, facing: number): boolean
	local state = states[player]
	local _, origin = PlotService.plotOf(player)
	if not state or not origin then
		return false
	end
	local standing = {}
	for _, tree in state.trees do
		if tree.health > 0 then
			for _, part in tree.parts do
				table.insert(standing, part)
			end
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = standing
	local centre, size = Config.RackModel(rackId, anchor, facing)
	if not centre or not size then
		return false
	end
	rackProbe.Size = size - Vector3.one
	rackProbe.CFrame = origin * CFrame.new(centre + Vector3.new(0, FLOOR_TOP, 0))
	return #Workspace:GetPartsInPart(rackProbe, params) > 0
end

-- Pays for all held wood if the player is at their own stand.
function ForestService.sellWood(who: Player, owner: Player, stand: BasePart)
	if who ~= owner then
		Log.refuse("wood.notOwner")
		return
	end
	local data = EconomyService.dataFor(who)
	local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not data or not root then
		return
	end
	if (root.Position - stand.Position).Magnitude > Config.StandRange + 2 then
		Log.refuse("wood.tooFar")
		return
	end
	local wood = data.wood
	local ok, message = Inventory.sellWood(data)
	if not ok then
		Log.refuse("wood.none")
	else
		Analytics.source(who, wood * Config.WoodValue, data.cash, Enum.AnalyticsEconomyTransactionType.Shop, "wood")
		local hasRack = false
		for id, count in data.items do
			if count > 0 and Config.ItemsById[id] and Config.ItemsById[id].category == "Rack" then
				hasRack = true
			end
		end
		if not hasRack then
			TutorialService.trigger(who, "buyRack")
		end
	end
	EconomyService.sync(who, message)
end

-- Unowned plots grow a full forest too, so the valley is woods end to end: scenery only (nobody can chop it),
-- seeded by the plot, swapped for the owner's own forest when the plot is claimed and back when they leave.
local wild: { [Model]: Folder } = {}

local function growWild(plot: Model)
	local index = tonumber(string.match(plot.Name, "^Plot(%d+)$"))
	if not index or wild[plot] or plot:GetAttribute("OwnerUserId") ~= 0 then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "WildForest"
	plantForest(folder, Config.PlotFrames[index], index, {})
	folder.Parent = plot
	wild[plot] = folder
end

local function clearWild(plot: Model)
	if wild[plot] then
		wild[plot]:Destroy()
		wild[plot] = nil
	end
end

function ForestService.start()
	for _, plot in Workspace:WaitForChild("Plots"):GetChildren() do
		if plot:IsA("Model") then
			growWild(plot)
			task.wait() -- a plot a frame
		end
	end
	EconomyService.treeInRack = ForestService.treeInRack -- racks can't go where a standing tree is
	-- A purchase adds the new tool to the ones in the backpack.
	EconomyService.onChanged(function(player: Player, data: any)
		local state = states[player]
		if not state then
			return
		end
		if clearedSignature(data) ~= state.cleared then -- the save was reset or replaced (/resetplot, /loadsave)
			ForestService.build(player, data)
		end
		if state.toolId ~= data.tool then
			giveTools(player, data)
		end
	end)
end

function ForestService.join(player: Player, data: any)
	local folder = Instance.new("Folder")
	folder.Name = "Forest"
	states[player] = { folder = folder, trees = {}, cleared = "", lastChop = 0 }
	local plot = PlotService.plotOf(player)
	if plot then
		clearWild(plot)
	end
	ForestService.build(player, data)
	states[player].connection = player.CharacterAdded:Connect(function()
		giveTools(player, data)
	end)
	if player.Character then
		giveTools(player, data)
	end
end

function ForestService.leave(player: Player)
	local state = states[player]
	if state then
		states[player] = nil
		local plot = PlotService.plotOf(player) -- still theirs: Main releases the plot after this
		if plot then
			task.defer(growWild, plot)
		end
		if state.connection then
			state.connection:Disconnect()
		end
		state.folder:Destroy()
	end
end

return ForestService
