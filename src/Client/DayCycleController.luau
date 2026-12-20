--!strict
-- DayCycleController: moves the sun through the day. The time comes from the server's clock
-- (Config.ClockTimeAt), so every player sees the same sun; it is set every frame here, on the
-- client, so the sun glides instead of stepping and nothing is sent over the network.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DataCenterConfig)

local DayCycleController = {}

function DayCycleController.start()
	RunService.RenderStepped:Connect(function()
		Lighting.ClockTime = Config.ClockTimeAt(Workspace:GetServerTimeNow())
	end)
end

return DayCycleController
