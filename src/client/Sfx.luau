--!nonstrict
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Sfx = { soft = false } -- soft = м'який режим страху

-- дві гучності, які крутить гравець у налаштуваннях: звуки й музика
local groups = {}
function Sfx.group(name)
	if not groups[name] then
		local g = Instance.new("SoundGroup")
		g.Name = name
		g.Volume = 1
		g.Parent = SoundService
		groups[name] = g
	end
	return groups[name]
end

local function create(name, volume, speed)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. Sounds[name]
	s.Volume = volume
	s.PlaybackSpeed = speed or 1
	s.SoundGroup = Sfx.group(if name == "LobbyMusic" or name == "Drone" then "Music" else "Sound")
	return s
end

function Sfx.play(name, volume, speed, maxTime)
	local s = create(name, volume or 0.5, speed)
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, maxTime or 15)
	return s
end

-- гучний звук скрімера (у м'якому режимі тихіший)
function Sfx.scream(name, volume, speed, maxTime)
	return Sfx.play(name, (volume or 1) * (if Sfx.soft then 0.25 else 1), speed, maxTime)
end

function Sfx.at(name, pos, volume, speed, range, maxTime)
	local p = Instance.new("Part")
	p.Name = "SoundPoint"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	local s = create(name, volume or 1, speed)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 9
	s.RollOffMaxDistance = range or 110
	s.Parent = p
	s:Play()
	Debris:AddItem(p, maxTime or 12)
	return s, p
end

function Sfx.loop(name, volume, speed, parent, once)
	local s = create(name, volume, speed)
	s.Looped = not once -- once: лише готуємо звук, гратиме той, хто просив
	s.Parent = parent or SoundService
	if not once then
		s:Play()
	end
	return s
end

return Sfx
