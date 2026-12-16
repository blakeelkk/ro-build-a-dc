--!strict
-- UIController: HUD, shop, inventory, refusal toasts and the offline-earnings popup.
-- Built in code. Shows only what StateUpdate sends; never reads parts in the Workspace.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))

local UIController = {}

local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(170, 175, 190)
local PANEL = Color3.fromRGB(24, 27, 36)
local ROW = Color3.fromRGB(38, 42, 55)
local BLUE = Color3.fromRGB(60, 120, 220)
local GREEN = Color3.fromRGB(45, 160, 90)
local RED = Color3.fromRGB(190, 60, 60)
local GOLD = Color3.fromRGB(240, 190, 60)
local SLATE = Color3.fromRGB(85, 92, 115) -- secondary buttons, visible on ROW
local TAP = 44 -- minimum tap target height, in pixels

local shopRequest: RemoteFunction
local state: any = nil
local shopTab = "Rack"
local choosingServer: string? = nil -- the server being placed, while the rack list is shown
local lastSignature = ""

local gui: ScreenGui
local cashLabel: TextLabel
local incomeLabel: TextLabel
local powerLabel: TextLabel
local powerFill: Frame
local heatLabel: TextLabel
local woodLabel: TextLabel
local overheatBanner: TextLabel
local toastLabel: TextLabel
local shopPanel: Frame
local shopList: ScrollingFrame
local inventoryPanel: Frame
local inventoryList: ScrollingFrame
local render: () -> ()

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if className ~= "ScreenGui" and not string.match(className, "^UI") then
		make("UICorner", { CornerRadius = UDim.new(0, 8) }, instance)
	end
	instance.Parent = parent
	return instance
end

local function label(text: string, size: UDim2, parent: Instance, color: Color3?, bold: boolean?): TextLabel
	return make("TextLabel", {
		Text = text,
		Size = size,
		BackgroundTransparency = 1,
		TextColor3 = color or WHITE,
		Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}, parent)
end

local function button(text: string, color: Color3, size: UDim2, parent: Instance, onClick: () -> ()): TextButton
	local b = make("TextButton", {
		Text = text,
		Size = size,
		BackgroundColor3 = color,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
	}, parent)
	b.Activated:Connect(onClick)
	return b
end

local function toast(text: string)
	toastLabel.Text = text
	toastLabel.Visible = true
	local shown = text
	task.delay(2.5, function()
		if toastLabel.Text == shown then
			toastLabel.Visible = false
		end
	end)
end

-- Sends a ShopRequest without blocking the UI, and shows the server's answer.
local function request(action: string, itemId: string?, slot: string?, index: number?)
	task.spawn(function()
		local ok, okOrError, message = pcall(shopRequest.InvokeServer, shopRequest, action, itemId, slot, index)
		if not ok then
			toast("Couldn't reach the server")
		elseif message then
			toast(message)
		end
		if okOrError and action == "place" then
			choosingServer = nil
			render()
		end
	end)
end

local function money(n: number): string
	return "$" .. Config.FormatNumber(n)
end

local function clearList(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

-- A row: a title and a detail line on the left, buttons on the right.
local function row(list: ScrollingFrame, title: string, detail: string?, order: number): Frame
	local frame = make("Frame", { Size = UDim2.new(1, -8, 0, if detail then 64 else TAP + 8), BackgroundColor3 = ROW, LayoutOrder = order }, list)
	label(title, UDim2.new(0.55, -12, 0, 26), frame, WHITE, true).Position = UDim2.fromOffset(12, if detail then 6 else 13)
	if detail then
		local detailLabel = label(detail, UDim2.new(0.55, -12, 0, 26), frame, MUTED)
		detailLabel.Position = UDim2.fromOffset(12, 32)
		detailLabel.TextSize = 15
	end
	local buttons = make("Frame", { Size = UDim2.new(0.45, -8, 0, TAP), Position = UDim2.new(0.55, 0, 0.5, -TAP / 2), BackgroundTransparency = 1 }, frame)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6) }, buttons)
	return buttons
end

local function heading(list: ScrollingFrame, text: string, order: number)
	label(text, UDim2.new(1, -8, 0, 30), list, GOLD, true).LayoutOrder = order
end

local function renderShop()
	clearList(shopList)
	local order = 0
	for _, item in Config.Items do
		if item.category == shopTab and shopTab == "Tool" then
			-- Axes: buy once, never sold. The best one owned is the one in hand.
			order += 1
			local current = Config.ItemsById[state.tool]
			local buttons = row(shopList, item.name, `{item.damage} damage per hit · every {item.cooldown}s`, order)
			if item.id == state.tool then
				button("Equipped", SLATE, UDim2.new(1, 0, 1, 0), buttons, function() end)
			elseif item.cost <= current.cost then
				button("Owned", SLATE, UDim2.new(1, 0, 1, 0), buttons, function() end)
			else
				button(`Buy {money(item.cost)}`, GREEN, UDim2.new(1, 0, 1, 0), buttons, function()
					request("buy", item.id)
				end)
			end
		elseif item.category == shopTab then
			order += 1
			local detail = if item.category == "Rack"
				then `Tier {item.tier} · {item.spaces} server spaces`
				elseif item.category == "Server"
				then `Tier {item.tier} · {money(item.income or 0)}/s · power {item.powerDraw} · heat {item.heat}`
				elseif item.category == "Power"
				then `+{item.powerOutput} power`
				else `+{item.coolingOutput} cooling`
			local owned = state.items[item.id] or 0
			local buttons = row(shopList, item.name, `{detail} · owned {owned}`, order)
			button(`Buy {money(item.cost)}`, GREEN, UDim2.new(0.6, -3, 1, 0), buttons, function()
				request("buy", item.id)
			end)
			button("Sell", RED, UDim2.new(0.4, -3, 1, 0), buttons, function()
				request("sell", item.id)
			end)
		end
	end
end

local function renderInventory()
	clearList(inventoryList)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	if choosingServer then
		local server = Config.ItemsById[choosingServer]
		local buttons = row(inventoryList, `Place {server.name} in:`, nil, nextOrder())
		button("Back", SLATE, UDim2.new(0.5, 0, 1, 0), buttons, function()
			choosingServer = nil
			render()
		end)
		local any = false
		for _, rack in state.racks do
			local rackItem = Config.ItemsById[rack.id]
			if #rack.servers < (rackItem.spaces :: number) then
				any = true
				local match = if rackItem.tier == server.tier then "  ·  Match +50%" else ""
				local placeButtons = row(inventoryList, `{rack.slot}: {rackItem.name}`, `{#rack.servers}/{rackItem.spaces} full{match}`, nextOrder())
				button("Place", GREEN, UDim2.new(0.6, 0, 1, 0), placeButtons, function()
					request("place", choosingServer, rack.slot)
				end)
			end
		end
		if not any then
			label("No rack has a free space. Buy a rack in the Shop.", UDim2.new(1, -8, 0, 50), inventoryList, MUTED).LayoutOrder = nextOrder()
		end
		return
	end

	heading(inventoryList, "Servers waiting to be placed", nextOrder())
	local waiting = false
	for _, item in Config.Items do
		local count = state.inventory[item.id]
		if count and item.category == "Server" then
			waiting = true
			local buttons = row(inventoryList, `{item.name} ×{count}`, `Earns nothing until placed`, nextOrder())
			button("Place", GREEN, UDim2.new(0.6, 0, 1, 0), buttons, function()
				choosingServer = item.id
				render()
			end)
		end
	end
	if not waiting then
		label("None. Buy servers in the Shop.", UDim2.new(1, -8, 0, 30), inventoryList, MUTED).LayoutOrder = nextOrder()
	end

	heading(inventoryList, "Racks", nextOrder())
	for _, rack in state.racks do
		local rackItem = Config.ItemsById[rack.id]
		label(`{rack.slot}: {rackItem.name} ({#rack.servers}/{rackItem.spaces})`, UDim2.new(1, -8, 0, 26), inventoryList, WHITE, true).LayoutOrder =
			nextOrder()
		for index, serverId in rack.servers do
			local server = Config.ItemsById[serverId]
			local match = if server.tier == rackItem.tier then "Match +50%" else "No match bonus"
			local buttons = row(inventoryList, server.name, match, nextOrder())
			button("Take out", SLATE, UDim2.new(0.8, 0, 1, 0), buttons, function()
				request("unplace", nil, rack.slot, index)
			end)
		end
	end
	if #state.racks == 0 then
		label("No racks yet. Buy one in the Shop.", UDim2.new(1, -8, 0, 30), inventoryList, MUTED).LayoutOrder = nextOrder()
	end
end

render = function()
	if not state then
		return
	end
	if shopPanel.Visible then
		renderShop()
	end
	if inventoryPanel.Visible then
		renderInventory()
	end
end

-- A titled panel with a close button and a scrolling list.
local function panel(title: string): (Frame, ScrollingFrame, Frame)
	local frame = make("Frame", {
		Size = UDim2.fromScale(0.9, 0.75),
		Position = UDim2.fromScale(0.5, 0.55),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PANEL,
		Visible = false,
		ZIndex = 5, -- above the menu buttons on small screens
	}, gui)
	make("UISizeConstraint", { MaxSize = Vector2.new(620, 520) }, frame)
	label(title, UDim2.new(1, -120, 0, TAP), frame, WHITE, true).Position = UDim2.fromOffset(14, 6)
	local bar = make("Frame", { Size = UDim2.new(1, -70, 0, TAP), Position = UDim2.fromOffset(14, 6), BackgroundTransparency = 1 }, frame)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6) }, bar)
	local close = button("X", RED, UDim2.fromOffset(TAP, TAP), frame, function()
		frame.Visible = false
	end)
	close.Position = UDim2.new(1, -TAP - 8, 0, 6)
	local list = make("ScrollingFrame", {
		Size = UDim2.new(1, -16, 1, -TAP - 22),
		Position = UDim2.fromOffset(8, TAP + 14),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
	}, frame)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	return frame, list, bar
end

local function showOfflinePopup(earned: number, seconds: number)
	local hours, minutes = seconds // 3600, (seconds % 3600) // 60
	local away = if hours > 0 then `{hours}h {minutes}m` else `{minutes}m`
	local old = gui:FindFirstChild("OfflinePopup")
	if old then
		earned += old:GetAttribute("Earned") -- one popup, adding up anything not yet collected
		old:Destroy()
	end
	local popup = make("Frame", {
		Name = "OfflinePopup",
		ZIndex = 10, -- above the panels
		Size = UDim2.fromOffset(340, 180),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PANEL,
	}, gui)
	popup:SetAttribute("Earned", earned)
	local text = label(`While you were away ({away}), your data centre earned`, UDim2.new(1, -28, 0, 50), popup, WHITE)
	text.Position = UDim2.fromOffset(14, 12)
	local amount = label(money(earned), UDim2.new(1, -28, 0, 40), popup, GOLD, true)
	amount.Position = UDim2.fromOffset(14, 64)
	amount.TextSize = 30
	local ok = button("Collect", GREEN, UDim2.new(1, -28, 0, TAP), popup, function()
		popup:Destroy()
	end)
	ok.Position = UDim2.new(0, 14, 1, -TAP - 12)
end

local function onState(newState: any)
	state = newState
	cashLabel.Text = money(state.cash)
	incomeLabel.Text = `+{money(state.income)}/s`
	powerLabel.Text = `Power {state.powerUsed} / {state.powerCap}`
	powerFill.Size = UDim2.fromScale(if state.powerCap > 0 then math.min(state.powerUsed / state.powerCap, 1) else 0, 1)
	powerFill.BackgroundColor3 = if state.powerUsed >= state.powerCap then RED else BLUE
	heatLabel.Text = `Heat {state.heat} / Cooling {state.cooling}`
	heatLabel.TextColor3 = if state.heat > state.cooling then RED else MUTED
	woodLabel.Text = `Wood {state.wood} · sell at your stand for {money(state.wood * Config.WoodValue)}`
	if state.message then
		toast(state.message)
	end
	overheatBanner.Visible = state.efficiency < 1
	overheatBanner.Text = `Overheating! Running at {math.floor(state.efficiency * 100)}%. Buy cooling.`
	if state.offlineEarned then
		showOfflinePopup(state.offlineEarned, state.offlineSeconds)
	end
	-- Rebuild the lists only when what is owned changes, so a button isn't replaced mid-tap.
	local signature = HttpService:JSONEncode({ state.items, state.racks, state.rackSlots, state.tool })
	if signature ~= lastSignature then
		lastSignature = signature
		render()
	end
end

function UIController.start(remotes: Folder)
	shopRequest = remotes:WaitForChild("ShopRequest") :: RemoteFunction
	local stateUpdate = remotes:WaitForChild("StateUpdate") :: RemoteEvent

	gui = make("ScreenGui", { Name = "DataCenterUI", ResetOnSpawn = false, IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, Players.LocalPlayer:WaitForChild("PlayerGui"))

	local hud = make("Frame", { Size = UDim2.fromOffset(280, 148), Position = UDim2.new(0.5, 0, 0, 8), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = PANEL }, gui)
	cashLabel = label("$0", UDim2.new(1, 0, 0, 40), hud, GOLD, true)
	cashLabel.TextXAlignment = Enum.TextXAlignment.Center
	cashLabel.TextSize = 30
	incomeLabel = label("+$0.0/s", UDim2.new(1, 0, 0, 24), hud, MUTED)
	incomeLabel.TextXAlignment = Enum.TextXAlignment.Center
	incomeLabel.Position = UDim2.fromOffset(0, 40)
	powerLabel = label("Power 0 / 0", UDim2.new(1, -24, 0, 20), hud, MUTED)
	powerLabel.Position = UDim2.fromOffset(12, 66)
	powerLabel.TextSize = 15
	local powerBar = make("Frame", { Size = UDim2.new(1, -24, 0, 6), Position = UDim2.fromOffset(12, 86), BackgroundColor3 = ROW }, hud)
	powerFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = BLUE }, powerBar)
	heatLabel = label("Heat 0 / Cooling 0", UDim2.new(1, -24, 0, 20), hud, MUTED)
	heatLabel.Position = UDim2.fromOffset(12, 98)
	heatLabel.TextSize = 15
	woodLabel = label("Wood 0", UDim2.new(1, -24, 0, 20), hud, Color3.fromRGB(215, 170, 110))
	woodLabel.Position = UDim2.fromOffset(12, 120)
	woodLabel.TextSize = 15
	overheatBanner = make("TextLabel", {
		Size = UDim2.fromOffset(360, 36),
		Position = UDim2.new(0.5, 0, 0, 164),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = RED,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		Visible = false,
	}, gui)

	toastLabel = make("TextLabel", {
		Size = UDim2.fromOffset(320, TAP),
		Position = UDim2.new(0.5, 0, 1, -110),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = PANEL,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		Visible = false,
		ZIndex = 6, -- toasts show above panels
	}, gui)

	local shopBar
	shopPanel, shopList, shopBar = panel("Shop")
	for _, tab in { { "Rack", "Racks" }, { "Server", "Servers" }, { "Power", "Power" }, { "Cooling", "Cooling" }, { "Tool", "Axes" } } do
		button(tab[2], BLUE, UDim2.fromOffset(84, TAP), shopBar, function()
			shopTab = tab[1]
			render()
		end)
	end
	inventoryPanel, inventoryList = panel("Inventory")

	local menu = make("Frame", { Size = UDim2.fromOffset(150, TAP * 2 + 8), Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1 }, gui)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, menu) -- Shop first, whatever the names
	local shopButton = button("Shop", GREEN, UDim2.new(1, 0, 0, TAP), menu, function()
		shopPanel.Visible = not shopPanel.Visible
		inventoryPanel.Visible = false
		render()
	end)
	local inventoryButton = button("Inventory", BLUE, UDim2.new(1, 0, 0, TAP), menu, function()
		inventoryPanel.Visible = not inventoryPanel.Visible
		shopPanel.Visible = false
		choosingServer = nil
		render()
	end)
	-- Named so TutorialController can highlight them.
	shopButton.Name, shopButton.LayoutOrder = "ShopButton", 1
	inventoryButton.Name, inventoryButton.LayoutOrder = "InventoryButton", 2

	stateUpdate.OnClientEvent:Connect(onState)
end

return UIController
