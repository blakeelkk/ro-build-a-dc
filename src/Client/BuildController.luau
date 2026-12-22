--!strict
-- BuildController (v0.5): laying floors, placing wall and roof pieces, picking them up, and the tier-up banner.
-- Three modes, one at a time, each with a bar of buttons at the bottom left:
--   floor:  click cleared tiles to lay a floor (or, switched to Remove, floored tiles to take it up)
--   piece:  a see-through ghost of the piece follows the pointer, snapping to the nearest tile edge (walls,
--           gables, eaves) or tile (roof pieces). R turns it, Q / E (or the ▼ ▲ buttons) lower and raise a roof.
--   pickup: click a placed wall, roof or edge piece to move it back to the inventory.
-- Green when the shared Building checks would pass, red otherwise; the server decides either way.
-- Inputs go through an InputContext, enabled only while a mode is on, as PlacementController does.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent.AudioController)
local Building = require(ReplicatedStorage:WaitForChild("Building"))
local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local UIController = require(script.Parent.UIController)
local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local BuildController = {}

local FANFARE = "rbxassetid://72113358333237" -- "W18_Level_Up_Fanfare", original free SFX by Iampopo1701 (Creator Store)
local GREEN = Color3.fromRGB(80, 220, 120)
local RED = Color3.fromRGB(230, 70, 70)
local TAP = 44
local FLOOR_TOP = 1 -- the plot floor's top, as in PlotService
local T = Config.TileSize
local MID = (Config.GridSize + 1) / 2

local player = Players.LocalPlayer
local mode: "floor" | "piece" | "pickup" | nil = nil
local removing = false -- floor mode: taking floors up instead of laying them
local pieceId: string? = nil
local facing = 0
local height = Config.RoofMin
local target: string? = nil -- the tile or edge under the pointer
local lastPoint = Vector2.zero
local ghost: BasePart? = nil
local highlight: Highlight
local picked: Model? = nil -- pickup mode: the piece under the pointer
local context: InputContext
local bar: Frame
local barLabel: TextLabel
local buttons: { [string]: ImageButton } = {}
local rowLayout: UIListLayout
local barScale: UIScale

local function ownPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot :: Model
		end
	end
	return nil
end

-- The plot's frame at ground level (local +Z is its front), from its floor; south-bank plots are turned half round.
local function frameOf(floor: BasePart): CFrame
	return floor.CFrame - Vector3.new(0, floor.Position.Y, 0)
end

local function pieceItem(): any
	return if pieceId then Config.ItemsById[pieceId] else nil
end

local function isEdgePiece(): boolean
	local item = pieceItem()
	return item ~= nil and (item.category == "Wall" or Config.RoofEdgeKinds[item.kind] == true)
end

local function storey(): Building.Storey?
	local state = UIController.getState()
	return if state and state.building then state.building.storeys["0"] else nil
end

-- What the pointer is over: a tile ("x,y") and the nearest edge of it ("x,y,n" or "x,y,w"), or nil off the plot.
local function pointAt(viewportPoint: Vector2): (string?, string?)
	local plot = ownPlot()
	local floor = plot and plot:FindFirstChild("Floor") :: BasePart?
	local camera = Workspace.CurrentCamera
	if not floor or not camera then
		return nil, nil
	end
	local ray = camera:ViewportPointToRay(viewportPoint.X, viewportPoint.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { floor }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	if not hit then
		return nil, nil
	end
	local p = frameOf(floor):PointToObjectSpace(hit.Position)
	local u, v = p.X / T + MID - 0.5, p.Z / T + MID - 0.5 -- tile 1 runs 0..1
	local x, y = math.floor(u) + 1, math.floor(v) + 1
	if x < 1 or y < 1 or x > Config.GridSize or y > Config.GridSize then
		return nil, nil
	end
	local fx, fy = u - (x - 1), v - (y - 1)
	local nearest = math.min(fy, 1 - fy, fx, 1 - fx)
	local edge = if nearest == fy then `{x},{y},n` elseif nearest == 1 - fy then `{x},{y + 1},n` elseif nearest == fx then `{x},{y},w` else `{x + 1},{y},w`
	return `{x},{y}`, edge
end

-- True if the server's checks would pass for the current mode and target (it decides either way).
local function looksValid(): boolean
	local state = UIController.getState()
	local s = storey()
	if not state or not s or not target then
		return false
	end
	if mode == "floor" then
		return if removing then s.floors[target] == true else (state.clearedTiles[target] == true and not s.floors[target])
	end
	local item = pieceItem()
	if not item then
		return false
	end
	local function spare(replacing: string?): boolean
		return (state.inventory[item.id] or 0) + (if replacing == item.id then 1 else 0) >= 1
	end
	if item.category == "Wall" then
		local a, b = Building.EdgeTiles(target)
		if not (a or b) or not ((a and s.floors[a]) or (b and s.floors[b])) or not spare(s.walls[target]) then
			return false
		end
		for _, rack in state.racks do
			if table.find(Building.RackEdges(rack.id, rack.anchor, rack.facing or 0), target) then
				return false
			end
		end
		return true
	elseif isEdgePiece() then
		local a, b = Building.EdgeTiles(target)
		return ((a ~= nil and s.roofs[a] ~= nil) or (b ~= nil and s.roofs[b] ~= nil)) and spare(s.edges[target])
	end
	local old = s.roofs[target]
	if not s.floors[target] or not Building.ValidRoofHeight(height) or not spare(old and old.id) then
		return false
	end
	local trial = table.clone(s)
	trial.roofs = table.clone(s.roofs)
	trial.roofs[target] = { id = item.id, height = height, facing = facing }
	local unheld = Building.UnheldRoofs(trial, function(wallId: string): number
		return Config.WallHeight[Config.ItemsById[wallId].buildTier :: string]
	end)
	return table.find(unheld, target) == nil
end

-- The ghost's CFrame and size for the current target, in plot space (nil when there's nothing to show).
local function ghostPose(): (CFrame?, Vector3?, string?)
	if not target then
		return nil, nil, nil
	end
	local function tileCentre(x: number, y: number, h: number): Vector3
		return Vector3.new((x - MID) * T, h, (y - MID) * T)
	end
	if mode == "floor" then
		local x, y = Config.TileXY(target)
		return CFrame.new(tileCentre(x :: number, y :: number, FLOOR_TOP + 0.3)), Vector3.new(T, 0.6, T), "Part"
	end
	local item = pieceItem()
	if not item then
		return nil, nil, nil
	end
	if isEdgePiece() then
		local sx, sy, side = string.match(target, "^(%d+),(%d+),([nw])$")
		local c = tileCentre(tonumber(sx) :: number, tonumber(sy) :: number, 0)
		local at = if side == "n" then CFrame.new(c - Vector3.new(0, 0, T / 2)) else CFrame.new(c - Vector3.new(T / 2, 0, 0)) * CFrame.Angles(0, math.pi / 2, 0)
		if item.category == "Wall" then
			local h = Config.WallHeight[item.buildTier]
			return at * CFrame.new(0, FLOOR_TOP + h / 2, 0), Vector3.new(T, h, 1), "Part"
		end
		-- a gable or eave: at the height of the roof beside it
		local s = storey()
		local a, b = Building.EdgeTiles(target)
		local roof = s and ((a and s.roofs[a]) or (b and s.roofs[b]))
		local base = if roof then roof.height else height
		return at * CFrame.new(0, FLOOR_TOP + base + 1, 0), Vector3.new(T, 2, 1), "Part"
	end
	local x, y = Config.TileXY(target)
	local base = CFrame.new(tileCentre(x :: number, y :: number, FLOOR_TOP + height)) * CFrame.Angles(0, facing * math.pi / 2, 0)
	if item.kind == "flat" or item.kind == "skylight" then
		return base * CFrame.new(0, 0.5, 0), Vector3.new(T, 1, T), "Part"
	end
	-- a wedge, low toward the facing (a WedgePart is high at its +Z, so turned half round)
	local rise = if item.kind == "ridge" then Config.RoofPitch / 2 else Config.RoofPitch
	return base * CFrame.new(0, rise / 2, 0) * CFrame.Angles(0, math.pi, 0), Vector3.new(T, rise, T), "WedgePart"
end

local function updateLabel()
	if mode == "floor" then
		barLabel.Text = if removing then "Click a floor to take it up" else "Click a cleared tile to floor it"
	elseif mode == "pickup" then
		barLabel.Text = "Click a placed piece to pick it up"
	elseif pieceId then
		local item = pieceItem()
		local state = UIController.getState()
		local left = if state then state.inventory[item.id] or 0 else 0
		barLabel.Text = if isEdgePiece() then `{item.name} ×{left}` else `{item.name} ×{left} · height {height}`
	end
end

local function aimAt(viewportPoint: Vector2)
	lastPoint = viewportPoint
	local plot = ownPlot()
	local floor = plot and plot:FindFirstChild("Floor") :: BasePart?
	if mode == "pickup" then
		local camera = Workspace.CurrentCamera
		local building = plot and plot:FindFirstChild("Building")
		picked = nil
		if camera and building then
			local ray = camera:ViewportPointToRay(viewportPoint.X, viewportPoint.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { building }
			local hit = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
			local node = hit and hit.Instance
			while node and node ~= building do
				if node:IsA("Model") and node:GetAttribute("PieceWhat") then
					picked = node :: Model
					break
				end
				node = node.Parent
			end
		end
		highlight.Adornee = picked
		highlight.Parent = if picked then Workspace.CurrentCamera else nil
		return
	end
	local tile, edge = pointAt(viewportPoint)
	target = if mode == "piece" and isEdgePiece() then edge else tile
	local pose, size, class = ghostPose()
	if ghost and (not class or ghost.ClassName ~= class) then
		ghost:Destroy()
		ghost = nil
	end
	if not pose or not size or not floor then
		return
	end
	if not ghost then
		local made = Instance.new(class :: string) :: BasePart
		made.Name = "BuildGhost"
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = true, false, false, false, false
		made.Transparency, made.Material = 0.5, Enum.Material.SmoothPlastic
		made.Parent = Workspace.CurrentCamera
		ghost = made
	end
	local g = ghost :: BasePart
	g.Size = size
	g.CFrame = frameOf(floor) * pose
	g.Color = if looksValid() then GREEN else RED
end

local function close()
	mode, pieceId, target, picked = nil, nil, nil, nil
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	highlight.Adornee, highlight.Parent = nil, nil
	bar.Visible = false
	context.Enabled = false
	ProximityPromptService.Enabled = true
end

-- Shows the bar with the buttons this mode uses. Call close() first; for a piece, set pieceId before this.
local function open(newMode: "floor" | "piece" | "pickup")
	mode = newMode
	for name, b in buttons do
		b.Visible = (name == "Cancel") or (newMode == "piece" and name ~= "Remove") or (newMode == "floor" and name == "Remove")
	end
	if newMode == "piece" then
		local roof = not isEdgePiece()
		buttons.Turn.Visible, buttons.Lower.Visible, buttons.Raise.Visible = roof, roof, roof
	end
	local removeLabel = buttons.Remove:FindFirstChildWhichIsA("TextLabel") :: TextLabel
	removeLabel.Text = if removing then "Lay floors" else "Remove floors"
	-- Desktop: bottom left. Touch: bottom centre, between the thumbstick and the jump button (about 150 px each),
	-- shrunk only if the buttons can't fit there.
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local width = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.X or 1000
	bar.AnchorPoint = if touch then Vector2.new(0.5, 1) else Vector2.new(0, 1)
	bar.Position = if touch then UDim2.new(0.5, 0, 1, -8) else UDim2.new(0, 16, 1, -16)
	local needed = -8
	for _, b in buttons do
		needed += if b.Visible then b.Size.X.Offset + 8 else 0
	end
	barScale.Scale = if touch then math.min(1, (width - 300) / needed) else 1 -- full size (44 px taps) unless it can't fit
	rowLayout.HorizontalAlignment = if touch then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
	barLabel.Position = UDim2.fromOffset(if touch then (bar.Size.X.Offset - barLabel.Size.X.Offset) / 2 else 0, 0)
	bar.Visible = true
	context.Enabled = true
	ProximityPromptService.Enabled = false -- the racks' prompts use E and F, which building needs (E raises a roof)
	updateLabel()
	aimAt(UserInputService:GetMouseLocation())
end

function BuildController.floorMode(on: boolean)
	close()
	if on then
		removing = false
		open("floor")
	end
end

function BuildController.placePiece(itemId: string)
	local item = Config.ItemsById[itemId]
	if not item or (item.category ~= "Wall" and item.category ~= "Roof") then
		return
	end
	close()
	pieceId, facing = itemId, 0
	-- start a roof at the wall height of its own tier, so it rests on those walls
	height = Config.WallHeight[item.buildTier :: string]
	open("piece")
end

local function place()
	if mode == "pickup" then
		if picked then
			UIController.request("pickUpPiece", picked:GetAttribute("PieceWhat") :: string, picked:GetAttribute("PieceKey") :: string)
		end
		return
	end
	local key = target
	if not key then
		return
	end
	if mode == "floor" then
		UIController.request(if removing then "removeFloor" else "floor", nil, key)
		return
	end
	local item = pieceItem()
	if not item then
		return
	end
	local id = item.id
	local function after(ok: boolean)
		local state = UIController.getState()
		if ok and pieceId == id and state and (state.inventory[id] or 0) <= 1 then
			close() -- that was the last one (the state still counts it until the next update)
		else
			updateLabel()
		end
	end
	if item.category == "Wall" then
		UIController.request("placeWall", id, key, nil, after)
	elseif isEdgePiece() then
		UIController.request("placeEdge", id, key, nil, after)
	else
		UIController.request("placeRoof", id, key, { height = height, facing = facing }, after)
	end
end

local function turn()
	if mode == "piece" then
		facing = (facing + 1) % 4
		aimAt(lastPoint)
	end
end

local function raise(by: number)
	if mode == "piece" and not isEdgePiece() then
		height = math.clamp(height + by, Config.RoofMin, Config.RoofMax)
		updateLabel()
		aimAt(lastPoint)
	end
end

-- The tier-up: a full-screen banner with the server's text for 4 seconds, a fanfare, then the shop on the new walls.
local function tierUp(tier: string, text: string)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TierUpBanner"
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.Parent = gui
	UIKit.scaled(gui)
	-- a full-width slanted ribbon in the new tier's colour that pops in (guide 4.11)
	local banner, setText = UIKit.banner("upgrade", ({ stone = "Steel", industrial = "Purple" })[tier] or "Gold", shade)
	banner.AnchorPoint, banner.Position, banner.Size, banner.Visible = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45), UDim2.new(0.9, 0, 0, 84), true
	setText(`{string.upper(string.sub(tier, 1, 1))}{string.sub(tier, 2)} floors unlocked!`, text)
	local pop = Instance.new("UIScale")
	pop.Scale = 0.6
	pop.Parent = banner
	TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local sound = Instance.new("Sound")
	sound.SoundId = FANFARE
	sound.SoundGroup = AudioController.groups.effects
	sound.Parent = gui
	sound:Play()
	task.delay(4, function()
		gui:Destroy()
		UIController.openBuild(tier)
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

function BuildController.start(remotes: Folder)
	highlight = Instance.new("Highlight")
	highlight.FillColor, highlight.OutlineColor, highlight.FillTransparency = RED, Color3.new(1, 1, 1), 0.6

	context = Instance.new("InputContext")
	context.Name = "BuildContext"
	context.Enabled = false
	context.Parent = script
	action("Place", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonA }, function()
		if not pointerOverUi() then
			place()
		end
	end)
	action("Turn", { Enum.KeyCode.R, Enum.KeyCode.ButtonY }, turn)
	action("Lower", { Enum.KeyCode.Q, Enum.KeyCode.DPadDown }, function()
		raise(-Config.RoofStep)
	end)
	action("Raise", { Enum.KeyCode.E, Enum.KeyCode.DPadUp }, function()
		raise(Config.RoofStep)
	end)
	action("Cancel", { Enum.KeyCode.X, Enum.KeyCode.ButtonB }, close) -- Escape is reserved for the Roblox menu

	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildUI"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(640, TAP * 2 + 8)
	bar.BackgroundTransparency = 1
	bar.Visible = false
	bar.Parent = gui
	barScale = Instance.new("UIScale")
	barScale.Parent = bar
	UIKit.scaled(gui)
	-- what's in hand, on a dark chip above the buttons
	barLabel = UIKit.text("", "Body", UDim2.new(0, 420, 0, 32), bar)
	barLabel.BackgroundColor3, barLabel.BackgroundTransparency = UIKit.Theme.Colour.NavyDeep, 0.1
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, TAP)
	row.Position = UDim2.fromOffset(0, TAP + 8)
	row.BackgroundTransparency = 1
	row.Parent = bar
	rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row
	for order, spec in {
		{ "Turn", "Turn", "Blue", 92, turn, "R" },
		{ "Lower", "Lower", "Steel", TAP + 40, function() raise(-Config.RoofStep) end, "Q" },
		{ "Raise", "Raise", "Steel", TAP + 40, function() raise(Config.RoofStep) end, "E" },
		{ "Place", "Place", "Green", 84, place },
		{ "Remove", "Remove floors", "Gold", 150, function()
			removing = not removing
			local removeLabel = buttons.Remove:FindFirstChildWhichIsA("TextLabel") :: TextLabel
			removeLabel.Text = if removing then "Lay floors" else "Remove floors"
			updateLabel()
			aimAt(lastPoint)
		end },
		{ "Cancel", "Done", "Red", 92, close, "X" },
	} do
		local b = UIKit.button(spec[2] :: string, spec[3] :: string, UDim2.fromOffset(spec[4] :: number, TAP), row, spec[5] :: () -> ())
		b.Name, b.LayoutOrder = spec[1] :: string, order
		if spec[6] then
			UIKit.keybind(spec[6] :: string, b)
		end
		buttons[spec[1] :: string] = b
	end
	local labelCorner = Instance.new("UICorner")
	labelCorner.CornerRadius = UDim.new(0, 6)
	labelCorner.Parent = barLabel

	-- Desktop and gamepad: follow the pointer every frame. Touch: aim on a tap in the world.
	RunService.RenderStepped:Connect(function()
		if mode and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			aimAt(UserInputService:GetMouseLocation())
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processedByUi: boolean)
		if mode and not processedByUi then
			aimAt(position + GuiService:GetGuiInset())
		end
	end)

	UIController.onPlacePiece = BuildController.placePiece
	UIController.onFloorMode = function()
		BuildController.floorMode(true)
	end
	UIController.onPickUpMode = function()
		close()
		open("pickup")
	end
	local event = remotes:WaitForChild("BuildingTierUp") :: RemoteEvent
	event.OnClientEvent:Connect(tierUp)
end

return BuildController
