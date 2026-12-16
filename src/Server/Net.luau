--!strict
-- Net: creates ReplicatedStorage.Remotes and wraps every request handler in a
-- per-player rate limit and a pcall, so a bad or spammed request is refused, never crashes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Log)

local Net = {}

local folder: Folder
-- calls[player][remoteName]: calls counted in the current whole second
local calls: { [any]: { [string]: { window: number, count: number } } } = {}

-- True if this call fits within limitPerSecond for this player and remote.
function Net.allow(player: any, name: string, limitPerSecond: number, now: number): boolean
	local perPlayer = calls[player]
	if not perPlayer then
		perPlayer = {}
		calls[player] = perPlayer
	end
	local window = math.floor(now)
	local entry = perPlayer[name]
	if not entry or entry.window ~= window then
		entry = { window = window, count = 0 }
		perPlayer[name] = entry
	end
	entry.count += 1
	return entry.count <= limitPerSecond
end

function Net.setup()
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		calls[player] = nil
	end)
end

-- Creates a server-to-client RemoteEvent.
function Net.event(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

-- Creates a client-to-server RemoteFunction. The handler returns (ok, message).
function Net.handle(name: string, limitPerSecond: number, handler: (Player, ...any) -> (boolean, string?))
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = folder
	remote.OnServerInvoke = function(player: Player, ...: any)
		if not Net.allow(player, name, limitPerSecond, os.clock()) then
			Log.refuse(`{name}.rate`)
			return false, "Too fast"
		end
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			Log.warn("Net", "handler error", { user = player.UserId, remote = name, err = results[2] })
			return false, "Something went wrong"
		end
		return results[2], results[3]
	end
end

return Net
