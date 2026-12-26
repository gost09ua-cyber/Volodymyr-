--!nonstrict
-- КРОКИ: свої звуки замість стандартних «пластикових». Для всіх гравців; ритм — від швидкості, звук — від підлоги.
-- Крок складається з двох шарів: глухий удар стопи й тихий шурхіт під підошвою.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Sfx = require(script.Parent.Sfx)

local Steps = { mine = 0 } -- скільки кроків зробив я. Ціле число = стопа торкнулась підлоги; за цим хитається й камера
local player = Players.LocalPlayer
local FAR = 80 -- далі чужих кроків не чути

-- записи різної гучності: число вирівнює їх між собою
local LAYERS = {
	Foot = { Foot1 = 1.3, Foot2 = 1.07, Foot3 = 1.03, Foot4 = 0.74, Foot5 = 1.4, Foot6 = 0.68, Foot7 = 0.63 },
	Scuff = { Scuff1 = 1, Scuff2 = 1, Scuff3 = 1.6 },
	Leaf = { Leaf1 = 1, Leaf2 = 0.9, Leaf3 = 0.7 },
	Grit = { Grit1 = 0.5, Grit2 = 2 },
}
-- підлога: гучність удару, його висота, другий шар і його гучність
local FLOORS = {
	hard = { 0.42, 0.95, "Scuff", 0.9 },
	wood = { 0.55, 0.8, "Scuff", 0.5 },
	metal = { 0.42, 1.25, "Scuff", 0.6 },
	soft = { 0.24, 0.72, "Leaf", 0.07 },
	grit = { 0.3, 0.85, "Grit", 0.13 },
}
local KIND = {}
for kind, names in {
	wood = { "Wood", "WoodPlanks" },
	metal = { "Metal", "DiamondPlate", "CorrodedMetal" },
	soft = { "Grass", "LeafyGrass", "Ground", "Mud", "Snow", "Fabric", "Carpet", "Leather" },
	grit = { "Pebble", "Rock", "Basalt", "Cobblestone", "Asphalt", "Sand" }, -- Salt — мокра бруківка алеї, вона тверда
} do
	for _, name in names do
		KIND[name] = kind
	end
end

-- довжина кроку: чим швидше, тим ширше
function Steps.stride(speed)
	return 3.4 + speed * 0.155
end

local kits = {} -- персонаж -> { звуки, скільки пройшов, яка стопа була }
local function kitOf(char, root)
	local kit = kits[char]
	if kit then
		return kit
	end
	local foot = Instance.new("Attachment")
	foot.Name = "Steps"
	foot.Position = Vector3.new(0, -2.8, 0)
	foot.Parent = root
	kit = { walked = 0.5, sounds = {}, last = {}, foot = foot }
	for layer, names in LAYERS do
		for name in names do
			local s = Sfx.loop(name, 0, 1, foot, true)
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance, s.RollOffMaxDistance = 7, FAR
			kit.sounds[name] = s
		end
	end
	kits[char] = kit
	return kit
end

-- випадковий запис шару, але не той самий двічі поспіль
local function hit(kit, layer, volume, speed)
	local list = {}
	for name in LAYERS[layer] do
		if name ~= kit.last[layer] then
			table.insert(list, name)
		end
	end
	local name = list[math.random(#list)]
	kit.last[layer] = name
	local s = kit.sounds[name]
	s.Volume = volume * LAYERS[layer][name]
	s.PlaybackSpeed = speed * (0.94 + math.random() * 0.12)
	s.TimePosition = 0
	s:Play()
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local function step(char, root, speed)
	params.FilterDescendantsInstances = { char }
	local ground = workspace:Raycast(root.Position, Vector3.new(0, -7, 0), params)
	if not ground then
		return -- у повітрі
	end
	local kit = kits[char]
	local floor = FLOORS[KIND[ground.Material.Name] or "hard"]
	-- навпочіпки майже нечутно, біг важчий
	local loud = if speed < 7 then 0.3 elseif speed > 14 then 1.45 else 0.85
	hit(kit, "Foot", floor[1] * loud, floor[2] * (if speed > 14 then 1.06 else 1))
	hit(kit, floor[3], floor[4] * loud, 1.1)
end

function Steps.init()
	RunService.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera.CFrame.Position
		for char in kits do
			if not char.Parent then
				kits[char] = nil
			end
		end
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root, hum = char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
			if not root or not hum then
				continue
			end
			local old = root:FindFirstChild("Running") -- стандартний звук Roblox
			if old and old.Volume ~= 0 then
				old.Volume = 0
			end
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local kit = kitOf(char, root)
			if speed < 1.5 or root.Anchored or hum.Sit or (p ~= player and (root.Position - cam).Magnitude > FAR) then
				kit.walked = math.floor(kit.walked) + 0.5 -- перша стопа торкнеться підлоги за пів кроку
			else
				local before = math.floor(kit.walked)
				kit.walked += speed * dt / Steps.stride(speed)
				if math.floor(kit.walked) > before then
					step(char, root, speed)
				end
			end
			if p == player then
				Steps.mine = kit.walked
			end
		end
	end)
end

return Steps
