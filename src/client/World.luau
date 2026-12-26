--!nonstrict
-- Атмосфера: темрява, лампи, звуки, події світу і тіло монстра.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local MapData = require(Shared.MapData)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local Creature = require(script.Parent.Creature)
local Controls = require(script.Parent.Controls)

local World = {
	nav = Nav.new(), -- клієнтська копія карти, для скрімерів
	monsterDist = math.huge,
	chasing = false,
	state = "none", -- стан істоти: patrol | alert | investigate | search | chase
	blackoutUntil = 0,
	hush = 0, -- 1 = моторошна тиша перед скрімером: гул стихає, ліхтарик блимає
	visit = 0, -- 0..1: наскільки близько Тринадцятий (client/Thirteen). Та сама тиша
	out = false, -- гравець просто неба: іде від фургона до лікарні
	onEvent = nil :: any, -- сюди скрімери підписуються на події світу
}
local player = Players.LocalPlayer
local C = Color3.fromRGB
local monsterRoot, monsterBody, monsterPos, monsterRot
local loops: { [string]: Sound } = {}

for _, d in MapData.Doors do
	local attr = "Door" .. d.id
	local function sync()
		World.nav:setDoor(d, workspace:GetAttribute(attr) == true)
	end
	workspace:GetAttributeChangedSignal(attr):Connect(sync)
	sync()
end

function World.blackout(seconds)
	World.blackoutUntil = math.max(World.blackoutUntil, os.clock() + seconds)
end

function World.monsterAt()
	return monsterPos
end

-- чи камера зараз просто неба: фургон, ліс і подвір'я є лише на початку гри (Arrive)
local YARD_FROM, YARD_TO = MapData.FLOOR_H * MapData.CELL, MapData.FLOOR_ROWS * MapData.CELL
local function outdoors()
	if workspace:GetAttribute("Outside") ~= true then
		return false
	end
	local p = workspace.CurrentCamera.CFrame.Position
	return p.X < 0 or (p.Z > YARD_FROM and p.Z < YARD_TO)
end

local haze, night
local function applyMood()
	local inMatch = player:GetAttribute("InMatch") == true
	World.out = inMatch and outdoors()
	local show = inMatch and workspace:GetAttribute("Calm") == true
	local calm = show and not workspace:GetAttribute("Arrive") -- ефір: світло горить
	local film = inMatch and not show and player:GetAttribute("Film") == true
	local inside = inMatch and not World.out
	-- просто неба світить місяць і видно нічне небо в серпанку, у лікарні лише лампи
	Lighting.Brightness = if inside then 0 else 0.9
	Lighting.ExposureCompensation = if film then 1.9 else 1.3 -- загальна яскравість: більше = світліше
	Lighting.ClockTime = if inside then 0 else 3.6
	haze.Parent = if inside then nil else Lighting
	night.Enabled = film
	Lighting.FogStart = 0
	if inside then
		Lighting.Ambient = C(66, 74, 90)
		Lighting.OutdoorAmbient = C(66, 74, 90)
		Lighting.FogColor = C(4, 6, 6)
		Lighting.FogEnd = 130
		if film then
			-- нічна зйомка: видно все, але недалеко
			Lighting.Ambient = C(190, 200, 190)
			Lighting.OutdoorAmbient = C(190, 200, 190)
			Lighting.FogEnd = 80
		elseif calm then
			Lighting.Ambient = C(176, 168, 150)
			Lighting.OutdoorAmbient = C(176, 168, 150)
			Lighting.FogColor = C(20, 20, 18)
			Lighting.FogEnd = 260
		end
	else
		Lighting.Ambient = C(120, 128, 156)
		Lighting.OutdoorAmbient = C(120, 128, 156)
		Lighting.FogColor = C(12, 14, 20)
		Lighting.FogEnd = 260
	end
	loops.LobbyMusic.Volume = if inMatch then 0 else 0.6
	loops.Ambience.Volume = if inMatch then 0.5 else 0.15
	loops.Drone.Volume = if inMatch and not calm then 0.3 else 0
end

local function playerPos()
	local cam = workspace.CurrentCamera
	return cam.CFrame.Position
end
World.playerPos = playerPos

local hushNow = 0
local EVENTS = {
	Found = function(p) Sfx.at("DoorCreak", p, 0.5, 2.2, 40, 1.5) end,
	Empty = function(p) Sfx.at("DoorCreak", p, 0.35, 2.6, 30, 1) end,
	ValveReady = function(p) Sfx.at("Steam", p, 1, 1.5, 160, 3) end,
	Pickup = function(p) Sfx.at("Button", p, 1, 0.8, 60) end,
	Keys = function(p) Sfx.at("Keys", p, 1.2, 1, 80) end,
	Paper = function(p) Sfx.at("Paper", p, 1.2, 1, 60) end,
	Door = function(p) Sfx.at("DoorCreak", p, 2, 0.8, 220) end,
	Locked = function(p) Sfx.at("Bang2", p, 0.6, 1.5, 70, 1.2) end,
	Stairs = function(p) Sfx.at("DoorCreak", p, 1, 1.1, 90, 3) end,
	Locker = function(p) Sfx.at("Locker", p, 1, 1, 70) end,
	Spark = function(p) Sfx.at("Spark", p, 1.5, 1, 160) end,
	Valve = function(p) Sfx.at("Steam", p, 1.5, 0.9, 220) end,
	SafeOpen = function(p) Sfx.at("Gate", p, 1, 1.6, 120, 4) end,
	Tired = function() Sfx.play("Gasp", 0.8) end,
	WrongCode = function(p)
		Sfx.at("Siren", p, 1.2, 1.2, 260, 5)
	end,
	Power = function(p)
		Sfx.at("Generator", p, 0.9, 1, 130, 600)
		Sfx.play("Boom", 0.7)
		World.blackout(0.8)
		Fx.shake(0.5)
	end,
	PowerOff = function(p) -- Віра зламала генератор: гуркіт, іскри, темрява й тиша
		Sfx.at("Spark", p, 2, 0.7, 400)
		Sfx.at("Bang1", p, 2, 0.55, 500, 4)
		Sfx.play("Boom", 0.9, 0.6)
		World.blackout(6)
		Fx.shake(0.7)
	end,
	Awake = function(p) -- люк підвалу вибито
		Sfx.at("Bang1", p, 2, 0.6, 400, 4)
		Sfx.at("Gate", p, 1.2, 1.4, 300, 3)
		Fx.shake(0.5)
		Sfx.play("Growl2", 0.5, 0.6)
		Sfx.play("Boom", 0.5, 0.7)
		World.blackout(2.5)
	end,
	-- ===== ефір: дивні дрібниці після кожного кадру =====
	Shot1 = function() -- хтось проходить поверхом вище
		Sfx.play("Click", 0.7, 0.8)
		for i = 0, 6 do
			task.delay(2 + i * 0.6, function()
				Sfx.at("Step", playerPos() + Vector3.new(i * 4 - 12, 13, 0), 1.3, 0.55, 90, 2)
			end)
		end
	end,
	Shot2 = function() -- світло блимає, поруч хтось дихає
		Sfx.play("Click", 0.7, 0.8)
		task.delay(2.4, function()
			World.blackout(0.5)
			Sfx.play("Breath", 0.7, 0.7, 5)
		end)
	end,
	Shot3 = function() -- постать у кінці коридору: її показує режисер скрімерів
		Sfx.play("Click", 0.7, 0.8)
		task.delay(2, Sfx.play, "MusicBox", 0.5, 0.8, 9)
	end,
	Shot4 = function(p) -- з-під люка стукають
		Sfx.play("Click", 0.7, 0.8)
		for i = 0, 4 do
			task.delay(1.2 + i * 0.8, function()
				Sfx.at("Bang1", p, 1.4 + i * 0.25, 0.8, 200, 1.5)
				Fx.shake(0.15 + i * 0.08)
			end)
		end
		task.delay(4.4, Sfx.at, "Cry", p, 1.6, 0.8, 200, 4)
	end,
	Night = function(p)
		World.blackout(4)
		Sfx.play("Boom", 1, 0.7)
		Sfx.at("DoorSlam", p, 2, 0.8, 500)
		Sfx.play("DoorSlam", 0.7, 0.7)
		Fx.shake(0.9)
		task.delay(3.4, Hud.bigText, "знайди вихід", nil, 2.4)
	end,
	-- ===== після кожного завдання лікарня змінюється =====
	Scene3 = function() -- червоні двері: хтось тікає вглиб
		World.blackout(1.2)
		for i = 0, 9 do
			task.delay(1 + i * 0.22, function()
				Sfx.at("Step", playerPos() + Vector3.new(i * 7, 0, 0), 1.6 - i * 0.1, 1, 140, 1.5)
			end)
		end
	end,
	Scene4 = function() -- сині двері: далеко грає музична скринька
		World.blackout(0.8)
		Sfx.at("MusicBox", playerPos() + Vector3.new(10, 3, 45), 1.4, 0.75, 160, 14)
		task.delay(6, function()
			Sfx.at("Laugh2", playerPos() + Vector3.new(-12, 3, 30), 0.9, 0.8, 120, 4)
		end)
	end,
	Scene5 = function() -- бирки: дванадцятеро стукають по ліжках
		World.blackout(5)
		for i = 0, 11 do
			task.delay(0.8 + i * 0.34, function()
				Sfx.at("Knock", playerPos() + Vector3.new(math.random(-18, 18), 0, math.random(-18, 18)), 1, 0.7, 70, 1)
			end)
		end
		task.delay(5, Sfx.play, "Boom", 0.8, 0.6)
	end,
	Tape = function(p)
		Sfx.at("Click", p, 1, 0.7, 60)
		Sfx.at("Breath", p, 0.9, 0.7, 60)
	end,
	-- вона щось помітила, але ще не впевнена
	Alert = function(p)
		if (p - playerPos()).Magnitude < 90 then
			Sfx.at("Whisper2", p + Vector3.new(0, 6, 0), 1.6, 0.7, 100, 4)
			Hud.msg("Вона щось помітила...", "bad", 2)
		end
	end,
	Spotted = function(p)
		if (p - playerPos()).Magnitude < 110 then
			Sfx.at("ScreamShort", p, if Sfx.soft then 0.5 else 2, 0.75, 200)
			Fx.shake(0.35)
		end
	end,
	-- хапає когось: чують усі, хто неподалік
	Attack = function(p)
		Sfx.at("Attack", p, if Sfx.soft then 0.6 else 2, 0.9, 200, 5)
		Sfx.at("Bones", p, 1.2, 0.8, 90, 3)
	end,
	-- іде геть: плач віддаляється, і можна видихнути
	Leave = function(p)
		if (p - playerPos()).Magnitude < 140 then
			Sfx.at("Cry", p + Vector3.new(0, 6, 0), 1.3, 0.72, 140, 8)
			for i = 1, 5 do
				task.delay(0.8 + i * 0.7, Sfx.at, "Step", p + Vector3.new(0, 0, i * 5), 1.1 - i * 0.18, 0.6, 90, 2)
			end
		end
	end,
	DollStep = function(p)
		if (p - playerPos()).Magnitude < 55 then
			Sfx.at("Bones", p + Vector3.new(0, 4, 0), 0.55, 1.5 + math.random() * 0.4, 55, 0.5)
		end
	end,
	Mannequin = function(p)
		if (p - playerPos()).Magnitude < 60 then
			Sfx.at("Bang2", p, 0.5, 2.2, 60, 0.7)
		end
	end,
	VanDoor = function(p)
		Sfx.at("Gate", p, 0.7, 1.7, 90, 1.5)
		task.delay(1, Sfx.at, "Thud", p, 0.5, 1.5, 80)
	end,
	FrontDoor = function(p)
		Sfx.at("DoorCreak", p, 2, 0.5, 220, 5)
		task.delay(2.3, Sfx.at, "Breath", p + Vector3.new(0, 2, -20), 0.9, 0.6, 90, 4) -- хтось видихнув у темряві
	end,
	-- режисер подав струм: рубильник, і лампи клацають усе далі вглиб
	Lights = function(p)
		Sfx.at("Thud", p, 1.4, 0.7, 220)
		for i = 1, 7 do
			task.delay(i * 0.34, Sfx.at, "Click", p + Vector3.new(0, 7, -i * 17), 1.3, 0.55, 140, 1)
		end
		Sfx.at("LampBuzz", p + Vector3.new(0, 8, -24), 0.8, 1, 120, 4)
	end,
	Scream = function(p) Sfx.at("Scream3", p, if Sfx.soft then 0.4 else 1.4, 0.95, 260, 4) end,
	Final = function(p)
		Sfx.at("Siren", p, 1.2, 0.9, 400, 11)
		Sfx.at("Gate", p, 1.5, 0.7, 400, 20)
		Sfx.scream("Scream2", 0.9, 0.9)
		Fx.shake(0.8)
		Hud.bigText("ТІКАЙ", nil, 2)
	end,
}

local function updateLamps(now)
	local final = workspace:GetAttribute("Final") == true
	local calm = workspace:GetAttribute("Calm") == true -- під час ефіру лампи світять тепло й на повну
	local dark = now < World.blackoutUntil
	for i, lamp in CollectionService:GetTagged("Lamp") do
		local light = lamp:FindFirstChildOfClass("PointLight")
		if light then
			local on = lamp:GetAttribute("On") == true
			local base = lamp:GetAttribute("Base") or 1
			local level = if on then 1 else 0
			if final then
				level = if math.sin(now * 5 + i) > -0.2 then 1 else 0.1
			elseif on and lamp:GetAttribute("Broken") then
				level = if math.noise(now * 5, i * 3.7) > -0.18 then 1 else 0.05
			end
			-- поруч із нею світло вмирає
			if on and monsterPos and not final and (lamp.Position - monsterPos).Magnitude < 38 then
				level *= if math.noise(now * 11, i) > 0.12 then 0.7 else 0
			end
			if dark then
				level = 0
			end
			light.Enabled = level > 0.03
			light.Brightness = base * level * (if calm then 1.9 else 1)
			light.Color = if final then C(255, 40, 30) elseif calm then C(255, 236, 200) else C(196, 214, 190)
			lamp.Material = if level > 0.03 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.Color = if level > 0.03 then (if final then C(200, 30, 24) else C(170, 186, 166)) else C(52, 54, 50)
		end
	end
end

-- СТАРА БУДІВЛЯ ЖИВЕ: десь за стіною чи поверхом вище щось рипить, капає, хтось іде
local houseAt = 0
local HOUSE = {
	function(p) -- кроки над головою
		for i = 0, 4 do
			task.delay(i * 0.75, Sfx.at, "Step", p + Vector3.new(i * 4 - 8, 15, 0), 0.7, 0.55, 70, 2)
		end
	end,
	function(p) Sfx.at("DoorCreak", p + Vector3.new(math.random(-50, 50), 4, 35), 0.8, 0.55, 90, 6) end,
	function(p) -- хтось стукає по трубах
		for i = 0, 2 do
			task.delay(i * 0.9, Sfx.at, "Knock", p + Vector3.new(30, 8, math.random(-30, 30)), 0.45, 0.6, 80, 3)
		end
	end,
	function(p) Sfx.at("Whisper1", p + Vector3.new(math.random(-18, 18), 5, math.random(-18, 18)), 0.5, 0.75, 50, 5) end,
	function(p) Sfx.at("LampBuzz", p + Vector3.new(0, 9, 12), 0.6, 0.8, 50, 4) end,
	function(p) Sfx.at("Thud", p + Vector3.new(math.random(-40, 40), 14, 25), 0.9, 0.6, 100, 4) end,
}
local function house(now)
	local quiet = workspace:GetAttribute("Calm") and (workspace:GetAttribute("Shots") or 0) == 0 -- до першого кадру лікарня мовчить
	if quiet or not Controls.playing() or World.chasing or World.visit > 0 or workspace:GetAttribute("Final") then
		houseAt = math.max(houseAt, now + 12)
	elseif now > houseAt then
		houseAt = now + math.random(14, 30)
		HOUSE[math.random(#HOUSE)](playerPos())
	end
end

-- поїздка сходами чи ліфтом: темрява, звуки, інший поверх
local function travel(kind, floor, seconds, stuck)
	Fx.fade(0, 0.3)
	if kind == "lift" then
		Sfx.play("Gate", 0.5, 1.3, seconds)
		if stuck then
			task.wait(1.6)
			Sfx.play("Spark", 0.8)
			Sfx.play("Thud", 1, 0.6)
			Fx.shake(0.6)
			task.wait(1.2)
			for _ = 1, 3 do
				Sfx.play("Knock", 0.9, 0.7, 2)
				task.wait(0.55)
			end
			Sfx.play("Breath", 0.9, 0.7, 4)
			task.wait(seconds - 4.45)
		else
			task.wait(seconds)
		end
		Sfx.play("Click", 0.6, 0.7, 3)
	else
		for _ = 1, 3 do
			Sfx.play("Step", 0.5, 0.9, 2)
			task.wait(seconds / 3)
		end
	end
	task.wait(0.15)
	-- виходимо обличчям у коридор
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(0, 0, -1))
	Fx.fade(1, 0.7)
	Hud.bigText(`{floor} поверх`, nil, 1.6)
end

local stepAcc, growlAt, gait = 0, 0, 0
local function updateMonster(dt, now)
	if not monsterRoot or not monsterRoot.Parent then
		World.monsterDist, World.chasing = math.huge, false
		monsterPos = nil
		World.state = "none"
		if monsterBody then
			monsterBody:destroy()
			monsterBody = nil
		end
		monsterRoot = CollectionService:GetTagged("Monster")[1]
		return
	end
	if not monsterBody then
		monsterBody = Creature.new("nurse", workspace)
		monsterPos, monsterRot = monsterRoot.Position, monsterRoot.CFrame.Rotation
	end
	-- згладжуємо рух між оновленнями сервера
	local target = monsterRoot.Position
	local before = monsterPos
	if (target - monsterPos).Magnitude > 25 then
		monsterPos, before = target, target
	else
		monsterPos = monsterPos:Lerp(target, 1 - math.exp(-11 * dt))
	end
	monsterRot = monsterRot:Lerp(monsterRoot.CFrame.Rotation, 1 - math.exp(-9 * dt))
	local moved = (monsterPos - before).Magnitude
	local state = monsterRoot:GetAttribute("State")
	local chase = state == "chase"
	World.state = state
	monsterBody.jaw += ((if chase then 1 else 0.25) - monsterBody.jaw) * math.min(1, dt * 4)
	monsterBody:pose(CFrame.new(monsterPos) * monsterRot, dt, moved, if chase then "chase" else "walk")

	World.monsterDist = (monsterPos - playerPos()).Magnitude
	World.chasing = chase and World.monsterDist < 95
	stepAcc += moved
	if stepAcc > (if chase then 3.1 else 4.2) then
		stepAcc = 0
		if World.monsterDist < 120 then
			-- біжить навкарачки: дробом б'є долонями й колінами, хрускотять суглоби
			gait += 1
			Sfx.at("Step", monsterPos, if chase then 1.9 else 0.8, if chase then 0.95 + gait % 2 * 0.22 else 0.65, 120, 2)
			if chase and gait % 4 == 0 then
				Sfx.at("Bones", monsterPos + Vector3.new(0, 3, 0), 0.8, 1.2, 80, 1)
			end
		end
	end
	if now > growlAt then
		growlAt = now + math.random(7, 15) * (if chase then 0.35 else 1)
		if World.monsterDist < 120 then
			local names = if chase then { "Growl1", "ScreamShort" } else { "Breath", "Whisper2", "Growl2", "Cry" }
			Sfx.at(names[math.random(#names)], monsterPos + Vector3.new(0, 7, 0), 1.2, 0.8, 110, 9)
		end
	end
end

function World.init()
	Fx.make("ColorCorrectionEffect", { Name = "Mood", Saturation = -0.3, Contrast = 0.05, TintColor = C(236, 244, 236) }, Lighting)
	Fx.make("BloomEffect", { Name = "Glow", Intensity = 0.5, Size = 20, Threshold = 1.2 }, Lighting)
	Fx.make("Sky", { Name = "NightSky", StarCount = 4000, MoonAngularSize = 16, CelestialBodiesShown = true }, Lighting)
	haze = Fx.make("Atmosphere", { Name = "Haze", Density = 0.36, Offset = 0.1, Color = C(92, 104, 132), Decay = C(26, 30, 46), Glare = 0, Haze = 1.6 })
	World.haze = haze -- у лісі за воротами Yard робить туман густішим
	night = Fx.make("ColorCorrectionEffect", { Name = "NightVision", Saturation = -1, Contrast = 0.25, TintColor = C(120, 255, 140), Enabled = false }, Lighting)
	loops.LobbyMusic = Sfx.loop("LobbyMusic", 0)
	loops.Ambience = Sfx.loop("Ambience", 0)
	loops.Drone = Sfx.loop("Drone", 0)
	loops.Heartbeat = Sfx.loop("Heartbeat", 0)
	loops.ChaseDrone = Sfx.loop("ChaseDrone", 0, 1.3)
	player:GetAttributeChangedSignal("InMatch"):Connect(applyMood)
	player:GetAttributeChangedSignal("Film"):Connect(applyMood)
	for _, name in { "Calm", "Arrive", "Outside" } do
		workspace:GetAttributeChangedSignal(name):Connect(applyMood)
	end
	applyMood()

	Net.onClient("Travel", travel)
	Net.onClient("Event", function(name, pos)
		local fn = EVENTS[name]
		if fn then
			fn(pos)
		end
		if World.onEvent then
			World.onEvent(name, pos)
		end
	end)

	local lampAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		updateMonster(dt, now)
		house(now)
		lampAcc += dt
		if lampAcc > 0.05 then
			lampAcc = 0
			updateLamps(now)
		end
		local alive = Controls.playing()
		local near = if alive then math.clamp(1 - (World.monsterDist - 12) / 62, 0, 1) else 0
		if World.chasing and alive then
			near = math.max(near, 0.6)
		end
		Fx.danger += (near - Fx.danger) * math.min(1, dt * 3)
		hushNow += (math.max(World.hush, World.visit) - hushNow) * math.min(1, dt * 1.5)
		Controls.flicker = math.max(math.clamp(1 - (World.monsterDist - 10) / 34, 0, 1), hushNow * 0.75)
		if player:GetAttribute("InMatch") then
			if World.out ~= outdoors() then
				applyMood() -- переступили поріг лікарні
			end
			loops.Ambience.Volume = (if World.out then 0.08 else 0.5) * (1 - hushNow)
			loops.Drone.Volume = if workspace:GetAttribute("Calm") then 0 else 0.3 * (1 - hushNow)
		end
		loops.Heartbeat.Volume = Fx.danger * 1.6
		loops.Heartbeat.PlaybackSpeed = 0.75 + Fx.danger * 0.75
		local chaseVol = if World.chasing and alive then 0.9 else 0
		loops.ChaseDrone.Volume += (chaseVol - loops.ChaseDrone.Volume) * math.min(1, dt * 2)
		if World.chasing and alive and World.monsterDist < 28 then
			Fx.shake(dt * 0.95)
		end
	end)
end

return World
