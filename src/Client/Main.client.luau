--!strict
-- Main (client): waits for the server's remotes, then starts the UI, the rack preview, the tutorial, the world's
-- life and sound, and the settings menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AudioController = require(script.Parent.AudioController)
local ToolHoldController = require(script.Parent.ToolHoldController)
local DayCycleController = require(script.Parent.DayCycleController)
local PlacementController = require(script.Parent.PlacementController)
local SettingsController = require(script.Parent.SettingsController)
local SpeedPathController = require(script.Parent.SpeedPathController)
local WildlifeController = require(script.Parent.WildlifeController)
local TutorialController = require(script.Parent.TutorialController)
local UIController = require(script.Parent.UIController)

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
UIController.start(remotes)
PlacementController.start()
TutorialController.start(remotes)
DayCycleController.start()
SpeedPathController.start()
WildlifeController.start()
ToolHoldController.start() -- tools in hand: the axes on the shoulder and their swing, the chainsaw at the hip
AudioController.start() -- volume groups from the saved settings, and the forest ambience
SettingsController.start(remotes) -- the gear by the chat button
