--!strict
-- DebugService: chat commands for testing. Studio only through v0.4 (review C21):
-- in a live server they would write into real saves. Every use is logged.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local Inventory = require(script.Parent.Parent.Inventory)
local Log = require(script.Parent.Parent.Log)
local EconomyService = require(script.Parent.EconomyService)

local DebugService = {}

local COMMANDS: { [string]: (Player, any, number?) -> () } = {
	-- /givecash n
	givecash = function(player, data, amount)
		data.cash += amount or 0
		EconomyService.changed(player)
	end,
	-- /resetplot: back to a new player's save
	resetplot = function(player, data)
		data.items, data.placements, data.clearedTiles, data.wood, data.tool = {}, {}, {}, 0, Config.StartingTool
		Inventory.setupNewPlayer(data)
		Inventory.repair(data) -- reopens the starting tiles
		EconomyService.changed(player)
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
			local number = tonumber(string.match(text, "^%S+%s+(%S+)"))
			if number and (number ~= number or math.abs(number) == math.huge) then
				return -- NaN or infinity would poison the save
			end
			Log.info("Debug", text, { user = player.UserId })
			run(player, data, number)
		end)
	end
end

return DebugService
