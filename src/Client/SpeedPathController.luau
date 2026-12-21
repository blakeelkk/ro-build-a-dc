--!strict
-- SpeedPathController: running the way of a speed lane (the dirt paths and the bridges, one way round a loop
-- marked by arrows: Config.LaneDirection) multiplies the character's walk speed by Config.PathSpeedMultiplier.
-- Going against the arrows, crossing a lane or stepping off it is normal speed. The client owns its character's movement, so this
-- is set here; a sped-up exploiter gains nothing the server trusts (all actions are range-checked there).
-- It also moves the lanes' arrows (MapService's LaneArrow models): each slides forward to where the next one was
-- and starts again, all in step, so the lane looks like a moving conveyor. Only arrows streamed in are moved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))

local SpeedPathController = {}

local ALONG = 0.7 -- how much of the movement must be the lane's way (cos of about 45 degrees)
local ARROW_SPEED = 10 -- studs a second the arrows glide

type Arrow = { pivot: CFrame, parts: { BasePart }, rest: { CFrame }, spacing: number } -- where it rests, kept apart from where it's drawn
local arrows: { [Model]: Arrow } = {}

local function track(model: Instance)
	if not model:IsA("Model") or model.Name ~= "LaneArrow" or arrows[model] then
		return
	end
	local pivot = model:GetPivot()
	local arrow: Arrow = { pivot = pivot, parts = {}, rest = {}, spacing = model:GetAttribute("Spacing") :: number? or 7 }
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(arrow.parts, part)
			table.insert(arrow.rest, pivot:ToObjectSpace(part.CFrame))
		end
	end
	arrows[model] = arrow
end

local function moveArrows()
	local map = Workspace:WaitForChild("Map", 60)
	if not map then
		return
	end
	for _, model in map:GetDescendants() do
		track(model)
	end
	map.DescendantAdded:Connect(track)
	map.DescendantRemoving:Connect(function(model)
		arrows[model :: Model] = nil
	end)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local parts, cframes = {}, {}
		for _, arrow in arrows do
			local moved = arrow.pivot * CFrame.new(0, 0, -((now * ARROW_SPEED) % arrow.spacing)) -- forward is -Z
			for i, part in arrow.parts do
				table.insert(parts, part)
				table.insert(cframes, moved * arrow.rest[i])
			end
		end
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

function SpeedPathController.start()
	local baseSpeed = game:GetService("StarterPlayer").CharacterWalkSpeed
	RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lane = root and Config.LaneDirection(root.Position, humanoid.FloorMaterial)
		local withLane = lane ~= nil and humanoid.MoveDirection:Dot(lane) > ALONG
		humanoid.WalkSpeed = if withLane then baseSpeed * Config.PathSpeedMultiplier else baseSpeed
	end)
	task.spawn(moveArrows)
end

return SpeedPathController
