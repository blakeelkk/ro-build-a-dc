--!strict
-- UIController: HUD, shop, inventory, the rack panel, the Build panel, refusal toasts and the offline-earnings popup.
-- Built in code. Shows what StateUpdate sends; reads the Workspace only to open the rack panel
-- from a rack's prompt and to close it when the player walks away.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))
local Theme = require(script.Parent.UI.Theme)

local UIController = {}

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
local setCash: (amount: number) -> ()
local setWood: (amount: number) -> ()
local incomeLabel: TextLabel
local woodValueLabel: TextLabel
local setPower: (value: number, max: number, text: string?, colour: string?) -> ()
local setHeat: (value: number, max: number, text: string?, colour: string?) -> ()
local overheatBanner: ImageLabel
local setOverheat: (title: string, subtitle: string?) -> ()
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

-- kind: "refusal" (red edge), "success" (green) or "info" (blue)
local function toast(text: string, kind: string?)
	UIKit.toast(text, kind or "info")
end

-- Sends a ShopRequest without blocking the UI, shows the server's answer, then calls onDone(ok).
function UIController.request(action: string, itemId: string?, a: any?, b: any?, onDone: ((ok: boolean) -> ())?)
	task.spawn(function()
		local ok, okOrError, message = pcall(shopRequest.InvokeServer, shopRequest, action, itemId, a, b)
		if not ok then
			toast("Couldn't reach the server", "refusal")
		elseif message then
			toast(message, if okOrError == true then "success" else "refusal")
			if okOrError == true and (action == "buy" or action == "sell") then
				UIKit.play("money")
			end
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

local ICONS = { Rack = "rack", Server = "server", Power = "generator", Cooling = "cooler", Tool = "axe", Wall = "wall", Roof = "roof" }

-- An item's own icon (Theme.Icon by item id), or its category's until it has one.
local function iconOf(item: any): string
	return if Theme.Icon[item.id] then item.id else ICONS[item.category]
end

-- What selling takes away when there's no spare, by category (Inventory.sell). Placed walls and roofing can't be sold.
local SELL_PLACED = {
	Server = "You have no spares, so this comes out of a rack.",
	Cooling = "You have no spares, so this comes off a rack.",
	Rack = "You have no spares, so this takes a rack off your plot. Its servers go to your inventory.",
	Power = "This takes one off your plot.",
}

-- Asks before selling one of an item. The rest of the screen is shaded and can't be pressed.
local function confirmSell(item: any)
	if (state.items[item.id] or 0) < 1 then
		request("sell", item.id) -- nothing to lose: the server says why not
		return
	end
	local old = gui:FindFirstChild("SellPopup")
	if old then
		old:Destroy()
	end
	local shade = make("TextButton", { Name = "SellPopup", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(2, 2), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.45, ZIndex = 20 }, gui)
	local popup, body = UIKit.popup("Sell?", iconOf(item), "Red", shade)
	local back = if item.woodCost then `{item.woodCost * Config.SellRefund} wood` else money(item.cost * Config.SellRefund)
	UIKit.text(`Sell 1 {item.name} for {back}?`, "Body", UDim2.new(1, -8, 0, 44), body).LayoutOrder = 1
	local warning = if (state.inventory[item.id] or 0) < 1 then SELL_PLACED[item.category] else nil
	UIKit.text(warning or "You get half its price back.", "Small", UDim2.new(1, -8, 0, 36), body, if warning then Theme.Colour.Gold else Theme.Colour.Muted).LayoutOrder = 2
	local actions = make("Frame", { Name = "Actions", Size = UDim2.new(1, -8, 0, TAP), BackgroundTransparency = 1, LayoutOrder = 3 }, body)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, actions)
	UIKit.button("Keep it", "Blue", UDim2.new(0.5, -4, 1, 0), actions, function()
		shade:Destroy()
	end).LayoutOrder = 1
	UIKit.button("Sell", "Red", UDim2.new(0.5, -4, 1, 0), actions, function()
		shade:Destroy()
		request("sell", item.id)
	end).LayoutOrder = 2
	UIKit.open(popup)
end

-- Whole numbers for the HUD's bars: "306", "54,827", "1.23M"
local function count(n: number): string
	n = math.floor(n)
	return if n < 10 then tostring(n) else Config.FormatNumber(n)
end

local function clearList(list: ScrollingFrame)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then -- keeps the list's layout and padding
			child:Destroy()
		end
	end
end

local function heading(list: ScrollingFrame, text: string, order: number, colour: Color3?)
	local h = UIKit.text(text, "Heading", UDim2.new(1, -8, 0, 30), list, colour or Theme.Colour.Gold)
	h.TextXAlignment, h.LayoutOrder = Enum.TextXAlignment.Left, order
end

-- Item cells: a 120 px card with a two-line detail under its name; on short screens a 96 px card and no
-- detail, so a whole row with its buttons fits on a landscape phone. Decided when drawn: at load the screen size
-- isn't known yet.
local CARD, DETAIL = 120, 32

-- A grid of item cells inside a panel's list.
-- width: cells wider than their card (room for three buttons) keep the card centred.
local function grid(list: ScrollingFrame, order: number, width: number?): Frame
	CARD, DETAIL = if UIKit.short() then 96 else 120, if UIKit.short() then 0 else 32
	local g = make("Frame", { Name = "Grid", Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order }, list)
	-- compact cells stay 112 wide (card centred) so a price still fits its button at 13 px
	make("UIGridLayout", { CellSize = UDim2.fromOffset(width or math.max(CARD, 112), CARD + DETAIL + 72), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, g)
	return g
end

-- One item: its card, then its name, a detail line and a row for its buttons. Returns the card and that row.
local function itemCell(parent: Instance, icon: string, rarity: number, name: string, detail: string, order: number, skin: string?): (Frame, Frame)
	local cell = Instance.new("Frame")
	cell.Name, cell.BackgroundTransparency, cell.LayoutOrder = name, 1, order
	local card = UIKit.card(icon, rarity, cell, skin)
	card.Size, card.AnchorPoint, card.Position = UDim2.fromOffset(CARD, CARD), Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
	local title = UIKit.text(name, "Body", UDim2.new(1, 0, 0, 20), cell)
	title.Position, title.TextScaled = UDim2.fromOffset(0, CARD + 4), true
	make("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12 }, title) -- long names shrink to stay on one line
	if DETAIL > 0 then
		local info = UIKit.text(detail, "Small", UDim2.new(1, 0, 0, DETAIL), cell, Theme.Colour.Muted)
		info.Position = UDim2.fromOffset(0, CARD + 24)
	end
	local actions = make("Frame", { Name = "Actions", Size = UDim2.new(1, 0, 0, TAP), Position = UDim2.new(0, 0, 1, -TAP), BackgroundTransparency = 1 }, cell)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, actions)
	cell.Parent = parent
	return cell:FindFirstChild("Card") :: Frame, actions
end

local SKINS = { Power = "Volt", Cooling = "Ice" } :: { [string]: string }

-- A row: a title and a detail line on the left, buttons on the right; with an item, its small tier card comes first.
local function row(list: ScrollingFrame, title: string, detail: string?, order: number, item: any?): Frame
	return UIKit.row(title, detail, list, order, if item then iconOf(item) else nil, if item then item.tier else nil, if item then SKINS[item.category] else nil)
end

local function detailOf(item: any): string
	if item.category == "Rack" then
		local size = item.size :: { number }
		return `{item.slots} slots · {size[1]}×{size[2]} tiles`
	elseif item.category == "Server" then
		return `+{money(item.income or 0)}/s · power {item.powerDraw} · heat {item.heat}`
	elseif item.category == "Power" then
		return `+{item.powerOutput} power`
	elseif item.category == "Cooling" then
		return `+{Config.FormatNumber(item.coolingOutput)} cooling · tier {item.tier} and below`
	end
	return `{item.damage} damage per hit · every {item.cooldown}s`
end

-- Short prices for card buttons: "$10", "$1,000", "$12K", "$150K", "$1.50M"
local function price(n: number): string
	if n >= 1e4 and n < 1e6 then
		return `${string.format("%g", math.floor(n / 100) / 10)}K`
	end
	return money(n)
end

local function setText(b: GuiButton, text: string)
	(b:FindFirstChildWhichIsA("TextLabel") :: TextLabel).Text = text
end

-- The Shop's cells are built once per tab; later states only change their counts and buttons in place, so
-- nothing moves under a finger.
local shopTabs: { [string]: ImageButton } = {}
local shopCells: { [string]: { card: Frame, buy: ImageButton } } = {}
local shopBuiltTab: string? = nil

local function renderShop()
	for id, tab in shopTabs do
		UIKit.selectTab(tab, id == shopTab)
	end
	if shopBuiltTab ~= shopTab then
		shopBuiltTab = shopTab
		clearList(shopList)
		shopCells = {}
		local g = grid(shopList, 1)
		local rank = 0
		for _, item in Config.Items do
			if item.category == shopTab then
				rank += 1
				local card, actions = itemCell(g, iconOf(item), item.tier or rank, item.name, detailOf(item), rank, SKINS[shopTab])
				card:SetAttribute("Rarity", if item.tier then `Tier {item.tier}` else nil)
				if shopTab == "Tool" then
					-- Axes: buy once, never sold. The best one owned is the one in hand.
					shopCells[item.id] = { card = card, buy = UIKit.button(price(item.cost), "Green", UDim2.fromScale(1, 1), actions, function()
						request("buy", item.id)
					end) }
				else
					shopCells[item.id] = { card = card, buy = UIKit.button(price(item.cost), "Green", UDim2.new(1, -52, 1, 0), actions, function()
						request("buy", item.id)
					end) }
					UIKit.button("Sell", "Red", UDim2.new(0, 48, 1, 0), actions, function()
						confirmSell(item)
					end)
				end
			end
		end
	end
	local current = Config.ItemsById[state.tool]
	for id, cell in shopCells do
		local item = Config.ItemsById[id]
		if item.category == "Tool" then
			local owned = item.cost <= current.cost
			cell.card:SetAttribute("State", if id == state.tool then "placed" else nil)
			setText(cell.buy, if id == state.tool then "Equipped" elseif owned then "Owned" else price(item.cost))
			UIKit.setEnabled(cell.buy, not owned)
		else
			local owned = state.items[id] or 0
			cell.card:SetAttribute("Qty", if owned > 0 then `x{owned}` else nil)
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
	local function none(text: string)
		local t = UIKit.text(text, "Body", UDim2.new(1, -8, 0, 30), inventoryList, Theme.Colour.Muted)
		t.TextXAlignment, t.LayoutOrder = Enum.TextXAlignment.Left, nextOrder()
	end

	heading(inventoryList, "Racks waiting to be placed", nextOrder())
	local racks = grid(inventoryList, nextOrder())
	for _, item in Config.Items do
		local count = state.inventory[item.id]
		if count and item.category == "Rack" then
			local card, actions = itemCell(racks, iconOf(item), item.tier, item.name, detailOf(item), item.tier)
			card:SetAttribute("Qty", `x{count}`)
			card:SetAttribute("Rarity", `Tier {item.tier}`)
			UIKit.button("Place", "Green", UDim2.fromScale(1, 1), actions, function()
				local handler = UIController.placeRackHandler
				if handler then
					inventoryPanel.Visible = false
					handler(item.id)
				end
			end)
		end
	end
	if not racks:FindFirstChildWhichIsA("GuiObject") then -- nothing waiting
		racks:Destroy()
		none("None. Buy racks in the Shop.")
	end

	heading(inventoryList, "Servers waiting to be placed", nextOrder())
	local servers = grid(inventoryList, nextOrder())
	for _, item in Config.Items do
		local count = state.inventory[item.id]
		if count and item.category == "Server" then
			local card, actions = itemCell(servers, iconOf(item), item.tier, item.name, detailOf(item), item.tier)
			card:SetAttribute("Qty", `x{count}`)
			card:SetAttribute("Rarity", `Tier {item.tier}`)
			local hint = UIKit.text("Open a rack to place", "Small", UDim2.fromScale(1, 1), actions, Theme.Colour.Muted)
			hint.TextWrapped = true
		end
	end
	if not servers:FindFirstChildWhichIsA("GuiObject") then -- nothing waiting
		servers:Destroy()
		none("None. Buy servers in the Shop.")
	end
end

local function tierName(tier: string): string
	return string.upper(string.sub(tier, 1, 1)) .. string.sub(tier, 2)
end

-- The Build panel: the floor tier, the two modes (laying floors, picking pieces up), the next floor upgrade with
-- its floors bar, then walls and roofing as card grids, one per unlocked tier.
local function renderBuild()
	clearList(buildList)
	local building = state.building
	local floors = 0
	for _ in building.storeys["0"].floors do
		floors += 1
	end
	local tier = building.tier
	local floorCost = Config.FloorPrice[tier]
	local floorPrice = if floorCost.wood then `{floorCost.wood} wood` else money(floorCost.cash or 0)
	heading(buildList, `{tierName(tier)} floors · {floors} laid`, 1)
	local modes = make("Frame", { Name = "Modes", Size = UDim2.new(1, -8, 0, 52), BackgroundTransparency = 1, LayoutOrder = 2 }, buildList)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, modes)
	UIKit.button(`Floor mode · {floorPrice} each`, if floorCost.wood then "Wood" else "Green", UDim2.new(0.5, -4, 1, 0), modes, function()
		local handler = UIController.onFloorMode
		if handler then
			buildPanel.Visible = false
			handler()
		end
	end).LayoutOrder = 1
	UIKit.button("Pick up mode", "Blue", UDim2.new(0.5, -4, 1, 0), modes, function()
		local handler = UIController.onPickUpMode
		if handler then
			buildPanel.Visible = false
			handler()
		end
	end).LayoutOrder = 2
	local nextTier = Config.BuildingTiers[Config.TierIndex[tier] + 1]
	if nextTier then
		local need, cost = Config.FloorsToUpgrade[nextTier], Config.UpgradePrice[nextTier]
		local ready = floors >= need and state.cash >= cost
		local upRow = row(buildList, `Upgrade floors to {tierName(nextTier)}`, `{money(cost)} · lay {need} floors first`, 3)
		local up = UIKit.button(if ready then "Upgrade" else "Not yet", "Gold", UDim2.new(0.8, 0, 1, 0), upRow, function()
			if ready then
				request("upgradeFloors")
			end
		end)
		UIKit.setEnabled(up, ready)
		local setFloors, floorsBar = UIKit.bar("Gold", UDim2.new(1, -8, 0, 20), buildList)
		floorsBar.LayoutOrder = 4
		setFloors(floors, need, `Floors {floors} / {need}`)
	else
		local top = UIKit.text("Your floors are at the top tier.", "Body", UDim2.new(1, -8, 0, 26), buildList, Theme.Colour.Muted)
		top.TextXAlignment, top.LayoutOrder = Enum.TextXAlignment.Left, 4
	end

	-- Walls and roofing of every unlocked tier: buy, place what you have, sell what isn't placed.
	local order = 4
	for _, section in { { "Wall", "Walls" }, { "Roof", "Roofing" } } do
		order += 1
		heading(buildList, section[2], order)
		for t, pieceTier in Config.BuildingTiers do
			if t > Config.TierIndex[tier] then
				continue
			end
			order += 1
			local sub = UIKit.text(`{tierName(pieceTier)}{if newTier == pieceTier then "  · NEW" else ""}`, "Body", UDim2.new(1, -8, 0, 22), buildList, Theme.Colour.Muted)
			sub.TextXAlignment, sub.LayoutOrder = Enum.TextXAlignment.Left, order
			order += 1
			local g = grid(buildList, order, 164)
			local rank = 0
			for _, item in Config.Items do
				if item.category ~= section[1] or item.buildTier ~= pieceTier then
					continue
				end
				rank += 1
				local spare = state.inventory[item.id] or 0
				local what = if item.category == "Wall" then `{Config.WallHeight[pieceTier]} studs tall` elseif Config.RoofEdgeKinds[item.kind :: string] then "Goes on a tile edge" else "Covers one tile"
				local card, actions = itemCell(g, iconOf(item), t, item.name, what, rank)
				card:SetAttribute("Qty", if spare > 0 then `x{spare}` else nil)
				card:SetAttribute("Rarity", tierName(pieceTier))
				card:SetAttribute("Level", if newTier == pieceTier then "NEW" else nil)
				-- Buy sits rightmost and never moves; Place and Sell appear to its left once you have some.
				-- Wood prices get the wood colour and the wood icon, so they never read as cash.
				UIKit.button(if item.woodCost then tostring(item.woodCost) else price(item.cost), if item.woodCost then "Wood" else "Green", if spare > 0 then UDim2.new(0, 56, 1, 0) else UDim2.fromScale(1, 1), actions, function()
					request("buy", item.id)
				end, if item.woodCost then "wood" else nil).LayoutOrder = 3
				if spare > 0 then
					UIKit.button("Place", "Blue", UDim2.new(0, 52, 1, 0), actions, function()
						local handler = UIController.onPlacePiece
						if handler then
							buildPanel.Visible = false
							handler(item.id)
						end
					end).LayoutOrder = 2
					UIKit.button("Sell", "Red", UDim2.new(0, 44, 1, 0), actions, function()
						confirmSell(item)
					end).LayoutOrder = 1
				end
			end
		end
	end
	local nextUnlock = Config.BuildingTiers[Config.TierIndex[tier] + 1]
	if nextUnlock then
		local note = UIKit.text(`{tierName(nextUnlock)} walls and roofing unlock with the {tierName(nextUnlock)} floor upgrade.`, "Body", UDim2.new(1, -8, 0, 26), buildList, Theme.Colour.Muted)
		note.TextXAlignment, note.LayoutOrder = Enum.TextXAlignment.Left, order + 1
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

-- The rack panel's Cooling section: the rack's heat against its coolers, then one row per kind of cooler you
-- have: how many are on this rack out of those here and in the inventory, with Take off and Fit.
local function renderCooling(rack: any, nextOrder: () -> number)
	local hot = rack.heat > rack.cooling
	heading(rackList, "Cooling", nextOrder(), Theme.Colour.Ice)
	-- heat against cooling: icy while the coolers keep up, full and red once the rack runs hotter than its coolers can take
	local setHeat, heatBar = UIKit.bar("Ice", UDim2.new(1, -8, 0, 22), rackList)
	heatBar.LayoutOrder = nextOrder()
	setHeat(rack.heat, math.max(rack.cooling, 1), `Heat {rack.heat} / Cooling {math.floor(rack.cooling * 10 + 0.5) / 10}`, if hot then "Red" else nil)
	local fitted = rack.coolers or {}
	local any = false
	for _, item in Config.Items do
		if item.category ~= "Cooling" then
			continue
		end
		local spare = state.inventory[item.id] or 0
		local on, last = 0, nil :: number?
		for index, id in fitted do
			if id == item.id then
				on, last = on + 1, index
			end
		end
		if on + spare == 0 then
			continue
		end
		any = true
		local here = Config.CoolerOutput(item.id, rack.id)
		local each = `+{math.floor(here * 10 + 0.5) / 10} each{if here < item.coolingOutput then " (low tier)" else ""}`
		local actions = row(rackList, item.name, `{on} of {on + spare} attached · {each}`, nextOrder(), item)
		local off = UIKit.button("Take off", "Blue", UDim2.new(0.5, -3, 1, 0), actions, function()
			request("removeCooler", nil, rack.anchor, last)
		end)
		UIKit.setEnabled(off, on > 0)
		local withIt = table.clone(fitted)
		table.insert(withIt, item.id)
		local room = Config.CoolerLayout(rack.id, withIt) ~= nil
		local fit = UIKit.button(if room then "Fit" else "No room", "Green", UDim2.new(0.5, -3, 1, 0), actions, function()
			request("fitCooler", item.id, rack.anchor)
		end)
		off.LayoutOrder, fit.LayoutOrder = 1, 2
		UIKit.setEnabled(fit, room and spare > 0)
	end
	if not any then
		local none = UIKit.text("No coolers in your inventory. Buy one in the Shop.", "Body", UDim2.new(1, -8, 0, 26), rackList, Theme.Colour.Muted)
		none.TextXAlignment, none.LayoutOrder = Enum.TextXAlignment.Left, nextOrder()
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
	UIKit.setTitle(rackPanel, rackItem.name)
	local tier = rackItem.tier :: number
	local contents = { rack = rack.id, servers = rack.servers }
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	renderCooling(rack, nextOrder)
	heading(rackList, `Servers · {Config.RackBays} bays of {tier} slot{if tier == 1 then "" else "s"}`, nextOrder())
	for bay = 1, Config.RackBays do
		-- A bay: its name, free slots and Place on top; under that its servers as small cards with Take out.
		local box = make("Frame", { Name = `Bay{bay}`, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Colour.NavyRow, LayoutOrder = nextOrder() }, rackList)
		make("UIStroke", { Color = Theme.Colour.Line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
		make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)
		local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, TAP), BackgroundTransparency = 1, LayoutOrder = 1 }, box)
		local first, used = (bay - 1) * tier + 1, 0
		local strip = make("Frame", { Name = "Servers", Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1, LayoutOrder = 2 }, box)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, strip)
		for slot = first, first + tier - 1 do
			local server = Config.ItemsById[rack.servers[tostring(slot)] or ""]
			if server then
				used += server.slots :: number
				local mini = make("Frame", { Name = server.name, Size = UDim2.fromOffset(72, 120), BackgroundTransparency = 1, LayoutOrder = slot }, strip)
				local card = UIKit.card(iconOf(server), server.tier :: number, mini)
				card.Size = UDim2.fromOffset(72, 72)
				card:SetAttribute("Rarity", `T{server.tier}`)
				card:SetAttribute("Level", if server.tier == rackItem.tier then "+50%" else nil) -- a matching tier earns the bonus
				local out = UIKit.button("Take out", "Blue", UDim2.new(1, 0, 0, TAP), mini, function()
					request("unplace", nil, rack.anchor, slot)
				end)
				out.Position = UDim2.fromOffset(0, 76)
			end
		end
		if used == 0 then
			strip:Destroy()
		end
		local free = tier - used
		local title = UIKit.text(`Bay {bay}`, "Body", UDim2.new(0.6, 0, 0, 22), head)
		title.TextXAlignment = Enum.TextXAlignment.Left
		local sub = UIKit.text(`{free} of {tier} slot{if tier == 1 then "" else "s"} free`, "Small", UDim2.new(0.6, 0, 0, 18), head, Theme.Colour.Muted)
		sub.TextXAlignment, sub.Position = Enum.TextXAlignment.Left, UDim2.fromOffset(0, 24)
		if free > 0 then
			local picked = choosingBay == bay
			local b = UIKit.button(if picked then "Cancel" else "Place", if picked then "Red" else "Green", UDim2.fromOffset(120, TAP), head, function()
				choosingBay = if picked then nil else bay
				renderRack()
			end)
			b.AnchorPoint, b.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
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
						local choice = row(rackList, `{item.name} ×{spare}`, `{fitText}{match}`, nextOrder(), item)
						local place = UIKit.button("Place", "Green", UDim2.new(0.6, 0, 1, 0), choice, function()
							if slot then
								choosingBay = nil
								request("place", item.id, rack.anchor, slot)
							end
						end)
						UIKit.setEnabled(place, slot ~= nil)
					end
				end
				if not any then
					local none = UIKit.text("No servers in your inventory. Buy one in the Shop.", "Body", UDim2.new(1, -8, 0, 26), rackList, Theme.Colour.Muted)
					none.TextXAlignment, none.LayoutOrder = Enum.TextXAlignment.Left, nextOrder()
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

-- A titled panel with a close button and a scrolling list, in its screen's accent (style guide 4.1).
local function panel(title: string, icon: string, accent: string): (Frame, ScrollingFrame, Frame)
	return UIKit.panel(title, icon, accent, gui)
end

local function showOfflinePopup(earned: number, seconds: number)
	local hours, minutes = seconds // 3600, (seconds % 3600) // 60
	local away = if hours > 0 then `{hours}h {minutes}m` else `{minutes}m`
	local old = gui:FindFirstChild("OfflinePopup")
	if old then
		earned += old:GetAttribute("Earned") -- one popup, adding up anything not yet collected
		old:Destroy()
	end
	local popup, body = UIKit.popup("Welcome back", "cash", "Gold", gui)
	popup.Name = "OfflinePopup"
	popup:SetAttribute("Earned", earned)
	UIKit.text(`While you were away ({away}), your data centre earned`, "Body", UDim2.new(1, -8, 0, 44), body).LayoutOrder = 1
	local amount = UIKit.text("$0", "Heading", UDim2.new(1, -8, 0, 40), body, Theme.Colour.Gold)
	amount.TextSize, amount.LayoutOrder = Theme.Text.Heading.size * 1.6, 2
	-- the amount counts up to what was earned
	local shown = Instance.new("NumberValue")
	shown.Changed:Connect(function(v: number)
		amount.Text = money(v)
	end)
	shown.Parent = popup
	TweenService:Create(shown, TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = earned }):Play()
	UIKit.button("Collect", "Green", UDim2.new(1, -8, 0, TAP), body, function()
		popup:Destroy()
	end).LayoutOrder = 3
	UIKit.open(popup)
end

local function onState(newState: any)
	state = newState
	setCash(state.cash)
	incomeLabel.Text = `+{money(state.income)}/s`
	setWood(state.wood)
	woodValueLabel.Text = `sells for {money(state.wood * Config.WoodValue)} at your stand`
	setPower(state.powerUsed, state.powerCap, `Power {count(state.powerUsed)} / {count(state.powerCap)}`, if state.powerUsed >= state.powerCap then "Red" else nil)
	-- the heat bar fills with heat against cooling: icy while cooling keeps up, red once it doesn't
	setHeat(state.heat, math.max(state.cooling, 1), `Heat {count(state.heat)} / Cooling {count(state.cooling)}`, if state.heat > state.cooling then "Red" else nil)
	if state.message then
		toast(state.message)
	end
	overheatBanner.Visible = state.efficiency < 1
	setOverheat(`Overheating! Running at {math.floor(state.efficiency * 100)}%`, "Fit better cooling to your hot racks.")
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

	gui = make("ScreenGui", {
		Name = "DataCenterUI",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- nothing under Roblox's own buttons
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	UIKit.scaled(gui)

	-- Top right: Cash with its income under it, Wood with what it sells for, then Power and Heat as thin bars.
	local hud = make("Frame", {
		Name = "HUD",
		Size = UDim2.fromOffset(232, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		BackgroundTransparency = 1,
	}, gui)
	make("UIListLayout", { Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }, hud)
	local cash = UIKit.currencyBar("cash", hud, nil)
	cash.root.LayoutOrder, setCash = 1, cash.set
	incomeLabel = UIKit.text("+$0.0/s", "Body", UDim2.fromOffset(212, 20), hud, Theme.Colour.Green)
	incomeLabel.TextXAlignment, incomeLabel.LayoutOrder = Enum.TextXAlignment.Right, 2
	local wood = UIKit.currencyBar("wood", hud, nil)
	wood.root.LayoutOrder, setWood = 3, wood.set
	woodValueLabel = UIKit.text("", "Small", UDim2.fromOffset(212, 16), hud, Theme.Colour.Muted)
	woodValueLabel.TextXAlignment, woodValueLabel.LayoutOrder = Enum.TextXAlignment.Right, 4
	local powerBar, heatBar
	setPower, powerBar = UIKit.bar("Volt", UDim2.fromOffset(212, 22), hud)
	setHeat, heatBar = UIKit.bar("Ice", UDim2.fromOffset(212, 22), hud)
	powerBar.LayoutOrder, heatBar.LayoutOrder = 5, 6
	if UIKit.short() then -- landscape phones: without the wood's sale price
		woodValueLabel.Visible = false
	end

	overheatBanner, setOverheat = UIKit.banner("heat", "Red", gui)

	-- The hotbar first: panels end above it.
	local tray = UIKit.hotbar(gui)
	tray.ZIndex = 7 -- above the panels (5), so the open screen's tile shows and the others stay one tap away

	local shopBar
	shopPanel, shopList, shopBar = panel("Shop", "shop", "Red")
	for _, tab in { { "Rack", "Racks", "Purple" }, { "Server", "Servers", "Blue" }, { "Power", "Power", "Volt" }, { "Cooling", "Cooling", "Ice" }, { "Tool", "Axes", "Wood" } } do
		shopTabs[tab[1]] = UIKit.tab(tab[2], ICONS[tab[1]], tab[3], shopBar, function()
			shopTab = tab[1]
			render()
		end)
	end
	inventoryPanel, inventoryList = panel("Inventory", "inventory", "Blue")
	rackPanel, rackList = panel("Rack", "rack", "Purple")
	buildPanel, buildList = panel("Build", "build", "Gold")
	if UIKit.short() then
		-- Landscape phones: panels sit left of the HUD column instead of covering it (and its corner, where the
		-- close button stopped taking taps), still wide enough for five compact cards.
		local reserve = 232 + 24 -- the HUD column, plus a gap
		for _, p in { shopPanel, inventoryPanel, rackPanel, buildPanel } do
			p.AnchorPoint, p.Position, p.Size = Vector2.new(0, 0.5), UDim2.new(0, 12, 0.55, 0), UDim2.new(1, -(reserve + 12), 0.8, 0)
		end
	end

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
		Name = "Hints",
		Size = UDim2.fromOffset(360, 0), -- clear of the HUD column on a landscape phone
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
	}, gui)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hints)
	local hintRows: { [ProximityPrompt]: GuiButton } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom or hintRows[prompt] then
			return
		end
		local touch = inputType == Enum.ProximityPromptInputType.Touch
		local key = if inputType == Enum.ProximityPromptInputType.Gamepad
			then string.gsub(prompt.GamepadKeyCode.Name, "^Button", "")
			else prompt.KeyboardKeyCode.Name
		-- a slanted dark row: the key in a white square on the left, then what it does
		local row = UIKit.button("", "NavyDeep", UDim2.new(1, 0, 0, Theme.Tap), hints, function() end)
		row.LayoutOrder = if prompt.HoldDuration > 0 then 2 else 1
		local text = row:FindFirstChildWhichIsA("TextLabel") :: TextLabel
		text.Text = `{if prompt.HoldDuration > 0 then (if touch then "Hold  " else "Hold ") else (if touch then "Tap  " else "")}{prompt.ActionText} · {prompt.ObjectText}`
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Position, text.Size = UDim2.fromOffset(if touch then 18 else 52, 0), UDim2.new(1, if touch then -30 else -64, 1, 0)
		if not touch then
			local k = UIKit.keybind(key, row)
			k.AnchorPoint, k.Position, k.Size = Vector2.new(0, 0.5), UDim2.new(0, 18, 0.5, 0), UDim2.fromOffset(26, 26)
		end
		-- a hold fills a green strip inside the row's slanted ends
		local track = make("Frame", { Name = "Track", Size = UDim2.new(1, -36, 0, 4), Position = UDim2.new(0, 18, 1, -8), BackgroundTransparency = 1, ClipsDescendants = true }, row)
		make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Colour.Green }, track)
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
			TweenService:Create((row :: any).Track.Fill, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.fromScale(1, 1) }):Play()
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt: ProximityPrompt)
		local row = hintRows[prompt]
		if row then
			TweenService:Create((row :: any).Track.Fill, TweenInfo.new(0.1), { Size = UDim2.fromScale(0, 1) }):Play()
		end
	end)

	-- The hotbar: one tile per screen, in that screen's accent. It sits just above Roblox's own tool bar (the
	-- axes), and the hints sit above it. Each tile rises while its panel is open, however the panel was opened.
	local all = { shopPanel, inventoryPanel, rackPanel, buildPanel }
	local function toggle(open: Frame)
		return function()
			for _, p in all do
				if p == open and not p.Visible then
					UIKit.open(p)
				elseif p.Visible then
					UIKit.close(p)
				end
			end
			render()
		end
	end
	-- On a short screen a panel covers the hotbar's height, so the hotbar hides while one is open; the prompt hints
	-- always do.
	local function syncTray()
		local anyOpen = false
		for _, p in all do
			anyOpen = anyOpen or p.Visible
		end
		tray.Visible = not (anyOpen and UIKit.short())
		hints.Visible = not anyOpen -- the prompt hints sit where an open panel's bottom is
	end
	for _, p in all do
		p:GetPropertyChangedSignal("Visible"):Connect(syncTray)
	end
	-- Named so TutorialController can highlight them.
	for order, spec in { { "Shop", "shop", "Red", shopPanel }, { "Inventory", "inventory", "Blue", inventoryPanel }, { "Build", "build", "Gold", buildPanel } } do
		local tile = UIKit.hotbarTile(spec[1], spec[2], spec[3], tray, toggle(spec[4]))
		tile.Name = spec[1] .. "Button"
		tile.Parent.LayoutOrder = order;
		(spec[4] :: Frame):GetPropertyChangedSignal("Visible"):Connect(function()
			UIKit.setTileOpen(tile, (spec[4] :: Frame).Visible)
		end)
	end
	-- Roblox's tool bar takes the bottom 70 px; on touch the tray also clears the thumbstick's top edge.
	local function placeHotbar()
		local lift = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 80 else 72
		tray.Position = UDim2.new(0.5, 0, 1, -lift)
		-- centred above the tray; on a short screen at the left, clear of the HUD column
		local left = UIKit.short()
		hints.AnchorPoint = Vector2.new(if left then 0 else 0.5, 1)
		hints.Position = UDim2.new(if left then 0 else 0.5, if left then 12 else 0, 1, -lift - tray.Size.Y.Offset - 16)
		UIKit.fitPanels()
	end
	placeHotbar()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(placeHotbar)

	stateUpdate.OnClientEvent:Connect(onState)
end

return UIController
