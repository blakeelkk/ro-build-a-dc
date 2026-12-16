--!strict
-- PlotService: gives each player a plot, keeps their character on it, and builds
-- what they own as placeholder parts. Saves name slots, never world positions,
-- so a rejoining player's base is built on whichever plot is free.
--
-- World layout (review C2): Workspace.Plots.Plot<n>, each with an OwnerUserId attribute
-- (0 when free) and an Items folder holding one part per wall slot and one Model per rack.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DataCenterConfig)
local Log = require(script.Parent.Parent.Log)

local PlotService = {}

type PlotState = { index: number, model: Model, items: Folder, connection: RBXScriptConnection? }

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
local OVERHEAT_COLOR = Color3.fromRGB(255, 40, 40) -- server panels while efficiency is below 1 (v0.2)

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

-- A wall slot's position relative to the plot centre: generators on the back wall, cooling on the front.
local function wallSlotOffset(slot: string): Vector3?
	local prefix, number = string.match(slot, "^([pc])(%d+)$")
	if not prefix then
		return nil
	end
	local x = -HALF + WALL_INSET + ((tonumber(number) :: number) - 1) * SLOT_GAP
	local z = if prefix == "p" then -HALF + WALL_INSET else HALF - WALL_INSET
	return Vector3.new(x, FLOOR_TOP + ITEM_SIZE.Y / 2, z)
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

-- The player's plot model and its centre at ground level, or nil before they have one.
function PlotService.plotOf(player: Player): (Model?, Vector3?)
	local state = plots[player]
	if not state then
		return nil, nil
	end
	return state.model, Config.PlotOrigins[state.index]
end

local pickUpListeners: { (owner: Player, anchorKey: string) -> () } = {}

-- Calls listener when a plot's owner holds a rack's "Pick up" prompt. Triggers by others are ignored.
function PlotService.onPickUp(listener: (owner: Player, anchorKey: string) -> ())
	table.insert(pickUpListeners, listener)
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

local function makePrompt(action: string, objectText: string, key: Enum.KeyCode, hold: number, parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = key
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = Config.RackRange
	prompt.RequiresLineOfSight = false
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
-- replaces the placeholder look, and each server is a box on its shelf, in its bay's cell
-- (Config.BayCell). The body stays as the invisible collider.
local function buildMeshRack(template: Model, model: Model, rack: any, contents: any, cframe: CFrame, overheated: boolean)
	local mesh = template:Clone()
	local turn = if contents.turned == true then math.pi / 2 else 0
	mesh:PivotTo(cframe * CFrame.Angles(0, math.pi + turn, 0)) -- open front faces +Z, like the slot panels did
	-- centre by the visible box, not the pivot: imported meshes often keep a pivot off their centre
	mesh:PivotTo(mesh:GetPivot() + (cframe.Position - mesh:GetBoundingBox().Position))
	mesh.Parent = model
	local serverSize = template:GetAttribute("ServerSize") :: Vector3
	for key, serverId in contents.servers do
		local start, server = tonumber(key), Config.ItemsById[serverId]
		local bay, shelf = Config.SlotBay(rack, start or 1)
		-- shelf 1 is the top: a server filling N slots sits on its lowest shelf and reaches its top one
		local top = start and mesh:FindFirstChild(`Slot{shelf}`, true) :: Attachment?
		local bottom = start and server and mesh:FindFirstChild(`Slot{shelf + (server.slots :: number) - 1}`, true) :: Attachment?
		if top and bottom then
			local height = serverSize.Y + top.WorldPosition.Y - bottom.WorldPosition.Y
			local width, depth, x, z = Config.BayCell(serverSize.X, serverSize.Z, bay)
			local size = Vector3.new(width - 0.1, height, depth - 0.1)
			local cell = bottom.WorldCFrame * CFrame.new(x, height / 2, z)
			local serverTemplates = ServerStorage:FindFirstChild("ServerModels")
			local serverTemplate = serverTemplates and serverTemplates:FindFirstChild(serverId)
			if serverTemplate and serverTemplate:IsA("Model") then
				-- one unit per shelf it takes, each filling that shelf's opening, so no shelf cuts through it
				local units = Instance.new("Model")
				units.Name = `Slot{key}`
				for level = shelf, shelf + (server.slots :: number) - 1 do
					local slot = mesh:FindFirstChild(`Slot{level}`, true) :: Attachment?
					if slot then
						local unitCell = slot.WorldCFrame * CFrame.new(x, serverSize.Y / 2, z)
						fitServer(serverTemplate, unitCell, Vector3.new(size.X, serverSize.Y, size.Z), units, `Unit{level - shelf + 1}`)
					end
				end
				units.Parent = model
			else
				makePart(`Slot{key}`, size, cell, server.color, model).CanCollide = false
			end
			if overheated or not serverTemplate then -- lit front strip; a server model has its own lights
				local light = makePart(
					"Light",
					Vector3.new(size.X - 0.4, 0.2, 0.1),
					cell * CFrame.new(0, size.Y / 2 - 0.25, -size.Z / 2 - 0.05),
					if overheated then OVERHEAT_COLOR else Color3.fromRGB(110, 255, 140),
					model
				)
				light.CanCollide = false
				light.Material = Enum.Material.Neon
			end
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

-- A rack Model named after its anchor: a body sized by footprint, dressed with its mesh template when
-- ServerStorage.RackModels has one, else with placeholder panels. "Open rack" is handled by the
-- client; "Pick up" by the server, for the owner only.
local function buildRack(owner: Player, anchor: string, contents: any, origin: Vector3, parent: Instance, overheated: boolean)
	local rack = Config.ItemsById[contents.rack]
	local centre, size = Config.RackModel(contents.rack, anchor, contents.turned == true)
	if not rack or not centre or not size then
		return
	end
	local model = Instance.new("Model")
	model.Name = anchor
	model:SetAttribute("Anchor", anchor)
	model:SetAttribute("RackId", contents.rack)
	local cframe = CFrame.new(origin + centre + Vector3.new(0, FLOOR_TOP, 0))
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

	makePrompt("Open rack", rack.name, Enum.KeyCode.E, 0, body).Name = "OpenPrompt"
	local pickUp = makePrompt("Pick up", rack.name, Enum.KeyCode.F, 1, body)
	pickUp.Name = "PickUpPrompt"
	pickUp.UIOffset = Vector2.new(0, 60)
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
	character:PivotTo(CFrame.new(Config.PlotOrigins[state.index] + SPAWN_OFFSET))
end

-- Builds the plots and the ground around them. Call once, before any player joins.
function PlotService.init()
	plotFolder = Instance.new("Folder")
	plotFolder.Name = "Plots"
	plotFolder.Parent = Workspace

	-- Ground under and between the plots, unless the place already has a baseplate.
	if not Workspace:FindFirstChild("Baseplate") then
		local low, high = Config.PlotOrigins[1], Config.PlotOrigins[1]
		for _, origin in Config.PlotOrigins do
			low, high = low:Min(origin), high:Max(origin)
		end
		local margin = Config.PlotSize + 40
		local size = Vector3.new(high.X - low.X + margin, 1, high.Z - low.Z + margin)
		local centre = (low + high) / 2
		makePart("Ground", size, CFrame.new(centre.X, -0.5, centre.Z), Color3.fromRGB(70, 110, 55), plotFolder)
	end

	for index, origin in Config.PlotOrigins do
		local model = Instance.new("Model")
		model.Name = `Plot{index}`
		model:SetAttribute("OwnerUserId", 0)
		makePart(
			"Floor",
			Vector3.new(Config.PlotSize, FLOOR_TOP, Config.PlotSize),
			CFrame.new(origin + Vector3.new(0, FLOOR_TOP / 2, 0)),
			Color3.fromRGB(95, 145, 75),
			model
		)
		local items = Instance.new("Folder")
		items.Name = "Items"
		items.Parent = model
		model.Parent = plotFolder
	end
end

-- Gives the player the first free plot. If none is free, kicks them and returns false.
function PlotService.claim(player: Player): boolean
	for index = 1, Config.MaxPlots do
		if owners[index] == nil then
			local model = plotFolder:FindFirstChild(`Plot{index}`) :: Model
			owners[index] = player
			model:SetAttribute("OwnerUserId", player.UserId)
			plots[player] = { index = index, model = model, items = model:FindFirstChild("Items") :: Folder }
			return true
		end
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
	state.items:ClearAllChildren()
	local origin = Config.PlotOrigins[state.index]
	local overheated = Config.PowerAndHeat and Config.ComputeStats(data.placements).efficiency < 1
	for slot, contents in data.placements do
		if type(contents) == "string" then
			local item = Config.ItemsById[contents]
			local offset = wallSlotOffset(slot)
			if item and offset then
				makePart(slot, ITEM_SIZE, CFrame.new(origin + offset), item.color, state.items)
			end
		elseif Config.TileXY(slot) then
			buildRack(player, slot, contents, origin, state.items, overheated)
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
	state.model:SetAttribute("OwnerUserId", 0)
end

return PlotService
