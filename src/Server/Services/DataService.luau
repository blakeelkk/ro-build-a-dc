--!strict
-- DataService: loads and saves each player's data through ProfileStore.
-- ProfileStore handles locking, autosave and saving on shutdown; nothing here repeats that.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Building = require(ReplicatedStorage.Building)
local Config = require(ReplicatedStorage.DataCenterConfig)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local Migrations = require(script.Parent.Migrations)

export type SaveData = {
	version: number,
	cash: number,
	lifetimeEarned: number,
	lastSeen: number, -- os.time() when last seen; 0 = never loaded before (a new player)
	items: { [string]: number },
	placements: { [string]: Config.Placement },
	clearedTiles: { [string]: boolean }, -- "x,y" -> true; each cleared tile holds one rack (v0.3)
	wood: number, -- held, not yet sold (v0.3)
	tool: string, -- best axe owned (v0.3)
	tutorialDone: { [string]: boolean }, -- steps shown, plus skipped = true (v0.4)
	settings: { animals: number, ambience: number, effects: number }, -- sound volumes, 0 to 1 (Reconcile gives older saves these)
	-- v0.5: the floor tier (plot-wide) and each storey's floors, walls, edge pieces and roofs; only storey "0" is used yet
	building: { tier: string, storeys: { [string]: Building.Storey } },
}

local function startingTiles(): { [string]: boolean }
	local tiles = {}
	for _, key in Config.StartingTiles do
		tiles[key] = true
	end
	return tiles
end

local function newSave(): SaveData
	return {
		version = Config.SaveVersion,
		cash = 0,
		lifetimeEarned = 0,
		lastSeen = 0,
		items = {},
		placements = {},
		clearedTiles = startingTiles(), -- Reconcile also gives these to saves from before v0.3
		wood = 0,
		tool = Config.StartingTool,
		tutorialDone = {},
		settings = { animals = 1, ambience = 1, effects = 1 },
		building = { tier = "wood", storeys = { ["0"] = { floors = {}, walls = {}, edges = {}, roofs = {} } } },
	}
end

local IS_STUDIO = RunService:IsStudio()
local store = ProfileStore.New(Config.DataStoreName .. (if IS_STUDIO then "_Studio" else ""), newSave())

type Session = { data: SaveData, profile: any? }
local sessions: { [Player]: Session } = {}
local warnedMock = false

local DataService = {}

-- Runs each upgrade step newer than the save's version, in order.
function DataService.upgrade(data: any, steps: { Migrations.Step })
	for _, step in steps do
		if step.to > data.version then
			step.run(data)
			data.version = step.to
			Log.warn("Data", "upgrade step run", { to = step.to })
		end
	end
end

-- Adds any key the template has and the save lacks, like ProfileStore's Reconcile. For fixtures.
local function fillMissing(target: any, template: any)
	for key, value in template do
		if target[key] == nil then
			target[key] = if type(value) == "table" then table.clone(value) else value
		elseif type(value) == "table" and type(target[key]) == "table" and next(value) ~= nil then
			fillMissing(target[key], value)
		end
	end
end

-- Replaces a save's contents with a copy of a stored example save, then runs the same
-- upgrade, Reconcile and repair steps a real load does. Returns the repair fixes.
-- Used by the self-checks and /loadsave (v0.4).
function DataService.loadFixture(data: any, fixture: any): { string }
	local HttpService = game:GetService("HttpService")
	local copy = HttpService:JSONDecode(HttpService:JSONEncode(fixture)) -- deep copy: never change the fixture
	table.clear(data)
	for key, value in copy do
		data[key] = value
	end
	DataService.upgrade(data, Migrations)
	fillMissing(data, newSave())
	return Inventory.repair(data)
end

-- Loads the player's save. Returns nil if they were kicked or left while it loaded.
-- Order: lock, version check, upgrades, Reconcile, new-player setup, repair (review C6, C7, C9).
function DataService.load(player: Player): SaveData?
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	} :: any)

	if profile == nil then
		if player.Parent ~= Players then
			return nil -- left while loading
		end
		if IS_STUDIO then
			Log.warn("Data", "load failed; playing with unsaved data", { user = player.UserId })
			local data = newSave()
			Inventory.setupNewPlayer(data)
			sessions[player] = { data = data }
			return data
		end
		Log.warn("Data", "load failed", { user = player.UserId })
		player:Kick("Couldn't load your data, please rejoin.")
		return nil
	end

	if ProfileStore.DataStoreState ~= "Access" and not warnedMock then
		warnedMock = true
		Log.warn("Data", "DataStores unavailable: using ProfileStore's mock store, nothing will be saved", {
			state = ProfileStore.DataStoreState,
		})
	end

	local data = profile.Data :: SaveData

	-- Written by newer code: end the session without changing the save, so it goes back untouched.
	if data.version > Config.SaveVersion then
		Log.warn("Data", "save is newer than this server", { user = player.UserId, version = data.version })
		profile:EndSession()
		player:Kick("The game is updating, please rejoin.")
		return nil
	end

	DataService.upgrade(data, Migrations)
	profile:Reconcile()
	profile:AddUserId(player.UserId)

	if data.lastSeen == 0 then
		Inventory.setupNewPlayer(data)
		-- Marks the player as set up, so a crash before they leave can't give the starting items twice.
		data.lastSeen = os.time()
	end
	for _, fix in Inventory.repair(data) do
		Log.warn("Data", "repair", { user = player.UserId, fix = fix })
	end

	profile.OnSessionEnd:Connect(function()
		-- Still listed means we didn't end it ourselves: another server took the save.
		if sessions[player] then
			sessions[player] = nil
			Log.warn("Data", "session taken by another server", { user = player.UserId })
			player:Kick("Your data was opened on another server.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession() -- left while loading
		return nil
	end
	sessions[player] = { data = data, profile = profile }
	return data
end

function DataService.get(player: Player): SaveData?
	local session = sessions[player]
	return if session then session.data else nil
end

-- Saves and unlocks the player's data. Safe for a player whose load never finished.
function DataService.release(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	session.data.lastSeen = os.time()
	if session.profile then
		session.profile:EndSession()
	end
end

return DataService
