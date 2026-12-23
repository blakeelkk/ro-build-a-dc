--!strict
-- Main (client): waits for the server's remotes, then starts the UI, the rack and building previews, the tutorial, the world's
-- life and sound, and the settings menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioController = require(script.Parent.AudioController)
local BuildController = require(script.Parent.BuildController)
local ToolHoldController = require(script.Parent.ToolHoldController)
local DayCycleController = require(script.Parent.DayCycleController)
local HeatController = require(script.Parent.HeatController)
local PlacementController = require(script.Parent.PlacementController)
local RichGuyController = require(script.Parent.RichGuyController)
local SettingsController = require(script.Parent.SettingsController)
local SkylineController = require(script.Parent.SkylineController)
local SpeedPathController = require(script.Parent.SpeedPathController)
local WildlifeController = require(script.Parent.WildlifeController)
local TutorialController = require(script.Parent.TutorialController)
local UIController = require(script.Parent.UIController)

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
UIController.start(remotes)
PlacementController.start()
BuildController.start(remotes) -- floors, walls and roofs (v0.5), and the tier-up banner
TutorialController.start(remotes)
DayCycleController.start()
SpeedPathController.start()
HeatController.start() -- overheating racks pulse red, then burn
SkylineController.start() -- the data centre above the falls: halos, pulses of light, mast lights
RichGuyController.start(remotes) -- tips his hat at players' milestones, and tells everyone
WildlifeController.start()
ToolHoldController.start() -- tools in hand: the axes on the shoulder and their swing, the chainsaw at the hip
AudioController.start() -- volume groups from the saved settings, and the forest ambience
SettingsController.start(remotes) -- the gear by the chat button
