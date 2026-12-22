--!strict
-- UIController: HUD, shop, inventory, the rack panel, the Build panel, refusal toasts and the offline-earnings popup.
-- Built in code. Shows what StateUpdate sends; reads the Workspace only to open the rack panel
-- from a rack's prompt and to close it when the player walks away.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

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
local WOOD = Color3.fromRGB(150, 100, 50) -- prices paid in wood
local SLATE = Color3.fromRGB(85, 92, 115) -- secondary buttons, visible on ROW
local TAP = 44 -- minimum tap target height, in pixels

local shopRequest: RemoteFunction
local state: any = nil
local shopTab = "Rack"
local lastSignature = ""
local openRack: string? = nil -- the anchor of the rack shown in the rack panel
local choosingBay: number? = nil -- the bay whose server list is shown
local rackSignature = ""
local newTier: string? = nil -- after a tier-up, that tier's walls and roofing are marked New in the Build panel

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
local rackPanel: Frame
local rackList: ScrollingFrame
local buildPanel: Frame
local buildList: ScrollingFrame
local render: () -> ()

-- Set by PlacementController; the Inventory panel's "Place" button on a rack calls it.
UIController.placeRackHandler = nil :: ((rackId: string) -> ())?
-- Set by BuildController: placing a wall or roof piece from the inventory, and the Build panel's two modes.
UIController.onPlacePiece = nil :: ((itemId: string) -> ())?
UIController.onFloorMode = nil :: (() -> ())?
UIController.onPickUpMode = nil :: (() -> ())?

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

-- Sends a ShopRequest without blocking the UI, shows the server's answer, then calls onDone(ok).
function UIController.request(action: string, itemId: string?, a: any?, b: any?, onDone: ((ok: boolean) -> ())?)
	task.spawn(function()
		local ok, okOrError, message = pcall(shopRequest.InvokeServer, shopRequest, action, itemId, a, b)
		if not ok then
			toast("Couldn't reach the server")
		elseif message then
			toast(message)
		end
		if onDone then
			onDone(ok and okOrError == true)
		end
	end)
end
local request = UIController.request

-- The last StateUpdate, or nil before the first.
function UIController.getState(): any
	return state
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
				then `Tier {item.tier} · {item.slots} slots · {(item.size :: { number })[1]}×{(item.size :: { number })[2]} tiles`
				elseif item.category == "Server"
				then `Tier {item.tier} · {money(item.income or 0)}/s · power {item.powerDraw} · heat {item.heat}`
				elseif item.category == "Power"
				then `+{item.powerOutput} power`
				else `Tier {item.tier} · +{item.coolingOutput} cooling · full on tier {item.tier} racks and below`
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

	heading(inventoryList, "Racks waiting to be placed", nextOrder())
	local waitingRacks = false
	for _, item in Config.Items do
		local count = state.inventory[item.id]
		if count and item.category == "Rack" then
			waitingRacks = true
			local size = item.size :: { number }
			local buttons = row(inventoryList, `{item.name} ×{count}`, `{item.slots} slots · {size[1]}×{size[2]} tiles`, nextOrder())
			button("Place", GREEN, UDim2.new(0.6, 0, 1, 0), buttons, function()
				local handler = UIController.placeRackHandler
				if handler then
					inventoryPanel.Visible = false
					handler(item.id)
				end
			end)
		end
	end
	if not waitingRacks then
		label("None. Buy racks in the Shop.", UDim2.new(1, -8, 0, 30), inventoryList, MUTED).LayoutOrder = nextOrder()
	end

	heading(inventoryList, "Servers waiting to be placed", nextOrder())
	local waiting = false
	for _, item in Config.Items do
		local count = state.inventory[item.id]
		if count and item.category == "Server" then
			waiting = true
			row(inventoryList, `{item.name} ×{count}`, "Walk to a rack and open it to place this", nextOrder())
		end
	end
	if not waiting then
		label("None. Buy servers in the Shop.", UDim2.new(1, -8, 0, 30), inventoryList, MUTED).LayoutOrder = nextOrder()
	end
end

local function tierName(tier: string): string
	return string.upper(string.sub(tier, 1, 1)) .. string.sub(tier, 2)
end

-- The Build panel: the floor tier, laying floors, picking pieces up, and the next floor upgrade.
local function renderBuild()
	clearList(buildList)
	local building = state.building
	local floors = 0
	for _ in building.storeys["0"].floors do
		floors += 1
	end
	local tier = building.tier
	local price = Config.FloorPrice[tier]
	local floorPrice = if price.wood then `{price.wood} wood` else money(price.cash or 0)
	heading(buildList, `{tierName(tier)} floors · {floors} laid`, 1)
	local floorRow = row(buildList, "Floor", `Lay one on a cleared tile: {floorPrice}`, 2)
	button("Floor mode", GREEN, UDim2.new(0.8, 0, 1, 0), floorRow, function()
		local handler = UIController.onFloorMode
		if handler then
			buildPanel.Visible = false
			handler()
		end
	end)
	local pickRow = row(buildList, "Pick up", "Click a placed piece to take it back", 3)
	button("Pick up mode", SLATE, UDim2.new(0.8, 0, 1, 0), pickRow, function()
		local handler = UIController.onPickUpMode
		if handler then
			buildPanel.Visible = false
			handler()
		end
	end)
	local nextTier = Config.BuildingTiers[Config.TierIndex[tier] + 1]
	if nextTier then
		local need, cost = Config.FloorsToUpgrade[nextTier], Config.UpgradePrice[nextTier]
		local ready = floors >= need and state.cash >= cost
		local upRow = row(buildList, `Upgrade floors to {tierName(nextTier)}`, `{money(cost)} · floors {floors}/{need}`, 4)
		button(if ready then "Upgrade" else "Not yet", if ready then GOLD else SLATE, UDim2.new(0.8, 0, 1, 0), upRow, function()
			if ready then
				request("upgradeFloors")
			end
		end)
	else
		label("Your floors are at the top tier.", UDim2.new(1, -8, 0, 30), buildList, MUTED).LayoutOrder = 4
	end

	-- Walls and roofing of every unlocked tier: buy, place what you have, sell what isn't placed.
	local order = 4
	for _, section in { { "Wall", "Walls" }, { "Roof", "Roofing" } } do
		order += 1
		heading(buildList, section[2], order)
		for _, item in Config.Items do
			local pieceTier = item.buildTier :: string
			if item.category ~= section[1] or Config.TierIndex[pieceTier] > Config.TierIndex[tier] then
				continue
			end
			order += 1
			local spare = state.inventory[item.id] or 0
			local what = if item.category == "Wall" then `{Config.WallHeight[pieceTier]} studs tall` elseif Config.RoofEdgeKinds[item.kind :: string] then "Goes on a tile edge" else "Covers one tile"
			local cost = if item.woodCost then `Costs {item.woodCost} wood (you have {state.wood})` else `Costs {money(item.cost)}`
			local title = item.name .. (if spare > 0 then " ×" .. spare else "") .. (if newTier == pieceTier then "  · NEW" else "")
			local buttons = row(buildList, title, `{what} · {cost}`, order)
			-- Buy sits rightmost and never moves; Place and Sell appear to its left once you have some
			buttons:FindFirstChildWhichIsA("UIListLayout").SortOrder = Enum.SortOrder.LayoutOrder
			-- wood prices get the wood colour and say "wood", so they never read as cash
			button(if item.woodCost then `{item.woodCost} wood` else money(item.cost), if item.woodCost then WOOD else GREEN, UDim2.new(0.4, -4, 1, 0), buttons, function()
				request("buy", item.id)
			end).LayoutOrder = 3
			if spare > 0 then
				button("Place", BLUE, UDim2.new(0.32, -4, 1, 0), buttons, function()
					local handler = UIController.onPlacePiece
					if handler then
						buildPanel.Visible = false
						handler(item.id)
					end
				end).LayoutOrder = 2
				button("Sell", RED, UDim2.new(0.28, -4, 1, 0), buttons, function()
					request("sell", item.id)
				end).LayoutOrder = 1
			end
		end
	end
	local nextUnlock = Config.BuildingTiers[Config.TierIndex[tier] + 1]
	if nextUnlock then
		label(`{tierName(nextUnlock)} walls and roofing unlock with the {tierName(nextUnlock)} floor upgrade.`, UDim2.new(1, -8, 0, 30), buildList, MUTED).LayoutOrder = order + 1
	end
end

local function rackOf(anchor: string?): any
	for _, rack in (if state and anchor then state.racks else {}) do
		if rack.anchor == anchor then
			return rack
		end
	end
	return nil
end

-- What a cooler gives on this rack, marked when the rack's tier is above the cooler's.
local function coolingHere(item: any, rack: any): string
	local here = Config.CoolerOutput(item.id, rack.id)
	return if here < item.coolingOutput then `+{math.floor(here * 10 + 0.5) / 10} cooling here (rack is above its tier)` else `+{here} cooling`
end

-- The rack panel's Cooling section: the rack's heat against its coolers, then each fitted cooler with
-- Take off, then each cooler in the inventory with Fit (or why it won't fit).
local function renderCooling(rack: any, nextOrder: () -> number)
	local hot = rack.heat > rack.cooling
	label(`Cooling · Heat {rack.heat} / Cooling {math.floor(rack.cooling * 10 + 0.5) / 10}`, UDim2.new(1, -8, 0, 28), rackList, if hot then RED else MUTED).LayoutOrder = nextOrder()
	local fitted = rack.coolers or {}
	for index, id in fitted do
		local item = Config.ItemsById[id]
		if item then
			local buttons = row(rackList, item.name, coolingHere(item, rack), nextOrder())
			button("Take off", SLATE, UDim2.new(0.6, 0, 1, 0), buttons, function()
				request("removeCooler", nil, rack.anchor, index)
			end)
		end
	end
	local any = false
	for _, item in Config.Items do
		local spare = state.inventory[item.id]
		if spare and item.category == "Cooling" then
			any = true
			local choice = row(rackList, `{item.name} ×{spare}`, coolingHere(item, rack), nextOrder())
			local withIt = table.clone(fitted)
			table.insert(withIt, item.id)
			if Config.CoolerLayout(rack.id, withIt) then
				button("Fit", GREEN, UDim2.new(0.6, 0, 1, 0), choice, function()
					request("fitCooler", item.id, rack.anchor)
				end)
			else
				label("No room", UDim2.new(0.6, 0, 1, 0), choice, MUTED)
			end
		end
	end
	if not any and #fitted == 0 then
		label("No coolers in your inventory. Buy one in the Shop.", UDim2.new(1, -8, 0, 50), rackList, MUTED).LayoutOrder = nextOrder()
	end
end

-- The rack panel, bay by bay: each server placed in the bay with a Take out button, then the bay's free
-- slots with Place. Place lists the servers in the inventory; one goes into the first slot of the bay
-- where it fits.
local function renderRack()
	clearList(rackList)
	local rack = rackOf(openRack)
	if not rack then
		return
	end
	local rackItem = Config.ItemsById[rack.id]
	local tier = rackItem.tier :: number
	local contents = { rack = rack.id, servers = rack.servers }
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	renderCooling(rack, nextOrder)
	for bay = 1, Config.RackBays do
		label(`Bay {bay}`, UDim2.new(1, -8, 0, 28), rackList, MUTED).LayoutOrder = nextOrder()
		local first, used = (bay - 1) * tier + 1, 0
		for slot = first, first + tier - 1 do
			local server = Config.ItemsById[rack.servers[tostring(slot)] or ""]
			if server then
				used += server.slots :: number
				local match = if server.tier == rackItem.tier then " · Match +50%" else ""
				local buttons = row(rackList, server.name, `{server.slots} slot{if server.slots == 1 then "" else "s"}{match}`, nextOrder())
				button("Take out", SLATE, UDim2.new(0.6, 0, 1, 0), buttons, function()
					request("unplace", nil, rack.anchor, slot)
				end)
			end
		end
		local free = tier - used
		if free > 0 then
			local picked = choosingBay == bay
			local buttons = row(rackList, `{free} of {tier} slot{if tier == 1 then "" else "s"} free`, nil, nextOrder())
			button(if picked then "Cancel" else "Place", if picked then SLATE else GREEN, UDim2.new(0.6, 0, 1, 0), buttons, function()
				choosingBay = if picked then nil else bay
				renderRack()
			end)
			if picked then
				local any = false
				for _, item in Config.Items do
					local spare = state.inventory[item.id]
					if spare and item.category == "Server" then
						any = true
						local slot: number? = nil
						for s = first, first + tier - 1 do
							if not slot and Config.ServerFits(contents, item.id, s) then
								slot = s
							end
						end
						local match = if item.tier == rackItem.tier then " · Match +50%" else ""
						local fitText = if slot then `{item.slots} slot{if item.slots == 1 then "" else "s"}` else "Doesn't fit"
						local choice = row(rackList, `{item.name} ×{spare}`, `{fitText}{match}`, nextOrder())
						button("Place", if slot then GREEN else SLATE, UDim2.new(0.6, 0, 1, 0), choice, function()
							if slot then
								choosingBay = nil
								request("place", item.id, rack.anchor, slot)
							end
						end)
					end
				end
				if not any then
					label("No servers in your inventory. Buy one in the Shop.", UDim2.new(1, -8, 0, 50), rackList, MUTED).LayoutOrder = nextOrder()
				end
			end
		end
	end
end

-- The player's own rack Model for an anchor, or nil.
local function rackModel(anchor: string): Model?
	local plots = Workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
			local items = plot:FindFirstChild("Items")
			local model = items and items:FindFirstChild(anchor)
			return if model and model:IsA("Model") then model else nil
		end
	end
	return nil
end

local function openRackPanel(anchor: string)
	openRack, choosingBay, rackSignature = anchor, nil, ""
	shopPanel.Visible, inventoryPanel.Visible = false, false
	rackPanel.Visible = true
	renderRack()
end

-- Closes the rack panel when its rack is gone or the player walked away; redraws it when its servers changed.
local function updateRackPanel()
	if not rackPanel.Visible or not openRack then
		return
	end
	local rack = rackOf(openRack)
	local model = rackModel(openRack)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local far = model and model.PrimaryPart and root and (root.Position - model.PrimaryPart.Position).Magnitude > Config.RackRange + 2
	if not rack or far then
		rackPanel.Visible, openRack = false, nil
		return
	end
	local signature = HttpService:JSONEncode({ rack.id, rack.servers, rack.coolers, rack.heat, state.inventory })
	if signature ~= rackSignature then
		rackSignature = signature
		renderRack()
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
	if buildPanel.Visible then
		renderBuild()
	end
end

-- Opens the Build panel; after a tier-up, that tier's walls and roofing are marked New.
function UIController.openBuild(unlocked: string?)
	newTier = unlocked or newTier
	buildPanel.Visible = true
	shopPanel.Visible, inventoryPanel.Visible, rackPanel.Visible = false, false, false
	render()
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
	overheatBanner.Text = `Overheating! Running at {math.floor(state.efficiency * 100)}%. Fit better cooling to your hot racks.`
	if state.offlineEarned then
		showOfflinePopup(state.offlineEarned, state.offlineSeconds)
	end
	updateRackPanel()
	-- Rebuild the lists only when what is owned changes, so a button isn't replaced mid-tap.
	local nextTier = Config.BuildingTiers[Config.TierIndex[state.building.tier] + 1]
	local affordable = nextTier ~= nil and state.cash >= Config.UpgradePrice[nextTier] -- the Upgrade button lights up
	local signature = HttpService:JSONEncode({ state.items, state.racks, state.tool, state.inventory, state.building, affordable, buildPanel.Visible and state.wood })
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
	rackPanel, rackList = panel("Rack")
	buildPanel, buildList = panel("Build")

	-- Rack prompts: only the plot's owner sees them; "Open rack" opens the rack panel.
	local plots = Workspace:WaitForChild("Plots")
	local function hideIfNotMine(prompt: Instance)
		local plot = prompt:FindFirstAncestorWhichIsA("Model")
		while plot and plot.Parent ~= plots do
			plot = plot:FindFirstAncestorWhichIsA("Model")
		end
		if prompt:IsA("ProximityPrompt") and plot and plot:GetAttribute("OwnerUserId") ~= Players.LocalPlayer.UserId then
			prompt.Enabled = false
		end
	end
	for _, descendant in plots:GetDescendants() do
		hideIfNotMine(descendant)
	end
	plots.DescendantAdded:Connect(hideIfNotMine)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local model = prompt.Parent and prompt.Parent.Parent
		local anchor = if prompt.Name == "OpenPrompt" and model then model:GetAttribute("Anchor") else nil
		if type(anchor) == "string" and rackModel(anchor) == model then
			openRackPanel(anchor)
		end
	end)

	-- Custom-style prompts (the rack's) show as hints above the hotbar instead of over the rack: one row
	-- per prompt naming its key. A row is also a button, so touch players can tap or hold it.
	local hints = make("Frame", {
		Size = UDim2.fromOffset(360, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(0.5, 0, 1, -96), -- clears the Roblox hotbar
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
	}, gui)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hints)
	local hintRows: { [ProximityPrompt]: TextButton } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom or hintRows[prompt] then
			return
		end
		local key = if inputType == Enum.ProximityPromptInputType.Gamepad
			then prompt.GamepadKeyCode.Name
			elseif inputType == Enum.ProximityPromptInputType.Touch then "Tap"
			else prompt.KeyboardKeyCode.Name
		local row = make("TextButton", {
			Text = `{if prompt.HoldDuration > 0 then "Hold " else ""}[{key}]  {prompt.ActionText} · {prompt.ObjectText}`,
			Size = UDim2.new(1, 0, 0, TAP),
			BackgroundColor3 = PANEL,
			BackgroundTransparency = 0.15,
			TextColor3 = WHITE,
			Font = Enum.Font.GothamBold,
			TextSize = 18,
			AutoButtonColor = false,
			LayoutOrder = if prompt.HoldDuration > 0 then 2 else 1,
		}, hints)
		make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
		local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BackgroundTransparency = 0.5, ZIndex = 0 }, row)
		make("UICorner", { CornerRadius = UDim.new(0, 8) }, fill)
		row.MouseButton1Down:Connect(function()
			prompt:InputHoldBegin()
		end)
		for _, ended in { row.MouseButton1Up, row.MouseLeave } do
			ended:Connect(function()
				prompt:InputHoldEnd()
			end)
		end
		hintRows[prompt] = row
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		local row = hintRows[prompt]
		if row then
			row:Destroy()
			hintRows[prompt] = nil
		end
	end)
	-- A hold fills its row, left to right, over the hold time
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt)
		local row = hintRows[prompt]
		if row then
			TweenService:Create((row :: any).Fill, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.fromScale(1, 1) }):Play()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt)
		local row = hintRows[prompt]
		if row then
			TweenService:Create((row :: any).Fill, TweenInfo.new(0.1), { Size = UDim2.fromScale(0, 1) }):Play()
		end
	end)

	local menu = make("Frame", { Size = UDim2.fromOffset(150, TAP * 3 + 16), Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1 }, gui)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, menu) -- Shop first, whatever the names
	local shopButton = button("Shop", GREEN, UDim2.new(1, 0, 0, TAP), menu, function()
		shopPanel.Visible = not shopPanel.Visible
		inventoryPanel.Visible, rackPanel.Visible, buildPanel.Visible = false, false, false
		render()
	end)
	local inventoryButton = button("Inventory", BLUE, UDim2.new(1, 0, 0, TAP), menu, function()
		inventoryPanel.Visible = not inventoryPanel.Visible
		shopPanel.Visible, rackPanel.Visible, buildPanel.Visible = false, false, false
		render()
	end)
	-- Named so TutorialController can highlight them.
	shopButton.Name, shopButton.LayoutOrder = "ShopButton", 1
	inventoryButton.Name, inventoryButton.LayoutOrder = "InventoryButton", 2
	local buildButton = button("Build", Color3.fromRGB(170, 120, 50), UDim2.new(1, 0, 0, TAP), menu, function()
		buildPanel.Visible = not buildPanel.Visible
		shopPanel.Visible, inventoryPanel.Visible, rackPanel.Visible = false, false, false
		render()
	end)
	buildButton.Name, buildButton.LayoutOrder = "BuildButton", 3

	stateUpdate.OnClientEvent:Connect(onState)
end

return UIController
