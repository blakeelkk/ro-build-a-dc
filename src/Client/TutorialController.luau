--!strict
-- TutorialController (v0.4): shows the popup for the step the server sends, and points at its
-- target: the nearest tree, the wood stand or the nearest rack on the player's own plot (a highlight and an arrow),
-- or the Shop or Inventory button (a pulsing outline). "Skip tutorial" tells the server.
-- Decides nothing itself: the server picks when each step fires.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local TutorialController = {}

local GOLD = UIKit.Theme.Colour.Gold
local TAP = 44

local player = Players.LocalPlayer
local gui: ScreenGui
local popup: Frame
local textLabel: TextLabel
local cleanups: { () -> () } = {}
local skipRemote: RemoteFunction

local function clearTarget()
	for _, cleanup in cleanups do
		cleanup()
	end
	table.clear(cleanups)
end

local function hide()
	clearTarget()
	popup.Visible = false
end

local function ownPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in if plots then plots:GetChildren() else {} do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot :: Model
		end
	end
	return nil
end

-- A highlight and a bouncing arrow on a part in the world.
local function pointAt(part: BasePart)
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.6
	highlight.FillColor = GOLD
	highlight.OutlineColor = GOLD
	highlight.Adornee = part:FindFirstChildOfClass("Model") or part -- the wood stand's part is invisible; its stall isn't
	highlight.Parent = gui
	local arrow = Instance.new("BillboardGui")
	arrow.Adornee = part
	arrow.AlwaysOnTop = true
	arrow.Size = UDim2.fromOffset(60, 60)
	arrow.StudsOffset = Vector3.new(0, part.Size.Y / 2 + 5, 0)
	arrow.Parent = gui
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "▼"
	label.TextScaled = true
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0.2
	label.Parent = arrow
	local bounce = TweenService:Create(arrow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		StudsOffset = arrow.StudsOffset + Vector3.new(0, 1.5, 0),
	})
	bounce:Play()
	table.insert(cleanups, function()
		bounce:Cancel()
		highlight:Destroy()
		arrow:Destroy()
	end)
end

-- Points at the nearest standing tree on the player's plot, and moves on when it falls.
local function pointAtTree()
	local plot = ownPlot()
	local forest = plot and plot:FindFirstChild("Forest")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not forest or not root then
		return
	end
	local nearest: BasePart? = nil
	local best = math.huge
	for _, child in forest:GetChildren() do
		if child.Name == "Trunk" and child:IsA("BasePart") and child.CanCollide then -- felled trees stop colliding
			local distance = (child.Position - root.Position).Magnitude
			if distance < best then
				nearest, best = child, distance
			end
		end
	end
	if not nearest then
		return
	end
	pointAt(nearest)
	local connection = nearest:GetPropertyChangedSignal("CanCollide"):Connect(function()
		-- That tree is falling: point at the next one.
		clearTarget()
		pointAtTree()
	end)
	table.insert(cleanups, function()
		connection:Disconnect()
	end)
end

-- A pulsing white outline on one of UIController's hotbar tiles.
local function pointAtButton(name: string)
	local ui = player.PlayerGui:FindFirstChild("DataCenterUI")
	local target = ui and ui:FindFirstChild(name, true)
	if not target then
		return
	end
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = target
	local pulse = TweenService:Create(stroke, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 5 })
	pulse:Play()
	table.insert(cleanups, function()
		pulse:Cancel()
		stroke:Destroy()
	end)
end

local function show(step: any)
	if step.id == "done" then
		hide()
		return
	end
	clearTarget()
	textLabel.Text = step.text
	popup.Position = UDim2.new(0.5, 0, 1, -UIKit.hotbarTop() - 8)
	popup.Visible = true
	if step.target == "tree" then
		pointAtTree()
	elseif step.target == "stand" then
		local plot = ownPlot()
		local stand = plot and plot:FindFirstChild("WoodStand", true)
		if stand and stand:IsA("BasePart") then
			pointAt(stand)
		end
	elseif step.target == "rack" then
		local items = ownPlot() and (ownPlot() :: Model):FindFirstChild("Items")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local nearest: BasePart? = nil
		for _, model in (if items then items:GetChildren() else {}) do
			local body = if model:IsA("Model") and model:GetAttribute("Anchor") then model.PrimaryPart else nil
			if body and (not nearest or not root or (body.Position - root.Position).Magnitude < (nearest.Position - root.Position).Magnitude) then
				nearest = body
			end
		end
		if nearest then
			pointAt(nearest)
		end
	elseif step.target == "shop" then
		pointAtButton("ShopButton")
	elseif step.target == "inventory" then
		pointAtButton("InventoryButton")
	end
end

local function make(className: string, props: { [string]: any }, parent: Instance): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if instance:IsA("GuiObject") then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = instance
	end
	instance.Parent = parent
	return instance
end

function TutorialController.start(remotes: Folder)
	skipRemote = remotes:WaitForChild("TutorialSkip") :: RemoteFunction
	gui = make("ScreenGui", { Name = "TutorialUI", ResetOnSpawn = false, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))
	UIKit.scaled(gui)
	-- A small Steel panel above the hotbar: the step's text, then Skip tutorial and Got it.
	local body
	popup, body = UIKit.popup("Next step", "check", "Steel", gui)
	popup.AnchorPoint, popup.Size, popup.Visible = Vector2.new(0.5, 1), UDim2.fromOffset(440, 170), false
	textLabel = UIKit.text("", "Body", UDim2.new(1, -8, 0, 50), body)
	textLabel.TextXAlignment, textLabel.LayoutOrder = Enum.TextXAlignment.Left, 1
	local actions = make("Frame", { Size = UDim2.new(1, -8, 0, TAP), BackgroundTransparency = 1, LayoutOrder = 2 }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, actions)
	UIKit.button("Skip tutorial", "Steel", UDim2.new(0.5, -4, 1, 0), actions, function()
		hide()
		task.spawn(function()
			pcall(skipRemote.InvokeServer, skipRemote)
		end)
	end).LayoutOrder = 1
	-- Hides the text but keeps pointing, so the player can still find the target.
	UIKit.button("Got it", "Green", UDim2.new(0.5, -4, 1, 0), actions, function()
		popup.Visible = false
	end).LayoutOrder = 2
	local stepEvent = remotes:WaitForChild("TutorialStep") :: RemoteEvent
	stepEvent.OnClientEvent:Connect(show)
end

return TutorialController
