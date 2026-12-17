--!strict
-- TutorialService (v0.4): decides when each tutorial step fires. Every trigger happens on the
-- server, so the server owns the order. Each step fires once, is saved in data.tutorialDone and
-- is never shown again; skipping marks the whole tutorial done.
-- Requires nothing above it: EconomyService and ForestService call trigger() with the save.

local Config = require(game:GetService("ReplicatedStorage").DataCenterConfig)
local Analytics = require(script.Parent.Parent.Analytics)
local Log = require(script.Parent.Parent.Log)
local Net = require(script.Parent.Parent.Net)

local TutorialService = {}

-- target tells the client what to point at: "tree", "stand", "shop", "inventory" or "rack".
TutorialService.STEPS = {
	{ id = "chop", target = "tree", text = "Chop these trees to earn wood. Click or tap with your axe near a tree." },
	{ id = "sellWood", target = "stand", text = "Sell your wood at the stand." },
	{ id = "buyRack", target = "shop", text = "Buy a rack to hold your servers." },
	{ id = "placeRack", target = "inventory", text = "Place your rack on cleared ground. Open your Inventory and press Place." },
	{ id = "buyServer", target = "shop", text = "Buy a server to start earning." },
	{ id = "placeServer", target = "rack", text = "Walk to your rack and open it to place your server." },
	{ id = "power", target = "shop", text = "Your servers need power. Buy a generator in the Power tab." },
	{ id = "heat", target = "shop", text = "It's getting hot! Heat slows your servers. Buy cooling in the Cooling tab, then fit it to a rack." },
	{ id = "expand", target = "tree", text = "Clear more forest to make room for racks." },
}
local ORDER: { [string]: number } = {}
for index, step in TutorialService.STEPS do
	ORDER[step.id] = index
end

local stepEvent: RemoteEvent
local saves: { [Player]: any } = {}

-- Shows a step if it hasn't been shown and the tutorial wasn't skipped. Safe to call any time.
function TutorialService.trigger(player: Player, stepId: string)
	local data = saves[player]
	local index = ORDER[stepId]
	if not data or not index or data.tutorialDone.skipped or data.tutorialDone[stepId] then
		return
	end
	data.tutorialDone[stepId] = true
	local step = TutorialService.STEPS[index]
	stepEvent:FireClient(player, { id = step.id, target = step.target, text = step.text })
	Analytics.onboarding(player, index + 1, step.id) -- step 1 is "Player Joined"
end

-- Marks the tutorial done and hides any popup (the client's Skip, and /skiptutorial).
function TutorialService.skip(player: Player)
	local data = saves[player]
	if data and not data.tutorialDone.skipped then
		data.tutorialDone.skipped = true
		stepEvent:FireClient(player, { id = "done" })
		Log.info("Tutorial", "skipped", { user = player.UserId })
	end
end

-- True for a player who owns nothing yet: no racks, no servers, no wood.
function TutorialService.isNewPlayer(data: any): boolean
	if data.wood > 0 then
		return false
	end
	for id, count in data.items do
		local item = Config.ItemsById[id]
		if count > 0 and item and (item.category == "Rack" or item.category == "Server") then
			return false
		end
	end
	return true
end

function TutorialService.start()
	stepEvent = Net.event("TutorialStep")
	Net.handle("TutorialSkip", 2, function(player: Player)
		TutorialService.skip(player)
		return true
	end)
end

function TutorialService.join(player: Player, data: any)
	saves[player] = data
	Analytics.onboarding(player, 1, "Player Joined")
	if not TutorialService.isNewPlayer(data) then
		return
	end
	-- Wait until the device has loaded the game (and any pre-roll ad has ended) before step 1.
	local function begin()
		if saves[player] == data then
			TutorialService.trigger(player, "chop")
		end
	end
	if player.Presence == Enum.PlayerPresence.Connected then
		begin()
	else
		local connection
		connection = player:GetPropertyChangedSignal("Presence"):Connect(function()
			if player.Presence == Enum.PlayerPresence.Connected then
				connection:Disconnect()
				begin()
			end
		end)
	end
end

function TutorialService.leave(player: Player)
	saves[player] = nil
end

return TutorialService
