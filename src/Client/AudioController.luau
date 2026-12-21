--!strict
-- AudioController: the game's three volume groups and the forest's ambience, on each client.
-- - Groups: SoundService.Animals (every animal's call, from WildlifeController), SoundService.Ambience and
--   SoundService.Effects (the chainsaw, from ToolHoldController, and every Sound in the world the server marks with an
--   Effect attribute, like the axe hits). Their volumes are the player's settings (the AnimalVolume, AmbienceVolume and
--   EffectsVolume attributes the server sets from the save); the settings menu changes them live with setVolume.
-- - Ambience: a dense rainforest bed (birds near and far, squawks, insects) by day and frogs and insects by night,
--   free Pro Sound Effects loops, crossfading at dusk and dawn with the day cycle (Lighting.ClockTime). Not placed
--   in the world, so it's heard the same everywhere.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("DataCenterConfig"))

local AudioController = {}

local DAY = { id = "9112800896", volume = 0.45 } -- Jungle Ambience 3: birds, squawks, insects, reverberant
local NIGHT = { id = "9112808138", volume = 0.4 } -- Jungle Frogs 3: night frogs and insects
local FADE = 1.5 -- hours of game time either side of dusk and dawn the two crossfade over

local function group(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local made = Instance.new("SoundGroup")
	made.Name = name
	made.Parent = SoundService
	return made
end

AudioController.groups = {
	animals = group("Animals"),
	ambience = group("Ambience"),
	effects = group("Effects"),
}

-- Sets a group's volume (0 to 1) now, e.g. while a slider is dragged; the server keeps it once saved.
function AudioController.setVolume(key: string, volume: number)
	local soundGroup = AudioController.groups[key]
	if soundGroup then
		soundGroup.Volume = math.clamp(volume, 0, 1)
	end
end

function AudioController.getVolume(key: string): number
	local soundGroup = AudioController.groups[key]
	return if soundGroup then soundGroup.Volume else 1
end

-- How much of night it is at a time of day: 0 in the day, 1 at night, easing over FADE hours round dusk and dawn.
function AudioController.nightness(clockTime: number): number
	local function ramp(t: number, edge: number): number
		return math.clamp((t - edge) / (2 * FADE) + 0.5, 0, 1)
	end
	local dusk = ramp(clockTime, Config.NightStart) -- 0 -> 1 round 19:00
	local dawn = ramp(clockTime, Config.NightEnd) -- 0 -> 1 round 5:30, as the night ends
	return if clockTime < 12 then 1 - dawn else dusk
end

local function loop(sound: { id: string, volume: number }, name: string): Sound
	local made = Instance.new("Sound")
	made.Name = name
	made.SoundId = "rbxassetid://" .. sound.id
	made.Looped = true
	made.Volume = 0
	made.SoundGroup = AudioController.groups.ambience
	made.Parent = SoundService
	made:Play()
	return made
end

function AudioController.start()
	local player = Players.LocalPlayer
	for key, attribute in Config.SettingAttributes do
		local function apply()
			local value = player:GetAttribute(attribute)
			if type(value) == "number" then
				AudioController.setVolume(key, value)
			end
		end
		apply()
		player:GetAttributeChangedSignal(attribute):Connect(apply)
	end
	-- Sounds the server makes in the world (the axe hits) go in the Effects group here, on each client.
	local function effect(instance: Instance)
		if instance:IsA("Sound") and instance:GetAttribute("Effect") then
			instance.SoundGroup = AudioController.groups.effects
		end
	end
	for _, instance in workspace:GetDescendants() do
		effect(instance)
	end
	workspace.DescendantAdded:Connect(effect)
	local day, night = loop(DAY, "AmbienceDay"), loop(NIGHT, "AmbienceNight")
	task.spawn(function()
		while true do
			local n = AudioController.nightness(Lighting.ClockTime)
			day.Volume, night.Volume = DAY.volume * (1 - n), NIGHT.volume * n
			task.wait(0.5)
		end
	end)
end

return AudioController
