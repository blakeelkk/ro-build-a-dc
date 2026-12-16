--!strict
-- ForestService (v0.3): the trees on each plot, the axe, chopping, and the wood stand.
-- The server picks which tree a swing hits (the nearest standing tree on the player's own
-- plot within Config.ChopRange), so a client can never name a tree, or one on another plot.
-- Tree health lives only on the server and resets on rejoin; felled trees are saved as
-- cleared tiles once a tile's last tree falls.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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
local FLOOR_TOP = 1 -- the plot floor's top, as in PlotService
local WALL_MARGIN = 8 -- keeps trees off the generator and cooling rows along the plot's front and back
local STAND_OFFSET = Vector3.new(-4, 1.5, 4) -- from the starting tile's centre, beside its rack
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
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(260, 50)
	billboard.AlwaysOnTop = true
	billboard.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "Tile cleared! Room for a rack"
	text.TextColor3 = Color3.fromRGB(255, 220, 90)
	text.TextStrokeTransparency = 0.3
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.Parent = billboard
	TweenService:Create(billboard, TweenInfo.new(2), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 2.2)
end

local function chop(player: Player)
	local state = states[player]
	local data = EconomyService.dataFor(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not state or not data or not root then
		return
	end
	local tool = Config.ItemsById[data.tool]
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

-- Gives the player their best axe, replacing any older one. Built in code: a Handle and a head.
local function giveAxe(player: Player, toolId: string)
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
	local item = Config.ItemsById[toolId]
	local tool = Instance.new("Tool")
	tool.Name = item.name
	tool.CanBeDropped = false
	tool:SetAttribute("DataCenterAxe", true)
	local handle = Instance.new("Part")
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
	-- Activated fires on the server too, so no remote is needed (review: server picks the tree).
	tool.Activated:Connect(function()
		local swing = Instance.new("StringValue") -- the default Animate script plays a slash for this
		swing.Name = "toolanim"
		swing.Value = "Slash"
		swing.Parent = tool
		Debris:AddItem(swing, 1)
		chop(player)
	end)
	tool.Parent = backpack
	states[player].toolId = toolId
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

	-- The wood stand, in the starting clearing. Selling goes through its prompt.
	local clearing = origin + (Config.TileOffset(Config.StartingTiles[1]) :: Vector3) + Vector3.new(0, FLOOR_TOP, 0)
	local stand = makePart("WoodStand", Vector3.new(3, 3, 3), CFrame.new(clearing + STAND_OFFSET), Color3.fromRGB(160, 110, 60), state.folder)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sell wood"
	prompt.ObjectText = "Wood stand"
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = Config.StandRange
	prompt.Parent = stand
	prompt.Triggered:Connect(function(who: Player)
		ForestService.sellWood(who, player, stand)
	end)

	local half = Config.PlotSize / 2
	for _, key in Config.TileKeys do
		if not data.clearedTiles[key] then
			local count, hits, wood = Config.TreesFor(key)
			local tileCentre = (Config.TileOffset(key) :: Vector3) + Vector3.new(0, FLOOR_TOP, 0)
			local ring = math.max(math.abs(tileCentre.X), math.abs(tileCentre.Z)) / Config.TileSize
			local height = 7 + ring * 2
			for _, spot in TREE_SPOTS[count] do
				local z = math.clamp(tileCentre.Z + spot.Y, -half + WALL_MARGIN, half - WALL_MARGIN)
				local base = CFrame.new(origin + Vector3.new(tileCentre.X + spot.X, tileCentre.Y, z))
				local trunk = makePart("Trunk", Vector3.new(2, height, 2), base * CFrame.new(0, height / 2, 0), TRUNK_COLOR, state.folder)
				local leaves = makePart("Leaves", Vector3.new(7, 7, 7), base * CFrame.new(0, height + 1.5, 0), LEAF_COLOR, state.folder)
				leaves.Shape = Enum.PartType.Ball
				leaves.CanCollide = false
				table.insert(state.trees, { tile = key, parts = { trunk, leaves }, base = base, health = hits, wood = wood })
			end
		end
	end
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

function ForestService.start()
	-- A newer axe after a purchase replaces the one in hand.
	EconomyService.onChanged(function(player: Player, data: any)
		local state = states[player]
		if not state then
			return
		end
		if clearedSignature(data) ~= state.cleared then -- the save was reset or replaced (/resetplot, /loadsave)
			ForestService.build(player, data)
		end
		if state.toolId ~= data.tool then
			giveAxe(player, data.tool)
		end
	end)
end

function ForestService.join(player: Player, data: any)
	local folder = Instance.new("Folder")
	folder.Name = "Forest"
	states[player] = { folder = folder, trees = {}, cleared = "", lastChop = 0 }
	ForestService.build(player, data)
	states[player].connection = player.CharacterAdded:Connect(function()
		giveAxe(player, data.tool)
	end)
	if player.Character then
		giveAxe(player, data.tool)
	end
end

function ForestService.leave(player: Player)
	local state = states[player]
	if state then
		states[player] = nil
		if state.connection then
			state.connection:Disconnect()
		end
		state.folder:Destroy()
	end
end

return ForestService
