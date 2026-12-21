--!strict
-- SettingsController: a small gear button in the top bar, just right of Roblox's chat button, that opens a
-- settings panel: a volume slider each for the animals' calls, the forest ambience and the sound effects. Dragging a slider
-- changes the volume at once (AudioController); letting go saves it to the server (SaveSettings), which keeps it
-- in the player's save for next time.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local AudioController = require(script.Parent.AudioController)

local SettingsController = {}

local WHITE = Color3.new(1, 1, 1)
local MUTED = Color3.fromRGB(170, 175, 190)
local PANEL = Color3.fromRGB(24, 27, 36)
local ROW = Color3.fromRGB(38, 42, 55)
local BLUE = Color3.fromRGB(60, 120, 220)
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

-- One labelled slider row: a track you press or drag along, its fill, a knob and the percentage.
local function slider(parent: Instance, order: number, key: string, text: string)
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = ROW, LayoutOrder = order }, parent)
	corner(row)
	make("TextLabel", {
		Text = text,
		Size = UDim2.new(1, -70, 0, 24),
		Position = UDim2.fromOffset(12, 6),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local percent = make("TextLabel", {
		Size = UDim2.new(0, 56, 0, 24),
		Position = UDim2.new(1, -66, 0, 6),
		BackgroundTransparency = 1,
		TextColor3 = MUTED,
		Font = Enum.Font.Gotham,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	-- the hit area is the full tap height; the visible track is a thin bar in its middle
	local hit = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 0, 28),
		Position = UDim2.fromOffset(12, 32),
	}, row)
	local track = make("Frame", {
		Size = UDim2.new(1, 0, 0, 6),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Color3.fromRGB(70, 76, 95),
	}, hit)
	corner(track, UDim.new(1, 0))
	local fill = make("Frame", { BackgroundColor3 = BLUE, Size = UDim2.fromScale(0, 1) }, track)
	corner(fill, UDim.new(1, 0))
	local knob = make("Frame", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = WHITE,
	}, track)
	corner(knob, UDim.new(1, 0))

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
	local gear = make("TextButton", {
		Name = "Gear",
		Text = "⚙",
		Size = UDim2.fromOffset(TAP, TAP), -- Roblox's own top bar buttons are 44 px circles, centred in the bar
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.3,
		TextColor3 = WHITE,
		Font = Enum.Font.BuilderSansBold,
		TextScaled = true,
		AutoButtonColor = true,
	}, bar)
	corner(gear, UDim.new(1, 0))
	make("UIPadding", {
		PaddingTop = UDim.new(0.18, 0),
		PaddingBottom = UDim.new(0.18, 0),
		PaddingLeft = UDim.new(0.18, 0),
		PaddingRight = UDim.new(0.18, 0),
	}, gear)

	-- The panel, just under the top bar on the left.
	local gui = make("ScreenGui", { Name = "Settings", ResetOnSpawn = false, DisplayOrder = 10, Enabled = false }, playerGui)
	local panel = make("Frame", {
		Name = "Panel",
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(12, 8),
		BackgroundColor3 = PANEL,
	}, gui)
	corner(panel, UDim.new(0, 10))
	make("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, panel)
	local header = make("Frame", { Size = UDim2.new(1, 0, 0, TAP), BackgroundTransparency = 1, LayoutOrder = 0 }, panel)
	make("TextLabel", {
		Text = "Settings",
		Size = UDim2.new(1, -TAP, 1, 0),
		BackgroundTransparency = 1,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, header)
	local close = make("TextButton", {
		Text = "X",
		Size = UDim2.fromOffset(TAP, TAP),
		Position = UDim2.new(1, -TAP, 0, 0),
		BackgroundColor3 = ROW,
		TextColor3 = WHITE,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
	}, header)
	corner(close)
	for index, entry in SLIDERS do
		slider(panel, index, entry.key, entry.label)
	end

	gear.Activated:Connect(function()
		gui.Enabled = not gui.Enabled
	end)
	close.Activated:Connect(function()
		gui.Enabled = false
	end)
end

return SettingsController
