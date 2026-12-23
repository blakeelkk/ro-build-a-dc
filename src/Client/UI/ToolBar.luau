--!strict
-- ToolBar: the player's tools in the hotbar, in place of Roblox's own tool bar. One tile per tool with its item icon
-- and number key, cheapest first; the one in hand is raised and outlined. Tap a tile or press its number to take the
-- tool out or put it away; on a gamepad L1 and R1 step through them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local UIKit = require(script.Parent.UIKit)

local ToolBar = {}

local NUMBER_KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }

local player = Players.LocalPlayer
local tools: { Tool } = {}
local tiles: { [Tool]: ImageButton } = {}
local small = false

local function cost(tool: Tool): number
	local item = Config.ItemsById[tool:GetAttribute("ToolId")]
	return if item then item.cost else math.huge
end

local function inHand(tool: Tool): boolean
	return tool.Parent ~= nil and tool.Parent == player.Character
end

-- Takes the tool out, or puts it away if it is already in hand; nil puts away whatever is.
local function use(tool: Tool?)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if tool and not inHand(tool) then
		humanoid:EquipTool(tool)
	else
		humanoid:UnequipTools()
	end
end

-- One along from the tool in hand; past either end is empty hands.
local function step(by: number)
	local at = 0
	for i, tool in tools do
		if inHand(tool) then
			at = i
		end
	end
	use(tools[(at + by) % (#tools + 1)])
end

local function refresh(tray: GuiObject)
	local now: { Tool } = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } :: { Instance? } do
		for _, child in (container :: Instance):GetChildren() do
			if child:IsA("Tool") then
				table.insert(now, child)
			end
		end
	end
	table.sort(now, function(a, b)
		return cost(a) < cost(b)
	end)

	local compact = UIKit.compact()
	local same = #now == #tools and compact == small
	for i, tool in now do
		same = same and tools[i] == tool
	end
	if not same then
		for _, tile in tiles do
			(tile.Parent :: Instance):Destroy()
		end
		table.clear(tiles)
		tools, small = now, compact
		tray.Visible = #tools > 0
		for i, tool in tools do
			local id = tool:GetAttribute("ToolId")
			local tile = UIKit.hotbarTile(tool.Name, if type(id) == "string" then id else "axe", "Wood", tray, function()
				use(tool)
			end, small);
			(tile.Parent :: GuiObject).LayoutOrder = i
			if NUMBER_KEYS[i] then
				UIKit.keybind(tostring(i), tile)
			end
			tiles[tool] = tile
		end
	end
	for tool, tile in tiles do
		UIKit.setTileOpen(tile, inHand(tool), true)
		local key = tile:FindFirstChild("Keybind") :: GuiObject?
		if key then
			key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		end
	end
end

function ToolBar.start(tray: GuiObject)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

	-- a swap moves two tools at once: refresh once, after both
	local queued = false
	local function queue()
		if not queued then
			queued = true
			task.defer(function()
				queued = false
				refresh(tray)
			end)
		end
	end
	local function watch(container: Instance)
		container.ChildAdded:Connect(queue)
		container.ChildRemoved:Connect(queue)
		queue()
	end
	-- a respawn brings a new character and a new backpack
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
	player.CharacterAdded:Connect(watch)
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } :: { Instance? } do
		watch(container :: Instance)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(queue)
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(queue)
	end

	local context = Instance.new("InputContext")
	context.Name = "ToolBarContext"
	local function action(name: string, keyCode: Enum.KeyCode, onPressed: () -> ())
		local inputAction = Instance.new("InputAction")
		inputAction.Name = name
		local binding = Instance.new("InputBinding")
		binding.KeyCode = keyCode
		binding.Parent = inputAction
		inputAction.Pressed:Connect(function()
			if not UserInputService:GetFocusedTextBox() then
				onPressed()
			end
		end)
		inputAction.Parent = context
	end
	for i, key in NUMBER_KEYS do
		action("Tool" .. i, (Enum.KeyCode :: any)[key], function()
			if tools[i] then
				use(tools[i])
			end
		end)
	end
	action("Previous", Enum.KeyCode.ButtonL1, function()
		step(-1)
	end)
	action("Next", Enum.KeyCode.ButtonR1, function()
		step(1)
	end)
	context.Parent = script
end

return ToolBar
