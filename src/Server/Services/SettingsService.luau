--!strict
-- SettingsService: the player's own settings, kept in their save (data.settings): for now the volumes of the
-- animals' calls and the forest ambience, 0 to 1. On join they're copied to the player's attributes
-- (Config.SettingAttributes) for the client to read; the client's settings menu sends changes through
-- SaveSettings, and they're checked here before they're kept.

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local Net = require(script.Parent.Parent.Net)

local SettingsService = {}

local saves: { [Player]: any } = {}

-- A volume from the client as a number from 0 to 1, or nil if it isn't one (NaN, infinite, not a number).
function SettingsService.volume(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return math.clamp(value, 0, 1)
end

local function show(player: Player, settings: any)
	for key, attribute in Config.SettingAttributes do
		player:SetAttribute(attribute, settings[key])
	end
end

function SettingsService.start()
	Net.handle("SaveSettings", 4, function(player: Player, animals: any, ambience: any)
		local data = saves[player]
		local a, b = SettingsService.volume(animals), SettingsService.volume(ambience)
		if not data or not a or not b then
			return false
		end
		data.settings.animals, data.settings.ambience = a, b
		show(player, data.settings)
		return true
	end)
end

function SettingsService.join(player: Player, data: any)
	saves[player] = data
	show(player, data.settings)
end

function SettingsService.leave(player: Player)
	saves[player] = nil
end

return SettingsService
