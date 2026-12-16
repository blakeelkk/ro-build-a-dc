--!strict
-- EconomyService: the one-second income tick, shop requests, offline earnings,
-- leaderstats, and the StateUpdate each player's UI is drawn from.
-- The rules themselves live in Inventory; this service checks argument types,
-- applies a change, then rebuilds the plot and sends fresh state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DataCenterConfig)
local Analytics = require(script.Parent.Parent.Analytics)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local Net = require(script.Parent.Parent.Net)
local PlotService = require(script.Parent.PlotService)
local TutorialService = require(script.Parent.TutorialService)

local EconomyService = {}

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

local function send(player: Player, message: string?)
	local state = states[player]
	local data = state.data
	local stats = statsFor(state)
	local efficiency = efficiencyOf(stats)
	local racks = {}
	for _, anchor in Inventory.rackAnchors(data) do
		local contents = data.placements[anchor]
		table.insert(racks, { anchor = anchor, id = contents.rack, turned = contents.turned == true, servers = contents.servers })
	end
	stateUpdate:FireClient(player, {
		cash = data.cash,
		income = stats.income * efficiency,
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
	local amount, seconds = Config.OfflineEarnings(secondsAway, stats.income, efficiencyOf(stats))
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

local function onShopRequest(player: Player, action: any, itemId: any, slot: any, index: any): (boolean, string?)
	local state = states[player]
	if not state then
		return false, "Still loading"
	end
	local data = state.data
	local ok, message
	if (action == "buy" or action == "sell") and type(itemId) == "string" then
		ok, message = (if action == "buy" then Inventory.buy else Inventory.sell)(data, itemId)
	elseif action == "place" and type(itemId) == "string" and type(slot) == "string" then
		ok, message = Inventory.placeServer(data, itemId, slot)
	elseif action == "unplace" and type(slot) == "string" and type(index) == "number" then
		ok, message = Inventory.unplaceServer(data, slot, index)
	else
		return refuse("bad", "Bad request")
	end
	if not ok then
		if message == "Not enough power" then
			TutorialService.trigger(player, "power")
		elseif message == "No free slot" and Config.ItemsById[itemId].category == "Rack" then
			TutorialService.trigger(player, "expand")
		end
		return refuse(action, message)
	end
	local item = Config.ItemsById[itemId]
	if action == "buy" then
		Analytics.sink(player, item.cost, data.cash, item.id)
		if item.category == "Rack" and not owns(data, "Server") then
			TutorialService.trigger(player, "buyServer")
		elseif item.category == "Server" and Config.ComputeStats(data.placements).powerUsed == 0 then -- only placed servers draw power
			TutorialService.trigger(player, "placeServer")
		end
	elseif action == "sell" then
		Analytics.source(player, item.cost * Config.SellRefund, data.cash, Enum.AnalyticsEconomyTransactionType.Shop, item.id)
	end
	EconomyService.changed(player)
	return true, message
end

function EconomyService.start()
	stateUpdate = Net.event("StateUpdate")
	Net.handle("ShopRequest", 10, onShopRequest)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(1)
			ticks += 1
			for player, state in states do
				local stats = statsFor(state)
				local income = stats.income * efficiencyOf(stats)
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
end

return EconomyService
