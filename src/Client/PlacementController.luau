--!strict
-- PlacementController: the see-through preview for placing a rack from the inventory: a silhouette of the
-- rack's own mesh (ReplicatedStorage.RackModels, copied there by PlotService) and a green arrow on the floor
-- pointing out of its front. Turn steps clockwise through the four facings (Config.ValidFacing), around
-- the tile under the pointer (see footprintAt). The rack's anchor (lowest x, lowest y) is sent to the server.
-- Green when every covered tile is cleared and free, red otherwise; the server decides either way.
-- Inputs go through an InputContext built here, enabled only while the preview is open.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local UIController = require(script.Parent.UIController)
local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local PlacementController = {}

local GREEN = Color3.fromRGB(80, 220, 120)
local RED = Color3.fromRGB(230, 70, 70)
local TAP = 44
local FLOOR_TOP = 1 -- the plot floor's top, as in PlotService
local HALF = Config.PlotSize / 2

local player = Players.LocalPlayer
local rackId: string? = nil
local facing = 0
local anchor: string? = nil
local lastPoint = Vector2.zero -- the viewport point the preview was last aimed at
local centreTile: Vector2? = nil -- the footprint's centre, in tile coordinates
local preview: Model? = nil -- the rack silhouette, rebuilt for each rack
local arrow: Model
local bar: Frame
local barLabel: TextLabel -- the rack in hand and how many are left
local context: InputContext

-- Makes every part of a model a see-through, non-colliding ghost (BuildController uses this and the arrow too).
function PlacementController.ghost(model: Model, keepTexture: boolean?)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Transparency = 0.5
			part.Material, part.MaterialVariant = Enum.Material.SmoothPlastic, ""
			if part:IsA("MeshPart") and not keepTexture then
				part.TextureID = ""
			elseif part:IsA("PartOperation") then
				part.UsePartColor = true
			end
		elseif part:IsA("Light") then
			part:Destroy()
		end
	end
end

-- The rack's mesh as a silhouette, or a plain box when there's no mesh for it.
local function buildPreview(id: string): Model
	local models = ReplicatedStorage:FindFirstChild("RackModels")
	local template = models and models:FindFirstChild(id)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		local _, size = Config.RackModel(id, "1,1", 0)
		model = Instance.new("Model")
		local box = Instance.new("Part")
		box.Size = size or Vector3.one
		box.Parent = model
		model.PrimaryPart = box
	end
	model.Name = "RackPreview"
	PlacementController.ghost(model)
	return model
end

-- An arrow lying flat, pointing along -Z from its pivot: a shaft and two head bars, solid and glowing so it
-- reads from a distance; aimAt colours it like the silhouette.
function PlacementController.buildArrow(): Model
	local model = Instance.new("Model")
	model.Name = "FacingArrow"
	local function piece(size: Vector3, at: CFrame)
		local part = Instance.new("Part")
		part.Size, part.CFrame = size, at
		part.Parent = model
	end
	piece(Vector3.new(1, 0.3, 4), CFrame.new(0, 0, -2))
	for _, side in { 1, -1 } do
		piece(Vector3.new(1, 0.3, 2.6), CFrame.new(0, 0, -4) * CFrame.Angles(0, side * math.pi / 4, 0) * CFrame.new(0, 0, 1.05))
	end
	PlacementController.ghost(model)
	for _, child in model:GetChildren() do
		local part = child :: BasePart
		part.Transparency = 0
		part.Material = Enum.Material.Neon
	end
	model.WorldPivot = CFrame.new()
	return model
end

-- The plot's frame at ground level (local +Z is its front), from its floor; south-bank plots are turned half round.
local function frameOf(floor: Instance): CFrame
	local part = floor :: BasePart
	return part.CFrame - Vector3.new(0, part.Position.Y, 0)
end

local function ownPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot :: Model
		end
	end
	return nil
end

local rackProbe = Instance.new("Part") -- the space the rack would take, to test trees against; never parented
rackProbe.Anchored = true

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
	-- A neighbouring tile's tree reaching into the space the rack would take blocks it too, as the server checks
	local plot = ownPlot()
	local forest = plot and plot:FindFirstChild("Forest")
	local floor = plot and plot:FindFirstChild("Floor")
	local centre, size = Config.RackModel(rackId :: string, anchor :: string, facing)
	if forest and floor and centre and size then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { forest }
		rackProbe.Size = size - Vector3.one -- the same half-stud margin as the server
		rackProbe.CFrame = frameOf(floor) * CFrame.new(centre + Vector3.new(0, FLOOR_TOP, 0))
		if #Workspace:GetPartsInPart(rackProbe, params) > 0 then -- real shapes, not bounding boxes
			return false
		end
	end
	return true
end

-- Where a rack's tiles go for the pointer at (u, v), in tiles from the grid's corner, and the facing.
-- A long rack keeps the tile under the pointer and trails its other tiles behind its front, so each turn
-- swings it around that tile like a clock hand; a square rack is centred on the pointer and turns in
-- place. Returns the anchor tile (lowest x, lowest y, may be off the grid) and the footprint's centre
-- in tile coordinates (tile 1's centre is 1).
local function footprintAt(id: string, u: number, v: number, turnedTo: number): (number, number, Vector2)
	local size = Config.ItemsById[id].size :: { number }
	if size[1] == size[2] then
		local n = size[1]
		local x = math.clamp(math.floor(u - n / 2 + 0.5) + 1, 1, Config.GridSize - n + 1)
		local y = math.clamp(math.floor(v - n / 2 + 0.5) + 1, 1, Config.GridSize - n + 1)
		return x, y, Vector2.new(x + (n - 1) / 2, y + (n - 1) / 2)
	end
	local px = math.clamp(math.floor(u) + 1, 1, Config.GridSize)
	local py = math.clamp(math.floor(v) + 1, 1, Config.GridSize)
	local angle = turnedTo * math.pi / 2
	local trail = math.max(size[1], size[2]) - 1
	local bx = px - math.round(math.sin(angle)) * trail -- behind the front: facing 0's front is +y (+Z)
	local by = py - math.round(math.cos(angle)) * trail
	return math.min(px, bx), math.min(py, by), Vector2.new((px + bx) / 2, (py + by) / 2)
end

-- Moves the preview under a viewport point (or keeps it if the point misses the floor).
local function aimAt(viewportPoint: Vector2)
	local plot = ownPlot()
	local floor = plot and plot:FindFirstChild("Floor")
	local camera = Workspace.CurrentCamera
	if not rackId or not floor or not camera then
		return
	end
	lastPoint = viewportPoint
	local ray = camera:ViewportPointToRay(viewportPoint.X, viewportPoint.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if hit then
		local point = frameOf(floor):PointToObjectSpace(hit.Position)
		local u = (point.X + HALF) / Config.TileSize
		local v = (point.Z + HALF) / Config.TileSize
		local x, y, middle = footprintAt(rackId, u, v, facing)
		anchor, centreTile = `{x},{y}`, middle
	end
	local _, size = Config.RackModel(rackId, "1,1", facing) -- the size for this facing; "1,1" always fits
	local model = preview :: Model
	if centreTile and size then
		local frame = frameOf(floor)
		local gridMiddle = (Config.GridSize + 1) / 2
		local centre = Vector3.new((centreTile.X - gridMiddle) * Config.TileSize, size.Y / 2, (centreTile.Y - gridMiddle) * Config.TileSize)
		local at = frame:PointToWorldSpace(centre + Vector3.new(0, FLOOR_TOP, 0))
		-- the same turn PlotService gives the rack: its mesh's front is -Z, facing 0 points it +Z (in the plot's frame)
		local angle = facing * math.pi / 2
		model:PivotTo(CFrame.new(at) * frame.Rotation * CFrame.Angles(0, math.pi + angle, 0))
		model:PivotTo(model:GetPivot() + (at - model:GetBoundingBox().Position))
		local color = if fits(Config.RackTiles(rackId, anchor :: string, facing)) then GREEN else RED
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = color
			end
		end
		for _, part in arrow:GetChildren() do
			(part :: BasePart).Color = color
		end
		model.Parent = Workspace.CurrentCamera
		-- the arrow starts just past the rack's front edge, flat on the floor, pointing away from it
		local front = frame:VectorToWorldSpace(Vector3.new(math.sin(angle), 0, math.cos(angle)))
		local reach = (if facing % 2 == 0 then size.Z else size.X) / 2 + 0.5
		local start = Vector3.new(at.X, FLOOR_TOP + 0.2, at.Z) + front * reach
		arrow:PivotTo(CFrame.lookAt(start, start + front))
		arrow.Parent = Workspace.CurrentCamera
	else
		model.Parent = nil -- not over the plot yet: nothing to show
		arrow.Parent = nil
	end
end

local function close()
	rackId, anchor, centreTile = nil, nil, nil
	if preview then
		preview:Destroy()
		preview = nil
	end
	arrow.Parent = nil
	bar.Visible = false
	context.Enabled = false
	ProximityPromptService.Enabled = true
end

local function updateLabel(id: string, left: number)
	barLabel.Text = `{Config.ItemsById[id].name} ×{left}`
end

local function open(id: string)
	if preview then
		preview:Destroy()
	end
	rackId, facing, anchor, centreTile = id, 0, nil, nil
	preview = buildPreview(id)
	bar.Position = UIKit.bottomLeft(bar.Size.X.Offset)
	ProximityPromptService.Enabled = false -- the prompt card would share the corner
	local state = UIController.getState()
	updateLabel(id, if state then state.inventory[id] or 0 else 0)
	bar.Visible = true
	context.Enabled = true
	aimAt(UserInputService:GetMouseLocation())
end

local function turn()
	if rackId then
		facing = (facing + 3) % 4 -- clockwise seen from above: +Z, -X, -Z, +X
		aimAt(lastPoint) -- the same spot (on touch the mouse location isn't where the player tapped)
	end
end

local function place()
	local id, key = rackId, anchor
	if not id or not key then
		return
	end
	local state = UIController.getState()
	local left = (if state then state.inventory[id] or 0 else 0) - 1 -- unplaced after this one
	UIController.request("placeRack", id, key, facing, function(ok: boolean)
		if ok and rackId == id then
			if left > 0 then
				updateLabel(id, left)
				aimAt(lastPoint) -- more of this rack: stay in placement, same facing, for the next one
			else
				close()
			end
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
	arrow = PlacementController.buildArrow()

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
	bar.Size = UDim2.fromOffset(3 * 120 + 2 * 8, TAP * 2 + 8) -- placed bottom left by open()
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.BackgroundTransparency = 1
	bar.Visible = false
	bar.Parent = gui
	barLabel = UIKit.strip(bar.Size.X.Offset, bar)
	local row = Instance.new("Frame")
	row.Size, row.Position = UDim2.new(1, 0, 0, TAP), UDim2.fromOffset(0, TAP + 8)
	row.BackgroundTransparency = 1
	row.Parent = bar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	UIKit.scaled(gui)
	-- each action's key sits in a chip on its corner
	for order, spec in { { "Turn", "Blue", turn, "R" }, { "Place", "Green", place }, { "Cancel", "Red", close, "Q" } } do
		local b = UIKit.button(spec[1] :: string, spec[2] :: string, UDim2.fromOffset(120, TAP), row, spec[3] :: () -> ())
		b.LayoutOrder = order
		if spec[4] then
			UIKit.keybind(spec[4] :: string, b)
		end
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
