--!strict
-- SettingsController: a small gear button in the top bar, just right of Roblox's chat button, that opens a
-- settings panel: a volume slider each for the animals' calls, the forest ambience and the sound effects. Dragging a slider
-- changes the volume at once (AudioController); letting go saves it to the server (SaveSettings), which keeps it
-- in the player's save for next time.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local AudioController = require(script.Parent.AudioController)
local UIKit = require(script.Parent:WaitForChild("UI"):WaitForChild("UIKit"))

local SettingsController = {}

local C = UIKit.Theme.Colour
local TAP = 44 -- minimum tap target height, in pixels

-- The sliders, in order: the setting's key (Config.SettingAttributes) and its label.
local SLIDERS = {
	{ key = "animals", label = "Animal noises" },
	{ key = "ambience", label = "Ambience" },
	{ key = "effects", label = "Sound effects" },
}

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function corner(parent: Instance, radius: UDim?)
	make("UICorner", { CornerRadius = radius or UDim.new(0, 8) }, parent)
end

local saveRemote: RemoteFunction?

local function save()
	local remote = saveRemote
	if not remote then
		return
	end
	task.spawn(function()
		pcall(remote.InvokeServer, remote, AudioController.getVolume("animals"), AudioController.getVolume("ambience"), AudioController.getVolume("effects"))
	end)
end

-- One labelled slider row: a track you press or drag along, its fill, a knob and the percentage. Its own slider,
-- not UIKit.slider: it saves only on release and follows the volume the saved setting sets on join.
local function slider(parent: Instance, order: number, key: string, text: string)
	local row = make("Frame", { Size = UDim2.new(1, -8, 0, 78), BackgroundColor3 = C.NavyRow, LayoutOrder = order }, parent)
	corner(row, UDim.new(0, 6))
	make("UIStroke", { Color = C.Line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, row)
	local title = UIKit.text(text, "Body", UDim2.new(1, -70, 0, 24), row)
	title.Position, title.TextXAlignment = UDim2.fromOffset(12, 6), Enum.TextXAlignment.Left
	local percent = UIKit.text("", "Body", UDim2.new(0, 56, 0, 24), row, C.Muted)
	percent.Position, percent.TextXAlignment = UDim2.new(1, -66, 0, 6), Enum.TextXAlignment.Right
	-- the hit area is the full tap height; the visible track is a thin bar in its middle
	local hit = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 0, TAP),
		Position = UDim2.fromOffset(12, 30),
	}, row)
	local track = make("Frame", {
		Size = UDim2.new(1, 0, 0, 12),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = C.NavyDeep,
	}, hit)
	corner(track, UDim.new(0, 4))
	local fill = make("Frame", { BackgroundColor3 = C.Blue, Size = UDim2.fromScale(0, 1) }, track)
	corner(fill, UDim.new(0, 4))
	local knob = make("Frame", {
		Size = UDim2.fromOffset(16, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = C.White,
	}, track)
	corner(knob, UDim.new(0, 4))

	local function show(value: number)
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.fromScale(value, 0.5)
		percent.Text = `{math.round(value * 100)}%`
	end
	local function setFromX(x: number)
		local value = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		value = math.round(value * 100) / 100
		AudioController.setVolume(key, value)
		show(value)
	end

	local dragging: InputObject? = nil
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local mouse = input.UserInputType == Enum.UserInputType.MouseMovement and dragging.UserInputType == Enum.UserInputType.MouseButton1
		if mouse or input == dragging then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			save()
		end
	end)
	-- keep it in step with the volume, which the saved setting sets on join
	local soundGroup = AudioController.groups[key]
	soundGroup:GetPropertyChangedSignal("Volume"):Connect(function()
		if not dragging then
			show(soundGroup.Volume)
		end
	end)
	show(soundGroup.Volume)
end

function SettingsController.start(remotes: Folder)
	saveRemote = remotes:WaitForChild("SaveSettings", 30) :: RemoteFunction?
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- The gear, in the top bar's free space to the right of Roblox's own buttons (chat is the last of them).
	local bar = make("ScreenGui", {
		Name = "SettingsButton",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets,
		DisplayOrder = 10,
	}, playerGui)
	-- The panel: a Steel popup with a slider row each, opened and closed by the gear (and its own X).
	local gui = make("ScreenGui", { Name = "Settings", ResetOnSpawn = false, DisplayOrder = 10 }, playerGui)
	UIKit.scaled(gui)
	local panel, list = UIKit.popup("Settings", "settings", "Steel", gui)
	-- 330 tall, or less on a short screen (its list scrolls)
	panel.Name, panel.Size = "Panel", UDim2.new(0, 360, 0.95, 0);
	(panel:FindFirstChildWhichIsA("UISizeConstraint") :: UISizeConstraint).MaxSize = Vector2.new(360, 330)
	local close = panel:FindFirstChild("Close") :: GuiObject
	close.Visible = true -- a popup hides its X; this one closes like a panel
	for index, entry in SLIDERS do
		slider(list, index, entry.key, entry.label)
	end

	-- the gear: a slanted dark square with the settings icon (Roblox's own top bar buttons are 44 px)
	local gear = UIKit.button("", "NavyDeep", UDim2.fromOffset(TAP, TAP), bar, function()
		if panel.Visible then
			UIKit.close(panel)
		else
			UIKit.open(panel)
		end
	end, "settings")
	gear.Name, gear.AnchorPoint, gear.Position = "Gear", Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
end

return SettingsController
