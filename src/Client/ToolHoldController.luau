--!strict
-- ToolHoldController: how a held tool looks, on each client, for every player. The server welds a tool with a Hold
-- attribute to the root in its rest pose (ToolHold, Config.ToolHolds) and sets what it's doing; here, for each one:
-- - the right hand reaches its RightHandGrip attachment and the left hand its LeftHandGrip, if it has one (IKControls,
--   made locally);
-- - Shoulder (the axes): the axe rests over the shoulder, and each time its Swings attribute goes up it swings back,
--   over and down to the left hip, and home (Config.ToolHolds.Shoulder.swing);
-- - TwoHanded (the chainsaw): the saw eases out in front and judders while its Cutting attribute is on, with a looped
--   saw sound (SoundService.Effects).
-- Nothing here changes the game: chopping is all on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))
local AudioController = require(script.Parent.AudioController)

local ToolHoldController = {}

local SAW_SOUND = "rbxassetid://115269891686710" -- "ChainsawLoop", a free Creator Store loop
local EASE = 8 -- how fast the saw moves between the hip and cutting poses (fraction per second, roughly)
local SHAKE = 0.03 -- studs the saw judders while cutting

type Held = {
	tool: Tool,
	weld: Weld,
	hold: string,
	iks: { IKControl },
	sound: Sound?,
	blend: number, -- the saw: 0 at the hip, 1 cutting
	swings: number, -- the axe: the last Swings value played
	swingTime: number?, -- the axe: seconds into the current swing
	swingFrom: CFrame?, -- the axe: where the current swing began
}
local held: { [Model]: Held } = {}

local function reach(humanoid: Humanoid, side: string, target: Attachment): IKControl?
	local character = humanoid.Parent :: Model
	local upper = character:FindFirstChild(side .. "UpperArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if not upper or not hand then
		return nil -- an R6 body: the tool still sits in its pose
	end
	local ik = Instance.new("IKControl")
	ik.Name = "ToolHold" .. side
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot = upper
	ik.EndEffector = hand
	ik.Target = target
	ik.Parent = humanoid
	return ik
end

local function release(character: Model)
	local entry = held[character]
	if entry then
		for _, ik in entry.iks do
			ik:Destroy()
		end
		if entry.sound then
			entry.sound:Destroy()
		end
		held[character] = nil
	end
end

local function grab(character: Model, tool: Tool, weld: Weld, hold: string): Held?
	local handle = tool:FindFirstChild("Handle")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not handle or not humanoid then
		return nil
	end
	local sound: Sound? = nil
	if hold == "TwoHanded" then
		local made = Instance.new("Sound")
		made.Name = "SawSound"
		made.SoundId = SAW_SOUND
		made.Looped = true
		made.Volume = 0.12 -- the loop is about 4x louder than a chop at the same volume: this levels it with the hits
		made.RollOffMaxDistance = 80
		made.SoundGroup = AudioController.groups.effects -- the settings menu's Sound effects volume
		made.Parent = handle
		sound = made
	end
	local iks = {}
	for side, name in { Right = "RightHandGrip", Left = "LeftHandGrip" } do
		local target = handle:FindFirstChild(name)
		local ik = if target and target:IsA("Attachment") then reach(humanoid, side, target) else nil
		if ik then
			table.insert(iks, ik)
		end
	end
	local swings = tool:GetAttribute("Swings")
	return {
		tool = tool,
		weld = weld,
		hold = hold,
		iks = iks,
		sound = sound,
		blend = 0,
		swings = if typeof(swings) == "number" then swings else 0, -- no swing on equip
	}
end

local function stepSaw(entry: Held, dt: number)
	local poses = Config.ToolHolds.TwoHanded
	local cutting = entry.tool:GetAttribute("Cutting") == true
	entry.blend += ((if cutting then 1 else 0) - entry.blend) * math.min(1, dt * EASE)
	local pose = poses.rest:Lerp(poses.active, entry.blend)
	if cutting then
		pose = CFrame.new((math.random() - 0.5) * SHAKE, (math.random() - 0.5) * SHAKE, 0) * pose
	end
	entry.weld.C0 = pose
	local sound = entry.sound
	if sound and cutting ~= sound.IsPlaying then
		if cutting then
			sound:Play()
		else
			sound:Stop()
		end
	end
end

-- Where an axe is `t` seconds into a swing that began at `from` (rest, or wherever the last swing had got to):
-- through the swing keys (Config.ToolHolds.Shoulder) then home to rest; nil once it's home.
local function swingPose(from: CFrame, t: number): CFrame?
	local hold = Config.ToolHolds.Shoulder
	local last, lastAt = from, 0
	for _, key in hold.swing do
		if t < key.at then
			local x = (t - lastAt) / (key.at - lastAt)
			x = if key.ease == "in" then x * x else x * x * (3 - 2 * x) -- the down strokes speed up into the hit
			return last:Lerp(key.pose, x)
		end
		last, lastAt = key.pose, key.at
	end
	if t < lastAt + hold.back then
		local x = (t - lastAt) / hold.back
		return last:Lerp(hold.rest, x * x * (3 - 2 * x))
	end
	return nil
end

local function stepAxe(entry: Held, dt: number)
	local swings = entry.tool:GetAttribute("Swings")
	if typeof(swings) == "number" and swings > entry.swings then
		entry.swings = swings
		entry.swingTime = 0
		entry.swingFrom = entry.weld.C0
	end
	local t = entry.swingTime
	local pose = if t then swingPose(entry.swingFrom or Config.ToolHolds.Shoulder.rest, t + dt) else nil
	entry.swingTime = if pose and t then t + dt else nil
	entry.weld.C0 = pose or Config.ToolHolds.Shoulder.rest
end

local function step(dt: number)
	local seen = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		local hold = tool and tool:GetAttribute("Hold")
		local handle = tool and tool:FindFirstChild("Handle")
		local weld = handle and handle:FindFirstChild("ToolHold")
		if not character or not tool or typeof(hold) ~= "string" or not weld or not weld:IsA("Weld") then
			continue
		end
		local entry = held[character]
		if entry and entry.tool ~= tool then
			release(character)
			entry = nil
		end
		entry = entry or grab(character, tool, weld, hold)
		if not entry then
			continue
		end
		held[character] = entry
		seen[character] = true
		if entry.hold == "TwoHanded" then
			stepSaw(entry, dt)
		else
			stepAxe(entry, dt)
		end
	end
	for character in held do
		if not seen[character] then
			release(character)
		end
	end
end

function ToolHoldController.start()
	RunService.Heartbeat:Connect(step)
end

return ToolHoldController
