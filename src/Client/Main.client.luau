--!strict
-- Main (client): waits for the server's remotes, then starts the UI, the rack preview and the tutorial.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayCycleController = require(script.Parent.DayCycleController)
local PlacementController = require(script.Parent.PlacementController)
local SpeedPathController = require(script.Parent.SpeedPathController)
local TutorialController = require(script.Parent.TutorialController)
local UIController = require(script.Parent.UIController)

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
UIController.start(remotes)
PlacementController.start()
TutorialController.start(remotes)
DayCycleController.start()
SpeedPathController.start()
