--!strict
-- RichGuyController: when a player reaches a milestone (EconomyService's Milestone event), the rich guy above the
-- falls tips his hat, and everyone is told, in a toast and in the chat. He's anchored scenery (LandmarkService), so
-- each player's machine moves his arm and hat; without him the message still comes.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local UIKit = require(script.Parent.UI.UIKit)

local RAISE_SECONDS, HOLD_SECONDS = 1, 1.6
local OWN_DELAY = 4.5 -- the player's own news waits for their tier-up banner (4 s) or purchase toast to clear

local RichGuyController = {}

local tipping = false

-- His free arm swings out and up to the brim, lifts the hat, holds, and comes back. Skipped if he's mid-tip.
local function tipHat()
	local map = workspace:FindFirstChild("Map")
	local model = map and map:FindFirstChild("RichGuy")
	local torso, arm = model and model:FindFirstChild("Torso"), model and model:FindFirstChild("Left Arm")
	local accessory = model and model:FindFirstChildOfClass("Accessory")
	local hat = accessory and accessory:FindFirstChild("Handle")
	if tipping or not (torso and arm and hat) then
		return -- streamed out, or his outfit never loaded
	end
	tipping = true
	local body, sleeve, brim = torso :: BasePart, arm :: BasePart, hat :: BasePart
	local scale = (model :: Model):GetScale()
	local armHome, hatHome = sleeve.CFrame, brim.CFrame
	local shoulder = body.CFrame * CFrame.new(-1.5 * scale, 0.5 * scale, 0)
	local fromShoulder = shoulder:ToObjectSpace(armHome)

	-- 0 to 1: the arm is up by 0.7, then the hat lifts with it
	local function pose(t: number)
		local reach = math.clamp(t / 0.7, 0, 1)
		reach = reach * reach * (3 - 2 * reach)
		local lift = math.clamp((t - 0.7) / 0.3, 0, 1)
		local up = Vector3.new(0, 0.45 * lift * scale, 0)
		sleeve.CFrame = (shoulder + up) * CFrame.Angles(math.rad(12) * reach, 0, math.rad(-203) * reach) * fromShoulder
		brim.CFrame = CFrame.new(hatHome.Position + up) * CFrame.fromAxisAngle(body.CFrame.RightVector, math.rad(-20) * lift) * hatHome.Rotation
	end
	local start = os.clock()
	while true do
		local t = os.clock() - start
		if t >= 2 * RAISE_SECONDS + HOLD_SECONDS then
			break
		end
		pose(math.min(t / RAISE_SECONDS, 1, (2 * RAISE_SECONDS + HOLD_SECONDS - t) / RAISE_SECONDS))
		RunService.RenderStepped:Wait()
	end
	sleeve.CFrame, brim.CFrame = armHome, hatHome
	tipping = false
end

function RichGuyController.start(remotes: Folder)
	local milestone = remotes:WaitForChild("Milestone") :: RemoteEvent
	milestone.OnClientEvent:Connect(function(userId: number, name: string, feat: string)
		if userId == Players.LocalPlayer.UserId then
			task.wait(OWN_DELAY)
		end
		local text = `Mr. Bling tips his hat to {name}: {feat}!`
		UIKit.toast(text, "success")
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(text)
		end
		tipHat()
	end)
end

return RichGuyController
