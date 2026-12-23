--!strict
-- EconomyService: the one-second income tick, shop requests, offline earnings,
-- leaderstats, and the StateUpdate each player's UI is drawn from.
-- The rules themselves live in Inventory; this service checks argument types,
-- applies a change, then rebuilds the plot and sends fresh state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig)
local Analytics = require(script.Parent.Parent.Analytics)
local Construction = require(script.Parent.Parent.Construction)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local Net = require(script.Parent.Parent.Net)
local PlotService = require(script.Parent.PlotService)
local TutorialService = require(script.Parent.TutorialService)

local EconomyService = {}
-- Set by ForestService (which requires this module): true if a standing tree reaches into the space a
-- rack would take (rack id, anchor, facing).
EconomyService.treeInRack = nil :: ((Player, string, string, number) -> boolean)?

type State = {
	data: any,
	stats: Config.Stats?, -- cleared whenever placements change
	earnedValue: IntValue, -- leaderstats: lifetime earnings (v0.4)
	unloggedIncome: number, -- server income not yet sent to analytics, which is logged once a minute
	offlineEarned: number?, -- sent once, with the next StateUpdate
	offlineSeconds: number?,
}

local states: { [Player]: State } = {}
local stateUpdate: RemoteEvent
local tierUp: RemoteEvent
local milestone: RemoteEvent
-- Who has had the Quantum Rack milestone. shortcut: kept only while they're on this server, so selling the rack and
-- buying another after rejoining announces it again; save it if that's ever abused.
local quantumTold: { [Player]: boolean } = {}
local changedListeners: { (Player, any) -> () } = {}

local function statsFor(state: State): Config.Stats
	if not state.stats then
		state.stats = Config.ComputeStats(state.data.placements)
	end
	return state.stats :: Config.Stats
end

-- v0.1 has no power limit or overheating (review C11), so efficiency stays 1.
local function efficiencyOf(stats: Config.Stats): number
	return if Config.PowerAndHeat then stats.efficiency else 1
end

-- Income per second: already scaled rack by rack for heat (Config.ComputeStats), so never multiply it by efficiency.
local function incomeOf(stats: Config.Stats): number
	return if Config.PowerAndHeat then stats.income else stats.rawIncome
end

local function send(player: Player, message: string?)
	local state = states[player]
	local data = state.data
	local stats = statsFor(state)
	local efficiency = efficiencyOf(stats)
	local racks = {}
	for _, anchor in Inventory.rackAnchors(data) do
		local contents = data.placements[anchor]
		local rackStats = stats.racks[anchor]
		table.insert(racks, {
			anchor = anchor,
			id = contents.rack,
			facing = contents.facing,
			servers = contents.servers,
			coolers = Config.RackCoolers(contents),
			heat = rackStats.heat,
			cooling = rackStats.cooling,
			efficiency = if Config.PowerAndHeat then rackStats.efficiency else 1,
		})
	end
	stateUpdate:FireClient(player, {
		cash = data.cash,
		income = incomeOf(stats),
		efficiency = efficiency,
		powerUsed = stats.powerUsed,
		powerCap = stats.powerCap,
		heat = stats.heat,
		cooling = stats.cooling,
		items = data.items,
		inventory = Inventory.unplaced(data),
		racks = racks,
		takenTiles = Config.TakenTiles(data.placements),
		clearedTiles = data.clearedTiles,
		wood = data.wood,
		tool = data.tool,
		building = data.building, -- v0.5: floor tier, floors, walls, edge pieces and roofs per storey
		message = message, -- a toast for changes that don't come from ShopRequest, such as selling wood
		offlineEarned = state.offlineEarned,
		offlineSeconds = state.offlineSeconds,
	})
	state.offlineEarned, state.offlineSeconds = nil, nil
	state.earnedValue.Value = math.floor(data.lifetimeEarned)
end

local function earn(state: State, amount: number)
	state.data.cash += amount
	state.data.lifetimeEarned += amount
end

-- Call after anything changes what the player owns or where it sits.
function EconomyService.changed(player: Player)
	local state = states[player]
	if state then
		state.stats = nil
		PlotService.build(player, state.data)
		for _, listener in changedListeners do
			listener(player, state.data)
		end
		if efficiencyOf(statsFor(state)) < 1 then
			TutorialService.trigger(player, "heat")
		end
		send(player)
	end
end

-- Runs after every changed(), once the plot is rebuilt. ForestService uses it to swap axes and regrow trees.
function EconomyService.onChanged(listener: (Player, any) -> ())
	table.insert(changedListeners, listener)
end

-- Sends fresh state, with an optional toast, when only cash or wood changed (no rebuild needed).
function EconomyService.sync(player: Player, message: string?)
	if states[player] then
		send(player, message)
	end
end

-- The loaded save, for DebugService. Nil while loading.
function EconomyService.dataFor(player: Player): any
	local state = states[player]
	return if state then state.data else nil
end

-- Pays earnings for secondsAway at the offline rate, and queues the popup.
function EconomyService.payOffline(player: Player, secondsAway: number)
	local state = states[player]
	local stats = statsFor(state)
	local amount, seconds = Config.OfflineEarnings(secondsAway, incomeOf(stats), 1)
	if amount > 0 then
		earn(state, amount)
		Analytics.source(player, amount, state.data.cash, Enum.AnalyticsEconomyTransactionType.Gameplay, "offline")
		if seconds >= 60 then -- a quick rejoin still pays, without a popup
			state.offlineEarned, state.offlineSeconds = amount, seconds
		end
		Log.info("Economy", "offline earnings", { user = player.UserId, amount = math.floor(amount), seconds = seconds })
	end
	send(player)
end

local function refuse(action: string, message: string): (boolean, string)
	Log.refuse(`shop.{action}.{(string.gsub(message, " ", ""))}`)
	return false, message
end

local function owns(data: any, category: string): boolean
	for id, count in data.items do
		if count > 0 and Config.ItemsById[id] and Config.ItemsById[id].category == category then
			return true
		end
	end
	return false
end

-- Sends the income earned since the last flush to analytics as one event.
local function flushIncome(player: Player, state: State)
	Analytics.source(player, state.unloggedIncome, state.data.cash, Enum.AnalyticsEconomyTransactionType.Gameplay, "servers")
	state.unloggedIncome = 0
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- True if the character is within Config.RackRange of the rack, or the rack doesn't exist
-- (then Inventory refuses with "No rack there").
local function nearRack(player: Player, anchorKey: string): boolean
	local position = PlotService.rackPosition(player, anchorKey)
	if not position then
		return true
	end
	local root = rootOf(player)
	return root ~= nil and (root.Position - position).Magnitude <= Config.RackRange
end

-- ShopRequest(action, itemId, a, b):
--   "buy" / "sell", itemId
--   "placeRack", rackId, anchorKey: string, facing: 0..3  (standing on your own plot)
--   "place", serverId, anchorKey: string, startSlot: number  (within RackRange of the rack)
--   "unplace", nil, anchorKey: string, startSlot: number     (within RackRange of the rack)
--   Building (v0.5), each standing on your own plot:
--   "floor" / "removeFloor", nil, tile: string
--   "upgradeFloors"                                  (fires BuildingTierUp(tier, bannerText) on success)
--   "placeWall", wallId, edge: string, facing: number
--   "placeRoof", roofId, tile: string, { height: number, facing: number }
--   "placeEdge", roofId, edge: string
--   "pickUpPiece", what: "wall" | "roof" | "edge", key: string
local BUILD_ACTIONS = { floor = true, removeFloor = true, upgradeFloors = true, placeWall = true, placeRoof = true, placeEdge = true, pickUpPiece = true }

-- The building action, or nil if its arguments have the wrong types.
local function buildAction(data: any, action: string, itemId: any, a: any, b: any): (() -> (boolean, string))?
	if (action == "floor" or action == "removeFloor") and itemId == nil and type(a) == "string" and b == nil then
		return function()
			return (if action == "floor" then Construction.floor else Construction.removeFloor)(data, a)
		end
	elseif action == "upgradeFloors" and itemId == nil and a == nil and b == nil then
		return function()
			return Construction.upgradeFloors(data)
		end
	elseif action == "placeWall" and type(itemId) == "string" and type(a) == "string" and type(b) == "number" then
		return function()
			return Construction.placeWall(data, a, itemId, b)
		end
	elseif action == "placeEdge" and type(itemId) == "string" and type(a) == "string" and b == nil then
		return function()
			return Construction.placeEdge(data, a, itemId)
		end
	elseif action == "placeRoof" and type(itemId) == "string" and type(a) == "string" and type(b) == "table" then
		local height, facing = rawget(b, "height"), rawget(b, "facing")
		if type(height) ~= "number" or type(facing) ~= "number" then
			return nil
		end
		return function()
			return Construction.placeRoof(data, a, itemId, height, facing)
		end
	elseif action == "pickUpPiece" and type(itemId) == "string" and type(a) == "string" and b == nil then
		return function()
			return Construction.pickUp(data, a, itemId)
		end
	end
	return nil
end
-- What a request that just succeeded is worth telling the whole server, if anything: a new floor tier, or a first
-- Quantum Rack. data: the save after it.
function EconomyService.featOf(action: string, itemId: any, data: any): string?
	if action == "upgradeFloors" then
		local tier = data.building.tier
		return `{string.upper(string.sub(tier, 1, 1))}{string.sub(tier, 2)} floors`
	elseif action == "buy" and itemId == "rack_quantum" and data.items.rack_quantum == 1 then
		return "a first Quantum Rack"
	end
	return nil
end

-- Tells everyone on the server, and the rich guy tips his hat (RichGuyController).
function EconomyService.announce(player: Player, feat: string)
	milestone:FireAllClients(player.UserId, player.DisplayName, feat)
end

local function onShopRequest(player: Player, action: any, itemId: any, a: any, b: any): (boolean, string?)
	local state = states[player]
	if not state then
		return false, "Still loading"
	end
	local data = state.data
	local cashBefore = data.cash
	local ok, message
	if type(action) == "string" and BUILD_ACTIONS[action] then
		local run = buildAction(data, action, itemId, a, b)
		if not run then
			return refuse("bad", "Bad request")
		end
		local root = rootOf(player)
		if not root or not PlotService.owns(player, root.Position) then
			return refuse(action, "Stand on your own plot")
		end
		ok, message = run()
	elseif (action == "buy" or action == "sell") and type(itemId) == "string" then
		ok, message = (if action == "buy" then Inventory.buy else Inventory.sell)(data, itemId)
	elseif action == "placeRack" and type(itemId) == "string" and type(a) == "string" and Config.ValidFacing(b) then
		local root = rootOf(player)
		if not root or not PlotService.owns(player, root.Position) then
			return refuse(action, "Stand on your own plot")
		end
		-- On cleared land, a neighbouring tile's tree may still hang low over it; uncleared land gets
		-- Inventory's own "Clear the trees first".
		local tiles = Config.RackTiles(itemId, a, b)
		local cleared = tiles ~= nil
		for _, tile in tiles or {} do
			cleared = cleared and data.clearedTiles[tile] == true
		end
		local treeCheck = EconomyService.treeInRack
		if cleared and treeCheck and treeCheck(player, itemId, a, b) then
			ok, message = false, "A tree is in the way"
		else
			ok, message = Inventory.placeRack(data, itemId, a, b)
		end
	elseif (action == "place" and type(itemId) == "string" or action == "unplace" and itemId == nil) and type(a) == "string" and type(b) == "number" then
		if not nearRack(player, a) then
			return refuse(action, "Walk closer to the rack")
		end
		if action == "place" then
			ok, message = Inventory.placeServer(data, itemId, a, b)
		else
			ok, message = Inventory.unplaceServer(data, a, b)
		end
	elseif (action == "fitCooler" and type(itemId) == "string" and b == nil or action == "removeCooler" and itemId == nil and type(b) == "number") and type(a) == "string" then
		if not nearRack(player, a) then
			return refuse(action, "Walk closer to the rack")
		end
		if action == "fitCooler" then
			ok, message = Inventory.fitCooler(data, itemId, a)
		else
			ok, message = Inventory.removeCooler(data, a, b)
		end
	else
		return refuse("bad", "Bad request")
	end
	if not ok then
		if message == "Not enough power" then
			TutorialService.trigger(player, "power")
		elseif action == "placeRack" and (message == "Clear the trees first" or message == "Something's already there" or message == "A tree is in the way") then
			TutorialService.trigger(player, "expand")
		end
		return refuse(action, message)
	end
	local item = Config.ItemsById[itemId]
	if action == "buy" then
		Analytics.sink(player, item.cost, data.cash, item.id)
		if item.category == "Rack" and #Inventory.rackAnchors(data) == 0 then
			TutorialService.trigger(player, "placeRack")
		elseif item.category == "Server" and Config.ComputeStats(data.placements).powerUsed == 0 then -- only placed servers draw power
			TutorialService.trigger(player, "placeServer")
		end
	elseif action == "sell" then
		Analytics.source(player, item.cost * Config.SellRefund, data.cash, Enum.AnalyticsEconomyTransactionType.Shop, item.id)
	elseif action == "placeRack" and not owns(data, "Server") then
		TutorialService.trigger(player, "buyServer")
	elseif action == "floor" or action == "upgradeFloors" then
		Analytics.sink(player, cashBefore - data.cash, data.cash, if action == "floor" then "floor" else `floors_{data.building.tier}`) -- wood floors cost no cash: not logged
	end
	EconomyService.changed(player)
	if action == "upgradeFloors" then
		tierUp:FireClient(player, data.building.tier, message)
	end
	local feat = EconomyService.featOf(action, itemId, data)
	if feat and not (action == "buy" and quantumTold[player]) then
		quantumTold[player] = quantumTold[player] or action == "buy"
		EconomyService.announce(player, feat)
	end
	return true, message
end

-- A rack's "Pick up" prompt, held by the plot's owner (the prompt's range is checked by Roblox).
local function onPickUp(player: Player, anchorKey: string)
	local state = states[player]
	if not state then
		return
	end
	local ok, message = Inventory.pickUpRack(state.data, anchorKey)
	if not ok then
		refuse("pickUp", message)
		return
	end
	EconomyService.changed(player)
	EconomyService.sync(player, message)
end

function EconomyService.start()
	stateUpdate = Net.event("StateUpdate")
	tierUp = Net.event("BuildingTierUp")
	milestone = Net.event("Milestone")
	Net.handle("ShopRequest", 10, onShopRequest)
	PlotService.onPickUp(onPickUp)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(1)
			ticks += 1
			for player, state in states do
				local stats = statsFor(state)
				local income = incomeOf(stats)
				earn(state, income)
				state.unloggedIncome += income
				if ticks % 60 == 0 then
					flushIncome(player, state)
				end
				state.data.lastSeen = os.time() -- so a crash doesn't leave it stale
				send(player)
			end
		end
	end)
end

-- Adds leaderstats, pays offline earnings, and sends the first StateUpdate.
function EconomyService.join(player: Player, data: any)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local earnedValue = Instance.new("IntValue")
	earnedValue.Name = "Earned" -- lifetime earnings: never drops, so the ranking is fair (v0.4)
	earnedValue.Parent = leaderstats
	leaderstats.Parent = player
	states[player] = { data = data, earnedValue = earnedValue, unloggedIncome = 0 }
	EconomyService.payOffline(player, os.time() - data.lastSeen)
end

function EconomyService.leave(player: Player)
	local state = states[player]
	if state then
		flushIncome(player, state)
	end
	states[player] = nil
	quantumTold[player] = nil
end

return EconomyService
