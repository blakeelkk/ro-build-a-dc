--!strict
-- PlacementController: the see-through preview for placing a rack from the inventory.
-- The hovered tile on the player's own plot is the rack's anchor (lowest x, lowest y).
-- Green when every covered tile is cleared and free, red otherwise; the server decides either way.
-- Inputs go through an InputContext built here, enabled only while the preview is open.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local UIController = require(script.Parent.UIController)

local PlacementController = {}

local GREEN = Color3.fromRGB(80, 220, 120)
local RED = Color3.fromRGB(230, 70, 70)
local TAP = 44
local FLOOR_TOP = 1 -- the plot floor's top, as in PlotService
local HALF = Config.PlotSize / 2

local player = Players.LocalPlayer
local rackId: string? = nil
local turned = false
local anchor: string? = nil
local preview: Part
local bar: Frame
local context: InputContext

local function ownPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot :: Model
		end
	end
	return nil
end

local function fits(tiles: { string }?): boolean
	local state = UIController.getState()
	if not tiles or not state then
		return false
	end
	for _, tile in tiles do
		if not state.clearedTiles[tile] or state.takenTiles[tile] then
			return false
		end
	end
	return true
end

-- Moves the preview to the tile under a viewport point (or keeps it if the point misses the floor).
local function aimAt(viewportPoint: Vector2)
	local plot = ownPlot()
	local floor = plot and plot:FindFirstChild("Floor")
	local camera = Workspace.CurrentCamera
	if not rackId or not floor or not camera then
		return
	end
	local ray = camera:ViewportPointToRay(viewportPoint.X, viewportPoint.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if hit then
		local origin = (floor :: BasePart).Position
		local x = math.floor((hit.Position.X - origin.X + HALF) / Config.TileSize) + 1
		local y = math.floor((hit.Position.Z - origin.Z + HALF) / Config.TileSize) + 1
		anchor = `{x},{y}`
	end
	local centre, size = Config.RackModel(rackId, anchor or "", turned)
	local anchorOffset = Config.TileOffset(anchor or "")
	if not centre and anchorOffset then
		-- Hanging off the grid edge: draw it where it would stand (shown red, since RackTiles is nil).
		local cornerCentre, cornerSize = Config.RackModel(rackId, "1,1", turned)
		centre = (cornerCentre :: Vector3) - (Config.TileOffset("1,1") :: Vector3) + anchorOffset
		size = cornerSize
	end
	if centre and size then
		local origin = (floor :: BasePart).Position
		preview.Size = size
		preview.CFrame = CFrame.new(Vector3.new(origin.X, 0, origin.Z) + centre + Vector3.new(0, FLOOR_TOP, 0))
		preview.Color = if fits(Config.RackTiles(rackId, anchor :: string, turned)) then GREEN else RED
		preview.Parent = Workspace.CurrentCamera
	else
		preview.Parent = nil -- off the grid: nothing to show until the pointer is back over the plot
	end
end

local function close()
	rackId, anchor = nil, nil
	preview.Parent = nil
	bar.Visible = false
	context.Enabled = false
end

local function open(id: string)
	rackId, turned, anchor = id, false, nil
	bar.Visible = true
	context.Enabled = true
	aimAt(UserInputService:GetMouseLocation())
end

local function turn()
	if rackId then
		turned = not turned
		aimAt(UserInputService:GetMouseLocation())
	end
end

local function place()
	local id, key = rackId, anchor
	if not id or not key then
		return
	end
	UIController.request("placeRack", id, key, turned, function(ok: boolean)
		if ok and rackId == id then
			close()
		end
	end)
end

-- A click on a button or panel isn't a click on the world.
local function pointerOverUi(): boolean
	local point = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	return #player:WaitForChild("PlayerGui"):GetGuiObjectsAtPosition(point.X, point.Y) > 0
end

local function action(name: string, bindings: { Enum.KeyCode }, onPressed: () -> ())
	local inputAction = Instance.new("InputAction")
	inputAction.Name = name
	for _, keyCode in bindings do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = keyCode
		binding.Parent = inputAction
	end
	inputAction.Pressed:Connect(onPressed)
	inputAction.Parent = context
end

function PlacementController.start()
	preview = Instance.new("Part")
	preview.Name = "RackPreview"
	preview.Anchored = true
	preview.CanCollide = false
	preview.CanQuery = false
	preview.CanTouch = false
	preview.Transparency = 0.5
	preview.Material = Enum.Material.SmoothPlastic

	context = Instance.new("InputContext")
	context.Name = "PlacementContext"
	context.Enabled = false
	context.Parent = script
	action("Turn", { Enum.KeyCode.R, Enum.KeyCode.ButtonY }, turn)
	action("Place", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonA }, function()
		if not pointerOverUi() then
			place()
		end
	end)
	action("Cancel", { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }, close) -- Escape is reserved for the Roblox menu

	local gui = Instance.new("ScreenGui")
	gui.Name = "PlacementUI"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(3 * 120 + 2 * 8, TAP)
	bar.Position = UDim2.new(0.5, 0, 1, -TAP - 24)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.BackgroundTransparency = 1
	bar.Visible = false
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar
	for order, spec in { { "Turn (R)", Color3.fromRGB(60, 120, 220), turn }, { "Place", Color3.fromRGB(45, 160, 90), place }, { "Cancel (Q)", Color3.fromRGB(190, 60, 60), close } } do
		local b = Instance.new("TextButton")
		b.Text = spec[1] :: string
		b.Size = UDim2.fromOffset(120, TAP)
		b.BackgroundColor3 = spec[2] :: Color3
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 18
		b.LayoutOrder = order
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = b
		b.Activated:Connect(spec[3] :: () -> ())
		b.Parent = bar
	end

	-- Desktop and gamepad: follow the pointer every frame. Touch: move on a tap in the world.
	RunService.RenderStepped:Connect(function()
		if rackId and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			aimAt(UserInputService:GetMouseLocation())
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processedByUi: boolean)
		if rackId and not processedByUi then
			aimAt(position + GuiService:GetGuiInset())
		end
	end)

	UIController.placeRackHandler = open
end

return PlacementController
