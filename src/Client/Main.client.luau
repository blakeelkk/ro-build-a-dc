--!strict
-- Main (client): waits for the server's remotes, then starts the UI and the tutorial.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TutorialController = require(script.Parent.TutorialController)
local UIController = require(script.Parent.UIController)

local remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
UIController.start(remotes)
TutorialController.start(remotes)
