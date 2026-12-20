--!strict
-- LightingService: the forest's look, applied once when the server starts, so it lives in
-- the repo rather than in hand-set Studio properties. Aim: low warm morning sun breaking
-- through the canopy, green-tinted shade (never black), haze for depth, a glow towards the sun.
-- Lighting.Technology must be set to Future by hand in Studio: scripts can't set it.
-- The time of day isn't set here: DayCycleController moves the sun on each client (Config.ClockTimeAt).

local Lighting = game:GetService("Lighting")

local LightingService = {}

-- Tuned by eye with screenshots; change freely.
local SETTINGS = {
	Lighting = {
		GeographicLatitude = 35,
		Brightness = 3.5, -- strong direct sun, so lit patches stand out from the shade
		ExposureCompensation = 0.3,
		Ambient = Color3.fromRGB(88, 98, 84), -- fully enclosed spots
		OutdoorAmbient = Color3.fromRGB(122, 142, 112), -- shade under the canopy: cool green, not black
		ColorShift_Top = Color3.fromRGB(255, 232, 196), -- warm sunlit tops
		ColorShift_Bottom = Color3.fromRGB(0, 0, 0),
		EnvironmentDiffuseScale = 0.75,
		EnvironmentSpecularScale = 0.5,
		GlobalShadows = true,
		ShadowSoftness = 0.15, -- crisp leaf shadows read as dappled light
	},
	Atmosphere = {
		Density = 0.38,
		Offset = 0.15,
		Color = Color3.fromRGB(215, 222, 190),
		Decay = Color3.fromRGB(112, 132, 100),
		Glare = 1,
		Haze = 2.2,
	},
	SunRaysEffect = { Intensity = 0.12, Spread = 0.6 },
	Clouds = { Cover = 0.55, Density = 0.6, Color = Color3.fromRGB(250, 250, 245) }, -- soft scattered cumulus
	BloomEffect = { Intensity = 0.35, Size = 20, Threshold = 2 }, -- higher threshold: neon rack panels stop flaring
	ColorCorrectionEffect = {
		Brightness = 0.02,
		Contrast = 0.12,
		Saturation = 0.18,
		TintColor = Color3.fromRGB(255, 248, 235),
	},
}

local function set(instance: Instance, properties: { [string]: any })
	for name, value in properties do
		(instance :: any)[name] = value
	end
end

-- Sets the lighting and its effects. Reuses an existing effect of each class, so it never doubles up.
function LightingService.apply()
	set(Lighting, SETTINGS.Lighting)
	for _, className in { "Atmosphere", "SunRaysEffect", "BloomEffect", "ColorCorrectionEffect" } do
		local effect = Lighting:FindFirstChildOfClass(className) or Instance.new(className)
		set(effect, SETTINGS[className])
		effect.Parent = Lighting
	end
	-- Clouds live under Terrain, not Lighting.
	local terrain = workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	set(clouds, SETTINGS.Clouds)
	clouds.Parent = terrain
	-- Clouds drift with the global wind: a light breeze moves them slowly across the sky. Nothing else here
	-- feels it (grass blades are off; the particles don't opt in with WindAffectsDrag).
	workspace.GlobalWind = Vector3.new(6, 0, 3)
end

return LightingService
