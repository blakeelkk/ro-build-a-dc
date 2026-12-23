--!strict
-- HeatController: shows how badly each rack overheats, on every plot. PlotService tags a hot rack "HotRack" and gives it
-- a Heat attribute, from just over 0 (barely too hot) to 1 (running at Config.MinEfficiency).
-- Every hot rack pulses red, faster and stronger with heat; from FIRE_FROM up it also burns, the flames and smoke
-- growing with heat. A cooled rack is rebuilt without the tag, so its effects go with the old model.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local HeatController = {}

local RED = Color3.fromRGB(255, 40, 40)
local FIRE_FROM = 0.5
local PULSES = NumberRange.new(0.6, 1.6) -- a second, by heat; kept well under 3, which can trigger seizures

local hot: { [Instance]: { heat: number, highlight: Highlight, light: PointLight, effects: { Instance } } } = {}

local function burn(body: BasePart, heat: number): { Instance }
	local size = 0.6 + 0.4 * (heat - FIRE_FROM) / (1 - FIRE_FROM)
	local area = body.Size.X * body.Size.Z
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 225, 110)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 125, 20)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 25, 0)),
	})
	fire.LightEmission, fire.LightInfluence = 0.6, 0
	fire.Size = NumberSequence.new(6 * size, 2 * size)
	fire.Transparency = NumberSequence.new(0, 1)
	fire.Lifetime, fire.Speed = NumberRange.new(0.6, 1.2), NumberRange.new(1, 3)
	fire.Acceleration = Vector3.new(0, 9, 0)
	fire.Rate = math.clamp(area * 2.5, 120, 260) * size
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(45, 42, 42))
	smoke.Size = NumberSequence.new(3 * size, 9 * size)
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.5), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime, smoke.Speed = NumberRange.new(2, 3), NumberRange.new(6, 9)
	smoke.Rate = math.clamp(area * 0.2, 6, 20) * size
	for _, emitter in { fire, smoke } do
		emitter.Shape, emitter.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.NormalId.Top
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface -- off the top, not lost inside a closed rack
		emitter.Rotation, emitter.RotSpeed = NumberRange.new(-20, 20), NumberRange.new(-40, 40)
		emitter.ZOffset = 2 -- in front of the frame
		emitter.Parent = body
	end
	return { fire, smoke }
end

local function add(model: Instance)
	local body = model:WaitForChild("Body", 10) :: BasePart?
	if not body or not model:IsDescendantOf(workspace) or hot[model] then
		return
	end
	local heat = model:GetAttribute("Heat") :: number
	local highlight = Instance.new("Highlight")
	highlight.FillColor, highlight.OutlineColor = RED, RED
	highlight.FillTransparency, highlight.OutlineTransparency = 1, 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded -- not through walls
	highlight.Parent = model
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = RED, 12 + 8 * heat, 0
	light.Parent = body
	local effects: { Instance } = if heat >= FIRE_FROM then burn(body, heat) else {}
	table.insert(effects, highlight)
	table.insert(effects, light)
	hot[model] = { heat = heat, highlight = highlight, light = light, effects = effects }
end

function HeatController.start()
	CollectionService:GetInstanceAddedSignal("HotRack"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("HotRack"):Connect(function(model)
		-- cooled, picked up, or streamed out; a rack that streams back in is added again
		local rack = hot[model]
		hot[model] = nil
		for _, effect in if rack then rack.effects else {} do
			effect:Destroy()
		end
	end)
	for _, model in CollectionService:GetTagged("HotRack") do
		task.spawn(add, model)
	end
	RunService.RenderStepped:Connect(function()
		for _, rack in hot do
			local speed = PULSES.Min + (PULSES.Max - PULSES.Min) * rack.heat
			local pulse = (1 - math.cos(os.clock() * speed * 2 * math.pi)) / 2
			rack.highlight.FillTransparency = 1 - pulse * (0.35 + 0.3 * rack.heat)
			rack.highlight.OutlineTransparency = 1 - pulse
			rack.light.Brightness = pulse * (2 + 4 * rack.heat)
		end
	end)
end

return HeatController
