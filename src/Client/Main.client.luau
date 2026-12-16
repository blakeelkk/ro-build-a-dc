--!strict
-- Main (client): waits for the server's remotes, then starts the UI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIController = require(script.Parent.UIController)

UIController.start(ReplicatedStorage:WaitForChild("Remotes") :: Folder)
