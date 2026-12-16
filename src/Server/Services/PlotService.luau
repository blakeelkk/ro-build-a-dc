--!strict
-- PlotService: gives each player a plot, keeps their character on it, and builds
-- what they own as placeholder parts. Saves name slots, never world positions,
-- so a rejoining player's base is built on whichever plot is free.
--
-- World layout (review C2): Workspace.Plots.Plot<n>, each with an OwnerUserId attribute
-- (0 when free) and an Items folder holding one part per filled slot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local SPAWN_OFFSET = Vector3.new(0, FLOOR_TOP + 3, HALF - 10) -- front middle, clear of the cooling row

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
	for slot, contents in data.placements do
		local item = if type(contents) == "string" then Config.ItemsById[contents] else nil
		local offset = wallSlotOffset(slot)
		if item and offset then
			makePart(slot, ITEM_SIZE, CFrame.new(origin + offset), item.color, state.items)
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
