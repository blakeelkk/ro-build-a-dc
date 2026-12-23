--!strict
-- Main: boots the server in order (logging, remotes, Studio self-checks, plots),
-- then handles players joining and leaving. Services never require Main or each
-- other upward; Main passes the save to each service that needs it (review C16).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Log = require(script.Parent.Log)
local Net = require(script.Parent.Net)
local DataService = require(script.Parent.Services.DataService)
local MapService = require(script.Parent.Services.MapService)
local HubService = require(script.Parent.Services.HubService)
local WildlifeService = require(script.Parent.Services.WildlifeService)
local PlotService = require(script.Parent.Services.PlotService)
local EconomyService = require(script.Parent.Services.EconomyService)
local ForestService = require(script.Parent.Services.ForestService)
local TutorialService = require(script.Parent.Services.TutorialService)
local SettingsService = require(script.Parent.Services.SettingsService)
local DebugService = require(script.Parent.Services.DebugService)
local LightingService = require(script.Parent.Services.LightingService)

Log.start()
Net.setup()
if RunService:IsStudio() then
	require(script.Parent.SelfChecks).run()
end
MapService.build() -- terrain, river, bridges and paths; the plots sit on it
WildlifeService.populate() -- animals on the hills and in the trees (they wander on each client)
PlotService.init()
LightingService.apply()
TutorialService.start()
SettingsService.start()
EconomyService.start()
ForestService.start()
HubService.start() -- the top earner's statue in the town square
DebugService.start() -- Studio only

local function onPlayerAdded(player: Player)
	-- Claim a plot first, so a full server kicks before loading any data (review C7).
	if not PlotService.claim(player) then
		return
	end
	local data = DataService.load(player)
	if not data then
		PlotService.release(player) -- kicked, or left while loading
		return
	end
	EconomyService.join(player, data) -- offline earnings, leaderstats
	PlotService.join(player, data)
	ForestService.join(player, data) -- trees, wood stand and axe (v0.3)
	TutorialService.join(player, data) -- first step once the device has loaded (v0.4)
	SettingsService.join(player, data) -- sound volumes, for the settings menu
	Log.info("Main", "player joined", { user = player.UserId })
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	TutorialService.leave(player)
	SettingsService.leave(player)
	ForestService.leave(player)
	EconomyService.leave(player)
	PlotService.release(player)
	DataService.release(player)
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
