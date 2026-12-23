--!strict
-- SkylineController: brings the data centre above the falls to life (LandmarkService builds and tags its parts).
-- The halos turn, the rings ride up and down the core, pulses of light climb the lines, and the mast lights blink.
-- Runs on each player's machine, so it costs no network traffic; server time keeps everyone's in step.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local RIDE, RIDE_SECONDS = 9, 9 -- how far a core ring rides up and down (studs), and how long a round trip takes
local PULSE_SPEED, PULSE_GAP = 45, 70 -- a pulse's climb (studs a second), and the height between pulses
local DIM = 0.62 -- a line's brightness between pulses
local LIGHT_STEP = 1 / 15 -- seconds between colour changes

local SkylineController = {}

-- Every part now in the world with this tag, and what `read` noted about it. Parts come and go with streaming.
local function tracked<T>(tag: string, read: (BasePart) -> T): { [BasePart]: T }
	local parts: { [BasePart]: T } = {}
	local function add(part: Instance)
		parts[part :: BasePart] = read(part :: BasePart)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		parts[part :: BasePart] = nil
	end)
	for _, part in CollectionService:GetTagged(tag) do
		add(part)
	end
	return parts
end

function SkylineController.start()
	-- places and colours come from attributes, not the part: one that streams back in may still be mid-move
	local rings = tracked("SkylineRing", function(part)
		return { home = part:GetAttribute("Home") :: CFrame, centre = part:GetAttribute("Centre") :: CFrame, turn = part:GetAttribute("Turn") :: number }
	end)
	local function light(part: BasePart)
		return { color = part:GetAttribute("Lit") :: Color3, up = part.Position.Y, side = part.Position.Z }
	end
	local lines, masts = tracked("SkylineLine", light), tracked("SkylineMast", light)

	local sinceLight = 0
	RunService.RenderStepped:Connect(function(dt)
		if next(rings) == nil then
			return
		end
		local now = workspace:GetServerTimeNow()
		local moving: { BasePart }, places: { CFrame } = {}, {}
		for part, ring in rings do
			table.insert(moving, part)
			if ring.turn ~= 0 then
				table.insert(places, ring.centre * CFrame.Angles(0, now * ring.turn % (2 * math.pi), 0) * ring.centre:ToObjectSpace(ring.home))
			else -- each ring a little behind the one below
				local phase = now / RIDE_SECONDS * 2 * math.pi - ring.centre.Y / 28
				table.insert(places, ring.home + Vector3.new(0, RIDE * math.sin(phase), 0))
			end
		end
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)

		sinceLight += dt
		if sinceLight < LIGHT_STEP then
			return
		end
		sinceLight = 0
		for part, line in lines do
			-- 1 as a pulse passes, fading behind it; the two sides of the building match
			local behind = (now * PULSE_SPEED - line.up - math.abs(line.side) * 0.4) % PULSE_GAP / PULSE_GAP
			part.Color = Color3.new():Lerp(line.color, DIM + (1 - DIM) * (1 - behind) ^ 2)
		end
		for part, mast in masts do -- the two masts take turns
			local lit = (now + (if mast.side > 0 then 1 else 0)) % 2 < 1
			part.Color = if lit then mast.color else Color3.new():Lerp(mast.color, 0.2)
		end
	end)
end

return SkylineController
