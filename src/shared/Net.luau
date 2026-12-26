--!strict
-- Усі зв'язки клієнт <-> сервер в одному місці.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local NAMES = {
	-- клієнт -> сервер
	"ToggleLight", "SetMode", "TryCode", "StartNow", "SetDifficulty", "EndChoice", "Admin", "Hand", "SaveSettings",
	-- сервер -> клієнт
	"Msg", "State", "Caught", "Ending", "OpenSafe", "Event", "MatchBegin", "Page", "Radio", "Travel", "Votes", "Saved",
}

local Net = {}
local folder: Instance

if RunService:IsServer() then
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	for _, name in NAMES do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = f
	end
	f.Parent = ReplicatedStorage
	folder = f
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

local function remote(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

type Bucket = { tokens: number, last: number }
local buckets: { [Player]: { [string]: Bucket } } = {}
Players.PlayerRemoving:Connect(function(p)
	buckets[p] = nil
end)

local function allow(player: Player, key: string, rate: number, burst: number): boolean
	local now = os.clock()
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local b = mine[key]
	if not b then
		b = { tokens = burst, last = now }
		mine[key] = b
	end
	b.tokens = math.min(burst, b.tokens + (now - b.last) * rate)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- СЕРВЕР: слухати клієнта (з обмеженням частоти). Аргументи завжди перевіряй у handler!
function Net.onServer(name: string, rate: number, burst: number, handler: (Player, ...unknown) -> ())
	remote(name).OnServerEvent:Connect(function(player: Player, ...: unknown)
		if allow(player, name, rate, burst) then
			handler(player, ...)
		end
	end)
end

function Net.send(player: Player, name: string, ...: any)
	if player.Parent then
		remote(name):FireClient(player, ...)
	end
end

-- КЛІЄНТ
function Net.onClient(name: string, handler: (...any) -> ())
	remote(name).OnClientEvent:Connect(handler)
end

function Net.fire(name: string, ...: any)
	remote(name):FireServer(...)
end

return Net
