--!strict
-- DebugService: chat commands for testing. Studio only through v0.4 (review C21):
-- in a live server they would write into real saves. Every use is logged.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local ForestService = require(script.Parent.ForestService)
local PlotService = require(script.Parent.PlotService)
local TutorialService = require(script.Parent.TutorialService)

local DebugService = {}

local COMMANDS: { [string]: (Player, any, number?, string?) -> () } = {
	-- /givecash n
	givecash = function(player, data, amount)
		data.cash += amount or 0
		EconomyService.changed(player)
	end,
	-- /resetplot: back to a new player's save
	resetplot = function(player, data)
		data.items, data.placements, data.clearedTiles, data.wood, data.tool = {}, {}, {}, 0, Config.StartingTool
		data.tutorialDone = {}
		data.building = { tier = "wood", storeys = { ["0"] = { floors = {}, walls = {}, edges = {}, roofs = {} } } }
		Inventory.setupNewPlayer(data)
		Inventory.repair(data) -- reopens the starting tiles
		EconomyService.changed(player)
		TutorialService.trigger(player, "chop") -- the tutorial starts again
	end,
	-- /loadsave name: replaces the save with an example from Server/Fixtures, e.g. /loadsave save_v1
	loadsave = function(player, data, _number, name)
		local module = name and script.Parent.Parent.Fixtures:FindFirstChild(name)
		if not module or not module:IsA("ModuleScript") then
			return
		end
		for _, fix in DataService.loadFixture(data, require(module) :: any) do
			Log.warn("Debug", "loadsave repair", { fix = fix })
		end
		EconomyService.changed(player)
	end,
	-- /plot n: moves you to free plot n (1-4 north bank, 5-8 south bank, turned half round), with your base
	plot = function(player, data, index)
		local model = PlotService.plotOf(player)
		if not index or index % 1 ~= 0 or index < 1 or index > Config.MaxPlots or not model or model.Name == `Plot{index}` then
			return
		end
		ForestService.leave(player)
		PlotService.release(player)
		if not PlotService.claim(player, index) then
			PlotService.claim(player) -- taken: back to the first free one
		end
		PlotService.join(player, data)
		ForestService.join(player, data)
	end,
	-- /milestone: the rich guy tips his hat, as for a real one
	milestone = function(player)
		EconomyService.announce(player, "a test milestone")
	end,
	-- /skiptutorial
	skiptutorial = function(player)
		TutorialService.skip(player)
	end,
	-- /away hours: pays offline earnings as if away that long, and shows the popup.
	-- Stands in for /loadsave until save fixtures exist (v0.4).
	away = function(player, _data, hours)
		EconomyService.payOffline(player, (hours or 0) * 3600)
	end,
}

function DebugService.start()
	if not RunService:IsStudio() then
		return
	end
	for name, run in COMMANDS do
		local command = Instance.new("TextChatCommand")
		command.Name = `Debug_{name}`
		command.PrimaryAlias = `/{name}`
		command.Parent = TextChatService
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			local data = player and EconomyService.dataFor(player)
			if not player or not data then
				return
			end
			local word = string.match(text, "^%S+%s+(%S+)")
			local number = tonumber(word)
			if number and (number ~= number or math.abs(number) == math.huge) then
				return -- NaN or infinity would poison the save
			end
			Log.info("Debug", text, { user = player.UserId })
			run(player, data, number, word)
		end)
	end
end

return DebugService
