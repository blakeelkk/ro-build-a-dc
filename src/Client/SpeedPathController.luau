--!strict
-- SpeedPathController: running along a dirt speed path (MapService's terrain, Enum.Material.Ground)
-- multiplies the character's walk speed by Config.PathSpeedMultiplier. Only along the path (the X axis):
-- stepping off it, or crossing it, is normal speed. The client owns its character's movement, so this
-- is set here; a sped-up exploiter gains nothing the server trusts (all actions are range-checked there).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))

local SpeedPathController = {}

local ALONG = 0.7 -- how much of the movement must be along the path (cos of about 45 degrees)

function SpeedPathController.start()
	local baseSpeed = game:GetService("StarterPlayer").CharacterWalkSpeed
	RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local direction = humanoid.MoveDirection
		local onPath = humanoid.FloorMaterial == Enum.Material.Ground and math.abs(direction.X) > ALONG
		humanoid.WalkSpeed = if onPath then baseSpeed * Config.PathSpeedMultiplier else baseSpeed
	end)
end

return SpeedPathController
