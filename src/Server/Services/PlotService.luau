--!strict
-- PlotService: gives each player a plot, keeps their character on it, and builds
-- what they own as placeholder parts. Saves name slots, never world positions,
-- so a rejoining player's base is built on whichever plot is free.
--
-- World layout (review C2): Workspace.Plots.Plot<n>, each with an OwnerUserId attribute
-- (0 when free) and an Items folder holding one part per wall slot and one Model per rack.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DataCenterConfig)
local BuildingService = require(script.Parent.BuildingService)
local Log = require(script.Parent.Parent.Log)

local PlotService = {}

type PlotState = { index: number, model: Model, items: Folder, connection: RBXScriptConnection?, built: string? } -- built: what the items were last drawn from

local plotFolder: Folder
local owners: { [number]: Player } = {} -- plot index -> owner
local plots: { [Player]: PlotState } = {}

local HALF = Config.PlotSize / 2
local FLOOR_TOP = 1
local WALL_INSET = 3
local SLOT_GAP = 6.5
local ITEM_SIZE = Vector3.new(4, 4, 4)
-- Just outside the plot's front edge, past the wood stand, so no rack footprint can cover it.
local SPAWN_OFFSET = Vector3.new(0, FLOOR_TOP + 3, HALF + 9)
local EMPTY_SPACE_COLOR = Color3.fromRGB(30, 30, 35)
local OVERHEAT_COLOR = Color3.fromRGB(255, 40, 40) -- server panels while their rack runs below full efficiency (too hot for its cooler)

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

-- A wall slot's position relative to the plot centre: generators along the back wall.
local function wallSlotOffset(slot: string): Vector3?
	local number = string.match(slot, "^p(%d+)$")
	if not number then
		return nil
	end
	local x = -HALF + WALL_INSET + ((tonumber(number) :: number) - 1) * SLOT_GAP
	return Vector3.new(x, FLOOR_TOP + ITEM_SIZE.Y / 2, -HALF + WALL_INSET)
end

-- True if the position is over the player's own plot (v0.4: refusals on a neighbour's plot are logged as such).
function PlotService.owns(player: Player, position: Vector3): boolean
	local state = plots[player]
	if not state then
		return false
	end
	local offset = position - Config.PlotOrigins[state.index]
	return math.abs(offset.X) <= HALF and math.abs(offset.Z) <= HALF
end

-- The player's plot model and its frame (centre at ground level, local +Z its front), or nil before they have one.
function PlotService.plotOf(player: Player): (Model?, CFrame?)
	local state = plots[player]
	if not state then
		return nil, nil
	end
	return state.model, Config.PlotFrames[state.index]
end

local pickUpListeners: { (owner: Player, anchorKey: string) -> () } = {}

-- Calls listener when a plot's owner holds a rack's "Pick up" prompt. Triggers by others are ignored.
function PlotService.onPickUp(listener: (owner: Player, anchorKey: string) -> ())
	table.insert(pickUpListeners, listener)
end

-- A generator from its template in ServerStorage.PowerModels (named by item id, front facing -Z, pivot at its base,
-- box collision), turned to face into the plot, or a placeholder block without one.
local function buildGenerator(slot: string, item: any, frame: CFrame, offset: Vector3, parent: Instance)
	local templates = ServerStorage:FindFirstChild("PowerModels")
	local template = templates and templates:FindFirstChild(item.id)
	if template and template:IsA("Model") then
		local generator = template:Clone()
		generator.Name = slot
		generator:PivotTo(frame * CFrame.new(offset.X, FLOOR_TOP, offset.Z) * CFrame.Angles(0, math.pi, 0))
		generator.Parent = parent
	else
		makePart(slot, ITEM_SIZE, frame * CFrame.new(offset), item.color, parent)
	end
end

-- The world centre of the player's rack anchored at anchorKey, or nil.
function PlotService.rackPosition(player: Player, anchorKey: string): Vector3?
	local state = plots[player]
	local model = if state and type(anchorKey) == "string" then state.items:FindFirstChild(anchorKey) else nil
	if model and model:IsA("Model") and model.PrimaryPart then
		return model.PrimaryPart.Position
	end
	return nil
end

local function makePrompt(action: string, rack: any, key: Enum.KeyCode, hold: number, parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = rack.name
	prompt.KeyboardKeyCode = key
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = Config.RackRange
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by the client on its prompt card, with this icon and accent
	prompt:SetAttribute("Icon", rack.id)
	prompt:SetAttribute("Accent", "Purple")
	prompt.Parent = parent
	return prompt
end

-- Clones a server template from ServerStorage.ServerModels (front facing -Z, axis-aligned parts, centred on
-- its pivot) into a cell of a rack, stretched on each axis to fill the cell.
local function fitServer(template: Model, cell: CFrame, size: Vector3, parent: Instance, name: string)
	local server = template:Clone()
	server.Name = name
	local _, extent = server:GetBoundingBox()
	local stretch = size / extent
	for _, part in server:GetDescendants() do
		if part:IsA("BasePart") then
			part.Size *= stretch
			part.Position *= stretch -- offsets from the centre stretch with the parts
		end
	end
	server:PivotTo(cell)
	server.Parent = parent
end

-- A rack with a mesh template in ServerStorage.RackModels (named by rack id, open front facing -Z,
-- an Attachment "Slot<n>" on shelf n's centre, a ServerSize attribute for the whole shelf): the mesh
-- replaces the placeholder look, and each server is one unit per shelf it takes, in its bay's cell of
-- that shelf's opening (Config.BayCell), so no shelf cuts through it. The body stays as the invisible collider.
local function buildMeshRack(template: Model, model: Model, rack: any, contents: any, cframe: CFrame, overheated: boolean)
	local mesh = template:Clone()
	-- the template's front faces -Z: half a turn faces it +Z (facing 0), then a quarter turn per facing
	mesh:PivotTo(cframe * CFrame.Angles(0, math.pi + (contents.facing or 0) * math.pi / 2, 0))
	-- centre by the visible box, not the pivot: imported meshes often keep a pivot off their centre
	mesh:PivotTo(mesh:GetPivot() + (cframe.Position - mesh:GetBoundingBox().Position))
	mesh.Parent = model
	local serverSize = template:GetAttribute("ServerSize") :: Vector3
	local serverTemplates = ServerStorage:FindFirstChild("ServerModels")
	for key, serverId in contents.servers do
		local start, server = tonumber(key), Config.ItemsById[serverId]
		if start and server then
			local bay, shelf = Config.SlotBay(rack, start)
			local cellSize, offset = Config.BayCell(serverSize, bay)
			local unitSize = cellSize - Vector3.new(0.1, 0.1, 0.1)
			local serverTemplate = serverTemplates and serverTemplates:FindFirstChild(serverId)
			local units = Instance.new("Model")
			units.Name = `Slot{key}`
			for level = shelf, shelf + (server.slots :: number) - 1 do -- shelf 1 is the top
				local slot = mesh:FindFirstChild(`Slot{level}`, true) :: Attachment?
				if slot then
					local name = `Unit{level - shelf + 1}`
					-- the attachment is on the shelf top, the opening's centre is half its height above
					local cell = slot.WorldCFrame * CFrame.new(offset + Vector3.new(0, serverSize.Y / 2, 0))
					if serverTemplate and serverTemplate:IsA("Model") then
						fitServer(serverTemplate, cell, unitSize, units, name)
					else
						makePart(name, unitSize, cell, server.color, units).CanCollide = false
					end
					if level == shelf and (overheated or not serverTemplate) then -- lit strip on the top unit
						local light = makePart(
							"Light",
							Vector3.new(unitSize.X - 0.4, 0.2, 0.1),
							cell * CFrame.new(0, unitSize.Y / 2 - 0.15, -unitSize.Z / 2 - 0.05),
							if overheated then OVERHEAT_COLOR else Color3.fromRGB(110, 255, 140),
							units
						)
						light.CanCollide = false
						light.Material = Enum.Material.Neon
					end
				end
			end
			units.Parent = model
		end
	end
end

-- The placeholder look: on the body's +Z face, RackBays columns of one panel per slot (shelf 1 at the
-- top), each server's panel spanning its slots in its colour.
local function buildPanels(model: Model, rack: any, contents: any, cframe: CFrame, size: Vector3, overheated: boolean)
	local slots = rack.slots :: number
	local height = (size.Y - 1) / (rack.tier :: number)
	local width = (size.X - 1) / Config.RackBays
	local function panel(name: string, first: number, count: number, color: Color3, lit: boolean)
		local bay, shelf = Config.SlotBay(rack, first)
		local top = size.Y / 2 - 0.5 - (shelf - 1) * height
		local part = makePart(
			name,
			Vector3.new(width - 0.15, count * height - 0.15, 0.2),
			cframe * CFrame.new(-(size.X - 1) / 2 + width * (bay - 0.5), top - count * height / 2, size.Z / 2 + 0.1),
			color,
			model
		)
		part.CanCollide = false
		if lit then
			part.Material = Enum.Material.Neon
		end
	end
	local covered: { [number]: boolean } = {}
	for key, serverId in contents.servers do
		local start, server = tonumber(key), Config.ItemsById[serverId]
		if start and server then
			local count = server.slots :: number
			for slot = start, start + count - 1 do
				covered[slot] = true
			end
			panel(`Slot{start}`, start, count, if overheated then OVERHEAT_COLOR else server.color, true)
		end
	end
	for slot = 1, slots do
		if not covered[slot] then
			panel(`Slot{slot}`, slot, 1, EMPTY_SPACE_COLOR, false)
		end
	end
end

local GLOWING_COOLERS = { cool_liquid = true, cool_thermo = true } -- get a PointLight in their colour

-- Turns a cooler's model so its outer face (Config's modelFace) points out from the rack's back, +Z.
local FACE_OUT = { top = CFrame.Angles(math.pi / 2, 0, 0), side = CFrame.Angles(0, -math.pi / 2, 0), back = CFrame.identity }

-- One cooler in its spot: the template turned outer face out and scaled evenly (never stretched) to fit the spot,
-- resting on its bottom and flush with the rack, or a placeholder part in the cooler's colour.
local function buildCoolerUnit(spot: any, at: CFrame, holder: Model, name: string)
	local cooler = Config.ItemsById[spot.id]
	local templates = ServerStorage:FindFirstChild("CoolerModels")
	local template = templates and templates:FindFirstChild(spot.id)
	local unit: Instance
	if template and template:IsA("Model") then
		local copy = template:Clone()
		local turn = FACE_OUT[cooler.modelFace]
		local _, unturned = copy:GetBoundingBox()
		local extent = turn:VectorToWorldSpace(unturned):Abs()
		local scale = math.min(spot.size.X / extent.X, spot.size.Y / extent.Y, spot.size.Z / extent.Z)
		copy:ScaleTo(copy:GetScale() * scale)
		copy:PivotTo(at * CFrame.new(0, (extent.Y * scale - spot.size.Y) / 2, (extent.Z * scale - spot.size.Z) / 2) * turn)
		copy.Name = name
		copy.Parent = holder
		unit = copy
	else
		local part = makePart(name, spot.size, at, cooler.color, holder)
		part.CanCollide = false
		if GLOWING_COOLERS[spot.id] then
			part.Material = Enum.Material.Neon
		end
		unit = part
	end
	if GLOWING_COOLERS[spot.id] then -- the coolant's or the plasma's glow
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = cooler.color, 8, 1.5
		light.Parent = if unit:IsA("BasePart") then unit else unit:FindFirstChildWhichIsA("BasePart", true)
	end
end

-- The rack's coolers in their spots on its back (Config.CoolerLayout), from the templates in
-- ServerStorage.CoolerModels: named by item id and centred.
local function buildCooler(model: Model, contents: any, cframe: CFrame)
	local spots = Config.CoolerLayout(contents.rack, Config.RackCoolers(contents))
	if not spots or #spots == 0 then
		return
	end
	local frame = cframe * CFrame.Angles(0, math.pi + (contents.facing or 0) * math.pi / 2, 0)
	local holder = Instance.new("Model")
	holder.Name = "Cooler"
	for i, spot in spots do
		buildCoolerUnit(spot, frame * CFrame.new(spot.offset), holder, `Unit{i}`)
	end
	holder.Parent = model
end

-- A rack Model named after its anchor: a body sized by footprint, dressed with its mesh template when
-- ServerStorage.RackModels has one, else with placeholder panels. "Open rack" is handled by the
-- client; "Pick up" by the server, for the owner only. heat (Config.HeatLevel) above 0 makes each client's
-- HeatController flash it red or set it on fire.
local function buildRack(owner: Player, anchor: string, contents: any, frame: CFrame, parent: Instance, heat: number)
	local overheated = heat > 0
	local rack = Config.ItemsById[contents.rack]
	local centre, size = Config.RackModel(contents.rack, anchor, contents.facing)
	if not rack or not centre or not size then
		return
	end
	local model = Instance.new("Model")
	model.Name = anchor
	model:SetAttribute("Anchor", anchor)
	model:SetAttribute("RackId", contents.rack)
	if overheated then
		model:SetAttribute("Heat", heat)
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the tag arrives with the parts it needs
		CollectionService:AddTag(model, "HotRack")
	end
	local cframe = frame * CFrame.new(centre + Vector3.new(0, FLOOR_TOP, 0))
	local body = makePart("Body", size, cframe, rack.color, model)
	model.PrimaryPart = body

	local templates = ServerStorage:FindFirstChild("RackModels")
	local template = templates and templates:FindFirstChild(contents.rack)
	if template and template:IsA("Model") then
		body.Transparency = 1
		buildMeshRack(template, model, rack, contents, cframe, overheated)
	else
		buildPanels(model, rack, contents, cframe, size, overheated)
	end
	buildCooler(model, contents, cframe)

	makePrompt("Open rack", rack, Enum.KeyCode.E, 0, body).Name = "OpenPrompt"
	local pickUp = makePrompt("Pick up", rack, Enum.KeyCode.F, 1, body)
	pickUp.Name = "PickUpPrompt"
	pickUp.Triggered:Connect(function(who: Player)
		if who ~= owner then
			return
		end
		for _, listener in pickUpListeners do
			listener(owner, anchor)
		end
	end)
	model.Parent = parent
end

local function moveToPlot(player: Player, character: Model)
	local state = plots[player]
	if not state or not character:WaitForChild("HumanoidRootPart", 5) then
		return
	end
	character:PivotTo(Config.PlotFrames[state.index] * CFrame.new(SPAWN_OFFSET))
end

-- Builds the plots and the ground around them. Call once, before any player joins.
function PlotService.init()
	plotFolder = Instance.new("Folder")
	plotFolder.Name = "Plots"
	plotFolder.Parent = Workspace

	-- Clients draw the placement previews from the rack and building models (ServerStorage isn't replicated).
	for _, name in { "RackModels", "BuildingModels" } do
		local models = ServerStorage:FindFirstChild(name)
		if models then
			models:Clone().Parent = ReplicatedStorage
		end
	end

	-- The ground is MapService's terrain, built before this.
	for index, frame in Config.PlotFrames do
		local model = Instance.new("Model")
		model.Name = `Plot{index}`
		model:SetAttribute("OwnerUserId", 0)
		local floor = makePart(
			"Floor",
			Vector3.new(Config.PlotSize, FLOOR_TOP, Config.PlotSize),
			frame * CFrame.new(0, FLOOR_TOP / 2, 0),
			Color3.fromRGB(95, 145, 75),
			model
		)
		-- Hidden, flush with the terrain's grass, so the trees grow out of the ground; still solid, still
		-- what the placement preview aims at.
		floor.Transparency, floor.CastShadow = 1, false
		local items = Instance.new("Folder")
		items.Name = "Items"
		items.Parent = model
		model.Parent = plotFolder
	end
end

-- Gives the player the first free plot (or plot `only`, for /plot). If none is free, kicks them and returns false.
function PlotService.claim(player: Player, only: number?): boolean
	for index = only or 1, only or Config.MaxPlots do
		if owners[index] == nil then
			local model = plotFolder:FindFirstChild(`Plot{index}`) :: Model
			owners[index] = player
			model:SetAttribute("OwnerUserId", player.UserId)
			plots[player] = { index = index, model = model, items = model:FindFirstChild("Items") :: Folder }
			return true
		end
	end
	if only then
		return false -- /plot asked for a taken plot: stay put
	end
	Log.warn("Plot", "server full", { user = player.UserId })
	player:Kick("This server is full.")
	return false
end

-- Rebuilds the parts for everything the player has placed.
function PlotService.build(player: Player, data: any)
	local state = plots[player]
	if not state then
		return
	end
	local frame = Config.PlotFrames[state.index]
	BuildingService.build(state.model, frame, data.building)
	local stats = Config.ComputeStats(data.placements)
	local hot = {}
	for anchor, rack in stats.racks do
		hot[anchor] = if Config.PowerAndHeat then Config.HeatLevel(rack.efficiency) else 0
	end
	-- Rebuild the racks only when they'd look different, so buying a wall doesn't redraw (and flash) every rack.
	local signature = HttpService:JSONEncode({ data.placements, hot })
	if state.built == signature then
		return
	end
	state.built = signature
	state.items:ClearAllChildren()
	for slot, contents in data.placements do
		if type(contents) == "string" then
			local item = Config.ItemsById[contents]
			local offset = wallSlotOffset(slot)
			if item and offset then
				buildGenerator(slot, item, frame, offset, state.items)
			end
		elseif Config.TileXY(slot) then
			buildRack(player, slot, contents, frame, state.items, hot[slot])
		end
	end
end

-- Builds the player's base and puts their character on the plot, now and on every respawn (review C3).
function PlotService.join(player: Player, data: any)
	local state = plots[player]
	if not state then
		return
	end
	PlotService.build(player, data)
	state.connection = player.CharacterAdded:Connect(function(character)
		moveToPlot(player, character)
	end)
	if player.Character then
		task.spawn(moveToPlot, player, player.Character)
	end
end

-- Clears and frees the player's plot. Safe to call more than once.
function PlotService.release(player: Player)
	local state = plots[player]
	if not state then
		return
	end
	plots[player] = nil
	owners[state.index] = nil
	if state.connection then
		state.connection:Disconnect()
	end
	state.items:ClearAllChildren()
	BuildingService.clear(state.model)
	state.model:SetAttribute("OwnerUserId", 0)
end

return PlotService
