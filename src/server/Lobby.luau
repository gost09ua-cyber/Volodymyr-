--!nonstrict
-- Подвір'я лікарні: фонтан, цвинтар, гойдалка, швидка, ліс навколо. Стань на майданчик біля входу, щоб зібрати команду 1–6.
-- Рух і звуки двору (вода, сирена, гроза, вступний проліт камери) робить клієнт: client/Yard.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Net = require(ReplicatedStorage.Shared.Net)
local Story = require(ReplicatedStorage.Shared.Story)
local Props = require(script.Parent.Props)

local Lobby = {}
local pads = {}
local swings = {}
local part = Props.part
local M, C = Enum.Material, Color3.fromRGB
local O = MapData.LOBBY
local PAD = 15
local BRICK, STONE, IRON, ROAD = C(62, 56, 52), C(104, 102, 96), C(26, 26, 28), C(66, 62, 58)

local function at(x, y, z)
	return CFrame.new(O + Vector3.new(x, y, z))
end
-- круглий диск або колона; r — радіус, h — висота
local function disc(folder, name, r, h, cf, color, material, extra)
	local p = part(folder, name, Vector3.new(h, r * 2, r * 2), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, extra)
	p.Shape = Enum.PartType.Cylinder
	return p
end
-- місце, куди можна сісти (підійди — сядеш, стрибок — встанеш)
local function seat(folder, cf, size)
	local s = Instance.new("Seat")
	s.Name = "LobbySeat"
	s.Anchored = true
	s.Size = size or Vector3.new(2, 0.3, 1.8)
	s.CFrame = cf
	s.Transparency = 1
	s.Parent = folder
	return s
end

local function tree(folder, pos)
	local h = math.random(18, 30)
	local yaw = CFrame.new(pos) * CFrame.Angles(0, math.random() * 6, 0)
	part(folder, "Trunk", Vector3.new(1.6, h, 1.6), yaw * CFrame.new(0, h / 2, 0) * CFrame.Angles(0.05, 0, 0.04), C(34, 28, 24), M.Wood)
	for i = 1, 5 do
		local len = math.random(5, 10)
		local cf = yaw * CFrame.new(0, h * (0.4 + i * 0.11), 0) * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(0, 0, 0.6)
		part(folder, "Branch", Vector3.new(len, 0.5, 0.5), cf * CFrame.new(len / 2, 0, 0), C(30, 25, 22), M.Wood, { CanCollide = false })
	end
end

-- ялина за огорожею: темний ліс до самого обрію
local function pine(folder, x, z)
	local h = math.random(26, 46)
	local base = at(x, 0, z) * CFrame.Angles(0, math.random() * 6, 0)
	local tone = C(16 + math.random(0, 8), 24 + math.random(0, 10), 22)
	part(folder, "PineTrunk", Vector3.new(1.4, h * 0.4, 1.4), base * CFrame.new(0, h * 0.2, 0), C(28, 22, 18), M.Wood, { CanCollide = false, CastShadow = false })
	for i = 0, 2 do
		local w = (1 - i * 0.27) * h * 0.4
		local p = part(folder, "Pine", Vector3.new(w, h * 0.42, w), base * CFrame.new(0, h * (0.36 + i * 0.22), 0), tone, M.LeafyGrass, { CanCollide = false, CastShadow = false })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://1033714" -- стандартний конус Roblox
		mesh.Scale = Vector3.new(w * 0.72, h * 0.56, w * 0.72)
		mesh.Parent = p
	end
end

local function fence(folder, cf, length)
	part(folder, "FenceBase", Vector3.new(length, 3.4, 1.8), cf * CFrame.new(0, 1.7, 0), BRICK, M.Brick)
	part(folder, "FenceCap", Vector3.new(length, 0.4, 2.3), cf * CFrame.new(0, 3.6, 0), STONE, M.Limestone)
	for _, y in { 4.6, 9.4 } do
		part(folder, "FenceRail", Vector3.new(length, 0.3, 0.3), cf * CFrame.new(0, y, 0), IRON, M.Metal)
	end
	for i = 0, length // 3 do
		part(folder, "FenceBar", Vector3.new(0.28, 7, 0.28), cf * CFrame.new(-length / 2 + i * 3, 7.2, 0), IRON, M.Metal, { CastShadow = false })
	end
	for i = 0, length // 24 do
		part(folder, "FencePost", Vector3.new(2.6, 12, 2.6), cf * CFrame.new(-length / 2 + i * 24, 6, 0), BRICK, M.Brick)
		part(folder, "FencePostCap", Vector3.new(3.2, 0.7, 3.2), cf * CFrame.new(-length / 2 + i * 24, 12.3, 0), STONE, M.Limestone)
	end
end

-- світ за огорожею: дорога в ліс, ялини, пагорби. Ніякої «коробки»
local function outside(folder)
	part(folder, "Ground", Vector3.new(900, 2, 430), at(0, -1, 62), C(38, 44, 32), M.Grass)
	part(folder, "Road", Vector3.new(18, 0.2, 200), at(0, 0.02, 178), C(44, 42, 42), M.Asphalt)
	for i = 0, 11 do
		part(folder, "RoadMark", Vector3.new(0.5, 0.05, 6), at(0, 0.14, 92 + i * 15), C(120, 116, 100), M.SmoothPlastic, { CastShadow = false })
	end
	for i = 1, 46 do
		local side = if i % 2 == 0 then 1 else -1
		pine(folder, side * math.random(90, 175), -90 + i * 6 + math.random(-6, 6))
	end
	for i = 1, 30 do
		local side = if i % 2 == 0 then 1 else -1
		pine(folder, side * math.random(18, 80), 96 + i * 5 + math.random(-4, 4))
	end
	for _, h in { { -230, 60, 150 }, { 240, 20, 170 }, { -140, 250, 140 }, { 150, 255, 160 }, { 0, 272, 150 } } do
		part(folder, "Hill", Vector3.new(h[3], h[3] * 0.62, h[3] * 0.5), at(h[1], -8, h[2]), C(20, 26, 26), M.Grass, { Shape = Enum.PartType.Ball, CanCollide = false, CastShadow = false })
	end
end

local function gates(folder)
	for _, side in { -1, 1 } do
		fence(folder, at(side * 45, 0, 78), 58)
		fence(folder, at(side * 74, 0, 4) * CFrame.Angles(0, math.pi / 2, 0), 150)
		part(folder, "Pillar", Vector3.new(5, 19, 5), at(side * 13.5, 9.5, 78), BRICK, M.Brick)
		part(folder, "PillarCap", Vector3.new(6.4, 1, 6.4), at(side * 13.5, 19.4, 78), STONE, M.Limestone)
		local lamp = part(folder, "PillarLamp", Vector3.new(2, 2.6, 2), at(side * 13.5, 21.2, 78), C(255, 190, 110), M.Neon)
		Props.light(lamp, C(255, 170, 90), 34, 1.6)
		CollectionService:AddTag(lamp, "YardLamp")
		-- стулка воріт: клієнт відчиняє її під час прольоту камери
		local leaf = Instance.new("Model")
		leaf.Name = if side < 0 then "GateL" else "GateR"
		local hinge = part(leaf, "Hinge", Vector3.new(0.6, 14, 0.6), at(side * 11, 7.4, 78), IRON, M.Metal)
		leaf.PrimaryPart = hinge
		for k = 1, 7 do
			local x = side * (11 - k * 1.5)
			part(leaf, "Bar", Vector3.new(0.35, 12 + k * 0.5, 0.35), at(x, 6.6 + k * 0.25, 78), IRON, M.Metal)
			part(leaf, "Spike", Vector3.new(0.6, 0.6, 0.6), at(x, 13 + k * 0.5, 78) * CFrame.Angles(0.8, 0, 0.8), IRON, M.Metal)
		end
		for _, y in { 1.6, 7, 11.6 } do
			part(leaf, "Rail", Vector3.new(11, 0.5, 0.5), at(side * 5.5, y, 78), IRON, M.Metal)
		end
		leaf.Parent = folder
	end
	part(folder, "Arch", Vector3.new(24, 0.5, 0.5), at(0, 18, 78), IRON, M.Metal)
	local sign = part(folder, "ArchSign", Vector3.new(18, 3, 0.4), at(0, 19.8, 78), C(16, 14, 14), M.Metal)
	Props.text(sign, Enum.NormalId.Front, "ТИХА ГАВАНЬ", C(200, 188, 150))
	Props.text(sign, Enum.NormalId.Back, "ТИХА ГАВАНЬ", C(200, 188, 150))
end

local function splash(p, rate, speed, size, spread)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Water"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(C(190, 225, 235))
	e.Transparency = NumberSequence.new(0.45, 0.9)
	e.Size = NumberSequence.new(size, size * 0.6)
	e.Lifetime = NumberRange.new(0.6, 0.8)
	e.Rate = rate
	e.Speed = NumberRange.new(speed * 0.8, speed)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, -34, 0)
	e.LightInfluence = 0.6
	e.Parent = p
	return e
end

-- триярусний кам'яний фонтан: вода падає з чаші в чашу, підсвічена зсередини, нагорі сидить крук
local function fountain(folder)
	local O2 = at(0, 0, 16)
	disc(folder, "Plaza", 26, 0.24, O2 * CFrame.new(0, 0.05, 0), ROAD, M.Cobblestone)
	disc(folder, "PlazaRing", 27, 0.2, O2 * CFrame.new(0, 0.04, 0), STONE, M.Limestone)
	for i = 0, 15 do
		local cf = O2 * CFrame.Angles(0, i / 16 * math.pi * 2, 0) * CFrame.new(0, 0, -9.6)
		part(folder, "Rim", Vector3.new(4, 2.4, 1.2), cf * CFrame.new(0, 1.2, 0), STONE, M.Limestone)
		part(folder, "RimCap", Vector3.new(4.3, 0.5, 2), cf * CFrame.new(0, 2.6, 0), C(124, 120, 112), M.Limestone)
	end
	disc(folder, "Bottom", 9.4, 0.4, O2 * CFrame.new(0, 0.4, 0), C(30, 44, 46), M.Limestone)
	local function water(r, y)
		local w = disc(folder, "WaterTop", r, 0.12, O2 * CFrame.new(0, y, 0), C(70, 130, 140), M.Glass, { Transparency = 0.35, Reflectance = 0.12, CanCollide = false, CastShadow = false })
		CollectionService:AddTag(w, "YardWater")
	end
	water(9.2, 2)
	-- колона й чаші: кожна чаша з двох шарів, щоб мала форму, а не була пласким млинцем
	disc(folder, "Foot", 2.6, 1.6, O2 * CFrame.new(0, 1.2, 0), STONE, M.Limestone)
	disc(folder, "Column", 1.3, 5, O2 * CFrame.new(0, 4, 0), C(118, 114, 106), M.Limestone)
	disc(folder, "BowlUnder", 3.2, 0.7, O2 * CFrame.new(0, 6.3, 0), STONE, M.Limestone)
	disc(folder, "Bowl", 5, 0.8, O2 * CFrame.new(0, 7, 0), C(124, 120, 112), M.Limestone)
	water(4.6, 7.42)
	disc(folder, "Column", 0.8, 3.6, O2 * CFrame.new(0, 9, 0), C(118, 114, 106), M.Limestone)
	disc(folder, "BowlUnder", 1.6, 0.5, O2 * CFrame.new(0, 10.6, 0), STONE, M.Limestone)
	disc(folder, "Bowl", 2.6, 0.6, O2 * CFrame.new(0, 11.1, 0), C(124, 120, 112), M.Limestone)
	water(2.3, 11.42)
	disc(folder, "Finial", 0.5, 1.6, O2 * CFrame.new(0, 12, 0), STONE, M.Limestone)
	-- падіння води: навколо кожної чаші точки, з яких ллється
	for _, b in { { 4.9, 7.3, 14 }, { 2.5, 11.3, 9 } } do
		for i = 1, b[3] do
			local spot = part(folder, "Spout", Vector3.new(0.6, 0.1, 0.3), O2 * CFrame.Angles(0, i / b[3] * math.pi * 2, 0) * CFrame.new(0, b[2], -b[1]) * CFrame.Angles(-math.pi / 2, 0, 0), STONE, M.Limestone, { Transparency = 1, CanCollide = false, CanQuery = false })
			splash(spot, 16, 2.4, 0.55, 6)
		end
	end
	local jet = part(folder, "Jet", Vector3.new(0.4, 0.1, 0.4), O2 * CFrame.new(0, 12.9, 0), STONE, M.Limestone, { Transparency = 1, CanCollide = false, CanQuery = false })
	splash(jet, 46, 11, 0.5, 12)
	for i = 0, 3 do
		local glow = part(folder, "PoolLight", Vector3.new(0.8, 0.3, 0.8), O2 * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 1.2, -6.5), C(150, 230, 240), M.Neon, { CanCollide = false })
		Props.light(glow, C(110, 210, 230), 16, 1.7)
		CollectionService:AddTag(glow, "YardPoolLight")
	end
	-- крук
	local crow = O2 * CFrame.new(1.9, 11.5, 1) * CFrame.Angles(0, 2.6, 0)
	local BLACK = C(12, 12, 14)
	part(folder, "CrowBody", Vector3.new(0.7, 0.8, 1.5), crow * CFrame.new(0, 0.7, 0) * CFrame.Angles(0.5, 0, 0), BLACK, M.Slate, { Shape = Enum.PartType.Ball, CanCollide = false })
	part(folder, "CrowBack", Vector3.new(0.6, 0.45, 1.7), crow * CFrame.new(0, 0.75, 0.3) * CFrame.Angles(0.5, 0, 0), BLACK, M.Slate, { CanCollide = false })
	part(folder, "CrowHead", Vector3.new(0.6, 0.6, 0.6), crow * CFrame.new(0, 1.35, -0.45), BLACK, M.Slate, { Shape = Enum.PartType.Ball, CanCollide = false })
	part(folder, "CrowBeak", Vector3.new(0.16, 0.16, 0.6), crow * CFrame.new(0, 1.3, -0.9), C(40, 38, 34), M.Slate, { CanCollide = false })
	for _, x in { -0.2, 0.2 } do
		part(folder, "CrowEye", Vector3.new(0.1, 0.1, 0.1), crow * CFrame.new(x, 1.45, -0.7), C(255, 40, 30), M.Neon, { CanCollide = false })
	end
	-- лавки навколо, обличчям до фонтана
	for _, a in { 50, 130, 230, 310 } do
		local b = O2 * CFrame.Angles(0, math.rad(a), 0) * CFrame.new(0, 0, 20)
		for k = 0, 2 do
			part(folder, "BenchSeat", Vector3.new(7, 0.25, 0.6), b * CFrame.new(0, 1.9, -0.7 + k * 0.7), C(74, 52, 36), M.WoodPlanks)
			part(folder, "BenchBack", Vector3.new(7, 0.6, 0.2), b * CFrame.new(0, 2.7 + k * 0.75, 1.15 + k * 0.12), C(74, 52, 36), M.WoodPlanks)
		end
		for _, x in { -3, 3 } do
			part(folder, "BenchLeg", Vector3.new(0.4, 1.9, 2.2), b * CFrame.new(x, 0.95, 0), IRON, M.Metal)
			part(folder, "BenchArm", Vector3.new(0.4, 0.3, 2.2), b * CFrame.new(x, 3.1, 0), IRON, M.Metal)
			seat(folder, b * CFrame.new(x / 2, 2.05, 0))
		end
	end
end

local function graves(folder)
	for i = 1, 13 do
		local pos = at(-62 + (i - 1) % 5 * 7, 0, 12 + (i - 1) // 5 * 14)
		if i <= 12 then
			local stone = part(folder, "Grave", Vector3.new(3.4, 4.6, 0.8), pos * CFrame.new(0, 2.1, 0) * CFrame.Angles(math.random(-8, 8) / 100, 0, math.random(-10, 10) / 100), C(78, 80, 78), M.Slate)
			Props.text(stone, Enum.NormalId.Back, Story.Patients[i], C(20, 20, 20))
			part(folder, "Mound", Vector3.new(3.4, 0.7, 6), pos * CFrame.new(0, 0.2, 3.8), C(40, 32, 24), M.Ground)
		else
			local stone = part(folder, "Grave", Vector3.new(3.4, 4.6, 0.8), pos * CFrame.new(0, 2.1, 0), C(110, 112, 108), M.Slate)
			Props.text(stone, Enum.NormalId.Back, "13", C(150, 16, 12))
			part(folder, "Pit", Vector3.new(3.6, 0.1, 6.4), pos * CFrame.new(0, 0.06, 3.8), C(0, 0, 0), M.SmoothPlastic)
			local candle = part(folder, "Candle", Vector3.new(0.4, 0.8, 0.4), pos * CFrame.new(1.4, 0.4, 1), C(255, 170, 80), M.Neon)
			Props.light(candle, C(255, 140, 60), 18, 1.6)
			CollectionService:AddTag(candle, "YardLamp")
		end
	end
end

-- гойдалка справді гойдається: сидіння висить на шарнірі, мотор веде його туди-сюди
local function swing(folder, x, doll)
	local top = at(x, 12.4, 34)
	local bar = part(folder, "SwingPin", Vector3.new(0.4, 0.4, 0.4), top, IRON, M.Metal, { CanCollide = false })
	local m = Instance.new("Model")
	m.Name = "Swing"
	local s = Instance.new("Seat")
	s.Name = "SwingSeat"
	s.Size = Vector3.new(3.4, 0.4, 1.8)
	s.CFrame = at(x, 2.8, 34)
	s.Color, s.Material = C(70, 50, 36), M.WoodPlanks
	s.Disabled = doll
	s.Parent = m
	m.PrimaryPart = s
	local function weld(p)
		p.Anchored, p.CanCollide, p.Massless = false, false, true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = s, p
		w.Parent = p
		return p
	end
	for _, side in { -1.5, 1.5 } do
		weld(part(m, "Chain", Vector3.new(0.14, 9.6, 0.14), at(x + side, 7.7, 34), IRON, M.Metal))
	end
	if doll then
		weld(part(m, "DollBody", Vector3.new(1.2, 1.8, 0.8), at(x, 3.9, 34), C(120, 40, 44), M.Fabric))
		weld(part(m, "DollSkirt", Vector3.new(1.7, 0.7, 1.5), at(x, 3.2, 33.8), C(100, 30, 36), M.Fabric))
		for _, side in { -1, 1 } do
			-- руки тримаються за ланцюги, ноги звисають
			weld(part(m, "DollArm", Vector3.new(0.35, 0.35, 1.5), at(x + side * 1, 4.6, 34) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.Angles(0.5, 0, 0), C(206, 190, 174), M.SmoothPlastic))
			weld(part(m, "DollHand", Vector3.new(0.45, 0.45, 0.45), at(x + side * 1.5, 5, 34), C(206, 190, 174), M.SmoothPlastic, { Shape = Enum.PartType.Ball }))
			weld(part(m, "DollLeg", Vector3.new(0.4, 0.4, 1.3), at(x + side * 0.35, 3.1, 33), C(206, 190, 174), M.SmoothPlastic))
			weld(part(m, "DollShin", Vector3.new(0.4, 1.4, 0.4), at(x + side * 0.35, 2.5, 32.4), C(206, 190, 174), M.SmoothPlastic))
			weld(part(m, "DollShoe", Vector3.new(0.45, 0.35, 0.8), at(x + side * 0.35, 1.8, 32.2), C(20, 18, 20), M.SmoothPlastic))
			weld(part(m, "DollEye", Vector3.new(0.34, 0.34, 0.2), at(x + side * 0.32, 5.7, 33.35), C(0, 0, 0), M.SmoothPlastic))
		end
		local head = weld(part(m, "DollHead", Vector3.new(1.5, 1.5, 1.5), at(x, 5.6, 34), C(206, 190, 174), M.SmoothPlastic, { Shape = Enum.PartType.Ball }))
		weld(part(m, "DollHair", Vector3.new(1.6, 1.1, 1.3), at(x, 6, 34.25), C(24, 18, 16), M.Fabric))
		weld(part(m, "DollMouth", Vector3.new(0.7, 0.12, 0.2), at(x, 5.2, 33.3) * CFrame.Angles(0, 0, 0.1), C(90, 8, 8), M.SmoothPlastic))
		Props.light(head, C(150, 180, 255), 16, 0.9)
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = bar, s
	a1.Position = Vector3.new(0, 9.6, 0)
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0, hinge.Attachment1 = a0, a1
	hinge.ActuatorType = Enum.ActuatorType.Servo
	hinge.ServoMaxTorque = 1e6
	hinge.AngularSpeed = 4
	hinge.Parent = s
	m.Parent = folder
	table.insert(swings, { seat = s, hinge = hinge, amp = 0, rest = if doll then 13 else 4, t = x })
end

local function playground(folder)
	for _, x in { 34, 58 } do
		for _, tilt in { -0.25, 0.25 } do
			part(folder, "SwingLeg", Vector3.new(0.6, 13.4, 0.6), at(x, 6.3, 34) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, 0, 0), C(120, 44, 36), M.CorrodedMetal)
		end
	end
	part(folder, "SwingTop", Vector3.new(25, 0.7, 0.7), at(46, 12.7, 34), C(120, 44, 36), M.CorrodedMetal)
	swing(folder, 40.5, false)
	swing(folder, 51.5, true)
	part(folder, "Sand", Vector3.new(32, 0.2, 20), at(46, 0.06, 34), C(84, 74, 56), M.Sand)
	part(folder, "Slide", Vector3.new(3, 0.4, 13), at(60, 4, 58) * CFrame.Angles(0.55, 0, 0), C(80, 90, 96), M.Metal)
	part(folder, "SlideTower", Vector3.new(3.4, 7.4, 3), at(60, 3.7, 51), C(90, 44, 36), M.CorrodedMetal)
end

-- швидка: можна зайти ззаду, сісти поруч із ношами або за кермо
local function ambulance(folder)
	local car = at(48, 0, -4) * CFrame.Angles(0, -0.85, 0)
	local WHITE, RED = C(112, 112, 106), C(130, 20, 18)
	local function p(name, x, y, z, sx, sy, sz, color, material, extra)
		return part(folder, name, Vector3.new(sx, sy, sz), car * CFrame.new(x, y, z), color, material, extra)
	end
	p("VanFloor", 0, 2, 2, 9.4, 0.5, 18, C(70, 74, 76), M.DiamondPlate)
	p("VanRoof", 0, 10.6, 2.6, 9.6, 0.4, 16.8, WHITE, M.Metal)
	for _, s in { -1, 1 } do
		p("VanSide", s * 4.7, 6.3, 3.2, 0.3, 8.4, 15.6, WHITE, M.Metal)
		p("VanStripe", s * 4.88, 5, 3.2, 0.1, 1.1, 15.6, RED, M.SmoothPlastic)
		local name = p("VanName", s * 4.9, 7.6, 4.4, 0.1, 1.8, 9, WHITE, M.Metal)
		Props.text(name, if s > 0 then Enum.NormalId.Right else Enum.NormalId.Left, "AMBULANCE", RED)
		-- розчинені задні двері
		p("VanDoor", s * 6.6, 6.3, 11.6, 4.2, 8, 0.3, WHITE, M.Metal)
		p("VanDoorGlass", s * 6.6, 8, 11.8, 2.4, 2, 0.1, C(20, 26, 30), M.Glass)
		p("CabSide", s * 4.6, 4, -6.6, 0.3, 4, 5, WHITE, M.Metal)
		p("CabPost", s * 4.5, 8, -8.2, 0.4, 4.6, 0.4, WHITE, M.Metal)
		p("Headlight", s * 3.4, 3.6, -12.4, 1.4, 0.9, 0.2, C(255, 226, 170), M.Neon)
		p("Mirror", s * 5.6, 6.6, -8, 1.2, 1.4, 0.3, IRON, M.Metal)
		p("Tail", s * 4.2, 3.4, 11.1, 0.7, 1.2, 0.2, C(200, 20, 16), M.Neon)
		for _, z in { -7.6, 7 } do
			p("Tyre", s * 4.6, 1.7, z, 1.3, 3.4, 3.4, C(16, 16, 16), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
			p("Rim", s * 5.3, 1.7, z, 0.1, 1.7, 1.7, C(110, 110, 108), M.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
	p("CabFloor", 0, 2, -8.6, 9.4, 0.5, 5, IRON, M.Metal)
	p("Hood", 0, 3.8, -10.6, 9.2, 3.2, 3.6, WHITE, M.Metal)
	p("Grille", 0, 3.2, -12.45, 4.6, 1.4, 0.2, IRON, M.DiamondPlate)
	p("Bumper", 0, 2, -12.6, 9.8, 0.9, 0.7, C(60, 62, 64), M.Metal)
	p("Dash", 0, 5, -8.6, 8.8, 1, 1, C(30, 30, 32), M.SmoothPlastic)
	p("Wheel", -2.2, 5.8, -7.9, 0.2, 1.9, 1.9, C(20, 20, 20), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CanCollide = false }).CFrame *= CFrame.Angles(0, math.pi / 2, 0)
	part(folder, "Windshield", Vector3.new(8.8, 4.2, 0.2), car * CFrame.new(0, 7.8, -8.1) * CFrame.Angles(-0.16, 0, 0), C(40, 54, 60), M.Glass, { Transparency = 0.55 })
	p("CabRoof", 0, 10.4, -6.6, 9.2, 0.4, 3.4, WHITE, M.Metal)
	for _, x in { -2.2, 2.2 } do
		p("CabSeat", x, 3.2, -5, 2.6, 1.6, 2.2, C(40, 42, 46), M.Fabric)
		p("CabSeatBack", x, 5.4, -3.8, 2.6, 3, 0.4, C(40, 42, 46), M.Fabric)
		seat(folder, car * CFrame.new(x, 4.1, -5.1))
	end
	-- салон
	p("Bench", 3.5, 3.1, 4, 2, 1.7, 8, C(50, 78, 74), M.Fabric)
	for _, z in { 2, 5.6 } do
		seat(folder, car * CFrame.new(3.4, 4.05, z) * CFrame.Angles(0, math.pi / 2, 0))
	end
	p("Stretcher", -2.4, 4, 4, 3, 0.4, 7.4, C(150, 150, 146), M.Fabric)
	p("StretcherStain", -2.2, 4.22, 3.4, 1.8, 0.06, 2.4, C(86, 10, 8), M.Fabric)
	p("Pillow", -2.4, 4.4, 1.2, 2.2, 0.5, 1.4, C(170, 168, 160), M.Fabric)
	for _, z in { 1, 7 } do
		p("StretcherLeg", -2.4, 3, z, 2.4, 1.8, 0.2, C(120, 122, 124), M.Metal)
	end
	p("Cabinet", -3.9, 8.6, 3, 1.2, 2, 8, C(120, 126, 124), M.Metal)
	local screen = p("Monitor", 0, 7.6, -3.3, 2, 1.4, 0.3, C(40, 200, 90), M.Neon)
	CollectionService:AddTag(screen, "YardLamp")
	Props.light(screen, C(80, 255, 140), 10, 1)
	local lamp = p("CabinLamp", 0, 10.3, 4, 1.2, 0.2, 4, C(230, 240, 240), M.Neon)
	Props.light(lamp, C(200, 220, 225), 13, 0.5)
	lamp:SetAttribute("Base", 0.5)
	CollectionService:AddTag(lamp, "YardLamp")
	p("Step", 0, 1, 11.8, 6, 0.4, 1.6, IRON, M.DiamondPlate)
	for k, x in { -2.4, 2.4 } do
		local col = if k == 1 then C(255, 30, 24) else C(40, 90, 255)
		local siren = p("Siren", x, 11.1, -5.6, 2.6, 0.7, 1.2, col, M.Neon)
		Props.light(siren, col, 28, 1.6)
		siren:SetAttribute("Phase", k)
		CollectionService:AddTag(siren, "YardSiren")
	end
end

local function facade(folder)
	part(folder, "Facade", Vector3.new(150, 46, 8), at(0, 23, -68), BRICK, M.Brick)
	part(folder, "Roof", Vector3.new(156, 3, 14), at(0, 47, -68), C(30, 28, 28), M.Slate)
	part(folder, "Plinth", Vector3.new(150.6, 3, 9), at(0, 1.5, -68), STONE, M.Limestone)
	for _, y in { 15.5, 28.5 } do
		part(folder, "Cornice", Vector3.new(150.4, 0.8, 9), at(0, y, -68), STONE, M.Limestone)
	end
	-- вежі по боках виступають над дахом
	for _, side in { -1, 1 } do
		part(folder, "Tower", Vector3.new(24, 62, 18), at(side * 82, 31, -68), C(56, 50, 48), M.Brick)
		part(folder, "TowerCap", Vector3.new(27, 2.4, 21), at(side * 82, 63, -68), C(30, 28, 28), M.Slate)
		for k = 0, 3 do
			part(folder, "Window", Vector3.new(6, 8, 0.4), at(side * 82, 10 + k * 14, -58.9), C(10, 12, 16), M.Glass)
			part(folder, "Sill", Vector3.new(7.4, 0.6, 1), at(side * 82, 5.7 + k * 14, -58.6), STONE, M.Limestone)
		end
	end
	for fx = -4, 4 do
		for fy = 0, 2 do
			if not (math.abs(fx) <= 0 and fy == 0) then
				local lit = (fx == 3 and fy == 2)
				local y = 9 + fy * 13
				local win = part(folder, "Window", Vector3.new(7, 8, 0.4), at(fx * 16, y, -63.9), if lit then C(150, 20, 14) else C(10, 12, 16), if lit then M.Neon else M.Glass)
				part(folder, "Bar", Vector3.new(0.4, 8, 0.6), at(fx * 16, y, -63.7), C(24, 24, 24), M.Metal)
				part(folder, "Bar", Vector3.new(7, 0.4, 0.6), at(fx * 16, y, -63.7), C(24, 24, 24), M.Metal)
				part(folder, "Sill", Vector3.new(8.4, 0.6, 1.2), at(fx * 16, y - 4.3, -63.6), STONE, M.Limestone)
				if lit then
					Props.light(win, C(255, 30, 20), 30, 2)
					-- силует у вікні: клієнт інколи його рухає
					local s = Instance.new("Model")
					s.Name = "Watcher"
					local body = part(s, "Silhouette", Vector3.new(1.3, 5, 0.3), at(fx * 16 + 1.5, 7.6 + fy * 13, -63.6), C(0, 0, 0), M.SmoothPlastic)
					part(s, "SilhouetteHead", Vector3.new(1.3, 1.6, 0.3), at(fx * 16 + 1.5, 10.8 + fy * 13, -63.6), C(0, 0, 0), M.SmoothPlastic)
					s.PrimaryPart = body
					s.Parent = folder
				end
			end
		end
	end
	-- ґанок із колонами
	part(folder, "MainDoor", Vector3.new(12, 14, 0.6), at(0, 7, -63.8), C(40, 30, 26), M.WoodPlanks)
	part(folder, "DoorGap", Vector3.new(0.3, 14, 0.7), at(0, 7, -63.7), C(6, 6, 6), M.SmoothPlastic)
	for k = 0, 2 do
		part(folder, "PorchStep", Vector3.new(24 - k * 2, 0.6, 9 - k * 2), at(0, 0.3 + k * 0.6, -60 - k), STONE, M.Limestone)
	end
	for _, x in { -9, 9 } do
		disc(folder, "PorchColumn", 1.1, 15, at(x, 8.6, -58.5), C(124, 120, 112), M.Limestone)
	end
	part(folder, "PorchRoof", Vector3.new(24, 1.6, 9), at(0, 16.6, -60), STONE, M.Limestone)
	local lamp = part(folder, "PorchLamp", Vector3.new(1.4, 1.6, 1.4), at(0, 14.8, -59), C(255, 190, 110), M.Neon)
	Props.light(lamp, C(255, 170, 90), 28, 1.6)
	CollectionService:AddTag(lamp, "YardLamp")
	local sign = part(folder, "Sign", Vector3.new(46, 9, 0.6), at(0, 41, -63.4), C(16, 14, 14), M.Metal)
	Props.text(sign, Enum.NormalId.Back, Config.Title, C(210, 30, 24))
	Props.light(sign, C(255, 40, 30), 34, 1)
end

-- бруківка від воріт повз фонтан і до кожного майданчика
local function roads(folder)
	local function road(w, l, x, z, y)
		part(folder, "Path", Vector3.new(w, 0.2, l), at(x, y or 0.02, z), ROAD, M.Cobblestone)
		for _, side in { -1, 1 } do
			if l > w then
				part(folder, "Curb", Vector3.new(0.6, 0.4, l), at(x + side * (w / 2 + 0.3), 0.1, z), STONE, M.Limestone)
			end
		end
	end
	road(14, 36, 0, 60)
	road(14, 10, 0, -12.5, 0.03)
	part(folder, "Path", Vector3.new(96, 0.2, 13.4), at(0, 0.035, -23.7), ROAD, M.Cobblestone)
	part(folder, "Curb", Vector3.new(41, 0.4, 0.6), at(-27.5, 0.1, -16.7), STONE, M.Limestone)
	part(folder, "Curb", Vector3.new(41, 0.4, 0.6), at(27.5, 0.1, -16.7), STONE, M.Limestone)
end

-- ТАБЛИЦЯ НАЙКРАЩИХ: великий дерев'яний стенд біля дороги праворуч від входу, обличчям до дороги. Не заступає ні швидкої, ні гойдалки
local rows, empty = {}, nil
local function text(parent, name, str, x, y, w, h, color, left)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	t.Font = Enum.Font.Oswald
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = str
	if left then
		t.TextXAlignment = Enum.TextXAlignment.Left
	end
	t.Parent = parent
	return t
end
local function topBoard(folder)
	local cf = at(14, 0, 60.5) * CFrame.Angles(0, -1.35, 0)
	for _, x in { -7.4, 7.4 } do
		part(folder, "TopPost", Vector3.new(0.9, 14, 0.9), cf * CFrame.new(x, 7, 0), C(48, 34, 24), M.WoodPlanks)
		part(folder, "TopFoot", Vector3.new(1.8, 1.2, 1.8), cf * CFrame.new(x, 0.6, 0), STONE, M.Limestone)
	end
	part(folder, "TopRoof", Vector3.new(17.4, 0.5, 3.4), cf * CFrame.new(0, 14.2, 0.4) * CFrame.Angles(0.2, 0, 0), C(40, 30, 24), M.WoodPlanks)
	part(folder, "TopFrame", Vector3.new(14.8, 11.4, 0.5), cf * CFrame.new(0, 7.9, -0.1), C(62, 44, 30), M.WoodPlanks)
	local board = part(folder, "TopBoard", Vector3.new(14, 10.6, 0.3), cf * CFrame.new(0, 7.9, 0.15), C(14, 14, 16), M.Fabric)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Top"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Parent = board
	local PAPER, GOLD = C(236, 226, 206), { C(255, 205, 70), C(205, 212, 220), C(214, 140, 84) }
	text(gui, "Title", "НАЙКРАЩІ ГРАВЦІ", 0.05, 0.015, 0.9, 0.1, C(230, 60, 46))
	empty = text(gui, "Empty", "Стань першим у таблиці!", 0.1, 0.4, 0.8, 0.09, PAPER)
	for i = 1, 10 do
		local r = Instance.new("Frame")
		r.Name = "Row" .. i
		r.Position, r.Size = UDim2.fromScale(0.04, 0.125 + (i - 1) * 0.075), UDim2.fromScale(0.92, 0.07)
		r.BackgroundColor3 = C(40, 36, 34)
		r.BackgroundTransparency = if i % 2 == 0 then 1 else 0.45
		r.BorderSizePixel = 0
		r.Visible = false
		r.Parent = gui
		local color = GOLD[i] or PAPER
		text(r, "Place", tostring(i), 0.01, 0.06, 0.07, 0.88, color)
		local face = Instance.new("ImageLabel")
		face.Name = "Face"
		face.BackgroundTransparency = 1
		face.Position, face.Size = UDim2.fromScale(0.1, 0.03), UDim2.fromScale(0.94, 0.94)
		face.SizeConstraint = Enum.SizeConstraint.RelativeYY
		face.Parent = r
		text(r, "Who", "", 0.19, 0.06, 0.6, 0.88, color, true)
		text(r, "Points", "", 0.8, 0.06, 0.18, 0.88, color)
		rows[i] = r
	end
	-- як заробити статус
	for i, d in Config.Difficulty do
		text(gui, "Rank" .. i, `{Config.Statuses[i + 1]} · {d.Name} · +{d.Points}`, 0.02 + (i - 1) * 0.325, 0.905, 0.31, 0.06, C(180, 172, 156))
	end
	local lamp = part(folder, "TopLamp", Vector3.new(1.2, 0.5, 1.2), cf * CFrame.new(0, 13.5, 1.2), C(255, 190, 110), M.Neon)
	Props.light(lamp, C(255, 180, 100), 16, 0.7)
end
local function setTop(list)
	empty.Visible = #list == 0
	for i, r in rows do
		local row = list[i]
		r.Visible = row ~= nil
		if row then
			r.Who.Text = row.name
			r.Points.Text = tostring(row.points)
			r.Face.Image = `rbxthumb://type=AvatarHeadShot&id={row.id}&w=60&h=60`
		end
	end
end
-- top() -> список або nil, якщо сховище зараз не відповідає
function Lobby.showTop(top)
	task.spawn(function()
		while true do
			local list = top()
			if list then
				setTop(list)
			end
			task.wait(60)
		end
	end)
end

local function buildPads(folder)
	for i = 1, Config.PadCount do
		local x = (i - (Config.PadCount + 1) / 2) * 24
		local pos = O + Vector3.new(x, 0.15, -38)
		local cf = CFrame.new(pos)
		-- суцільна кам'яна плита (трави крізь неї не видно) з червоною світляною рамкою
		part(folder, "PadBase", Vector3.new(PAD + 1.4, 0.5, PAD + 1.4), cf * CFrame.new(0, -0.05, 0), C(84, 80, 76), M.Limestone)
		local floor = part(folder, "Pad", Vector3.new(PAD - 1.2, 0.2, PAD - 1.2), cf * CFrame.new(0, 0.24, 0), C(44, 40, 40), M.Slate)
		local number = Props.text(floor, Enum.NormalId.Top, tostring(i), C(230, 60, 46))
		number.Rotation = -90 -- щоб цифру читали, підходячи від фонтана
		number.Parent.LightInfluence = 0
		local strips = {}
		for k = 0, 3 do
			local s = part(folder, "PadGlow", Vector3.new(PAD, 0.24, 0.5), cf * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0.26, PAD / 2 - 0.3), C(170, 26, 20), M.Neon)
			table.insert(strips, s)
		end
		local light = Props.light(floor, C(255, 50, 40), 18, 1.2)
		-- навіс на двох стовпах, під ним табло й ліхтар
		for _, sx in { -PAD / 2, PAD / 2 } do
			part(folder, "GatePost", Vector3.new(1, 13, 1), cf * CFrame.new(sx, 6.5, -PAD / 2), IRON, M.Metal)
			part(folder, "GateFoot", Vector3.new(2, 1.6, 2), cf * CFrame.new(sx, 0.8, -PAD / 2), STONE, M.Limestone)
		end
		part(folder, "PadRoof", Vector3.new(PAD + 4, 0.5, 6), cf * CFrame.new(0, 15.2, -PAD / 2 + 1.6) * CFrame.Angles(0.24, 0, 0), C(34, 30, 30), M.CorrodedMetal)
		local board = part(folder, "Board", Vector3.new(PAD + 1, 5.4, 0.6), cf * CFrame.new(0, 11.4, -PAD / 2), C(16, 16, 18), M.Metal)
		local label = Props.text(board, Enum.NormalId.Back, "", C(236, 226, 206))
		label.Parent.LightInfluence = 0 -- табло світиться, його видно здалеку
		pads[i] = { pos = pos, label = label, members = {}, countdown = nil, strips = strips, light = light, busy = false, diff = Config.DefaultDifficulty }
	end
end

function Lobby.build()
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	outside(folder)
	gates(folder)
	facade(folder)
	roads(folder)
	fountain(folder)
	graves(folder)
	playground(folder)
	ambulance(folder)
	-- невидима межа
	for _, w in { { 0, 75, 160, 1 }, { 0, -62, 160, 1 }, { 71, 0, 1, 180 }, { -71, 0, 1, 180 } } do
		part(folder, "Border", Vector3.new(w[3], 60, w[4]), at(w[1], 30, w[2]), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	-- голі дерева вздовж огорожі, щоб не заступали ні могил, ні майданчика
	for _, p in { { -64, -46 }, { 66, -46 }, { -56, -14 }, { -30, 64 }, { 30, 64 }, { -66, 64 }, { 66, 68 }, { -48, 62 }, { 46, 66 }, { -40, -6 } } do
		tree(folder, O + Vector3.new(p[1] + math.random(-2, 2), 0, p[2] + math.random(-2, 2)))
	end
	-- ліхтарі
	for _, p in { { -11, 50 }, { 11, 50 }, { -24, -4 }, { 24, -4 }, { -50, -20 }, { 28, 24 } } do
		part(folder, "Post", Vector3.new(0.6, 14, 0.6), at(p[1], 7, p[2]), IRON, M.Metal)
		part(folder, "PostFoot", Vector3.new(1.6, 1.4, 1.6), at(p[1], 0.7, p[2]), IRON, M.Metal)
		part(folder, "PostCap", Vector3.new(2.2, 0.4, 2.2), at(p[1], 15.4, p[2]), IRON, M.Metal)
		local bulb = part(folder, "Bulb", Vector3.new(1.3, 1.6, 1.3), at(p[1], 14.5, p[2]), C(255, 190, 110), M.Neon)
		Props.light(bulb, C(255, 170, 90), 38, 1.5)
		CollectionService:AddTag(bulb, "YardLamp")
	end
	-- туман стелиться над травою
	for _, p in { { -44, 30 }, { 44, 14 }, { 0, 100 } } do
		local mist = part(folder, "Mist", Vector3.new(60, 1, 60), at(p[1], 1.5, p[2]), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(C(150, 160, 175))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.93), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(14, 20)
		e.Lifetime = NumberRange.new(9, 13)
		e.Rate = 4
		e.Speed = NumberRange.new(0.6, 1.4)
		e.SpreadAngle = Vector2.new(80, 80)
		e.RotSpeed = NumberRange.new(-8, 8)
		e.LightInfluence = 0.8
		e.Parent = mist
	end

	local spawnAt = Instance.new("SpawnLocation")
	spawnAt.Name = "LobbySpawn"
	spawnAt.Anchored = true
	spawnAt.Size = Vector3.new(14, 0.4, 14)
	spawnAt.CFrame = at(0, 0.2, 58)
	spawnAt.Transparency = 1
	spawnAt.CanCollide = false
	spawnAt.Neutral = true
	spawnAt.Duration = 0
	spawnAt.Parent = folder

	buildPads(folder)
	topBoard(folder)
	folder.Parent = workspace
	-- гойдалка: порожня ледь хитається, з лялькою гойдається сама, а гравець розгойдується дужче й дужче
	RunService.Heartbeat:Connect(function(dt)
		for _, s in swings do
			s.t += dt
			local want = if s.seat.Occupant then 42 else s.rest
			s.amp += (want - s.amp) * math.min(1, dt * 0.35)
			s.hinge.TargetAngle = math.sin(s.t * 1.85) * s.amp
		end
	end)
	return folder
end

local function inPad(pad, pos)
	return math.abs(pos.X - pad.pos.X) < PAD / 2 and math.abs(pos.Z - pad.pos.Z) < PAD / 2 and pos.Y < pad.pos.Y + 12
end

-- launch(players, difficulty) -> success, message
function Lobby.start(launch)
	Net.onServer("SetDifficulty", 3, 4, function(player, level)
		if type(level) ~= "number" or not Config.Difficulty[level] then
			return
		end
		for _, pad in pads do
			if table.find(pad.members, player) and not pad.busy then
				pad.diff = level
			end
		end
	end)
	Net.onServer("StartNow", 1, 2, function(player)
		for _, pad in pads do
			if table.find(pad.members, player) and pad.countdown and pad.countdown > Config.StartNowCountdown then
				pad.countdown = Config.StartNowCountdown
			end
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local claimed = {}
		for i, pad in pads do
			if not pad.busy then
				local members = {}
				for _, player in Players:GetPlayers() do
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root and not claimed[player] and not player:GetAttribute("InMatch") and inPad(pad, root.Position) and #members < Config.MaxParty then
						table.insert(members, player)
						claimed[player] = true
						player:SetAttribute("Pad", i)
						player:SetAttribute("PadDiff", pad.diff)
					end
				end
				pad.members = members
				if #members == 0 then
					pad.countdown = nil
					pad.diff = Config.DefaultDifficulty
				else
					pad.countdown = (pad.countdown or Config.PadCountdown) - step
					if #members >= Config.MaxParty then
						pad.countdown = math.min(pad.countdown, 5)
					end
				end
				if pad.countdown and pad.countdown <= 0 then
					pad.busy = true
					pad.label.Text = "ВХОДИМО..."
					local party = table.clone(members)
					task.spawn(function()
						local ok, err = launch(party, pad.diff)
						if not ok then
							for _, p in party do
								Net.send(p, "Msg", err or "Не вдалося почати гру, спробуй ще раз", "bad")
							end
						end
						pad.countdown = nil
						task.wait(4)
						pad.busy = false
					end)
				else
					local text = string.rep("● ", #members) .. string.rep("○ ", Config.MaxParty - #members) .. `\n{#members}/{Config.MaxParty} ГРАВЦІВ`
					if pad.countdown then
						text ..= `\n{Config.Difficulty[pad.diff].Name} · СТАРТ: {math.ceil(pad.countdown)}`
					end
					if pad.label.Text ~= text then
						pad.label.Text = text
					end
					-- рамка: червона — вільно, бурштинова — збирається команда, біла блимає перед стартом
					local color = if not pad.countdown then C(170, 26, 20) elseif pad.countdown > 5 or pad.countdown % 0.6 > 0.3 then C(255, 150, 40) else C(255, 240, 220)
					if pad.color ~= color then
						pad.color, pad.light.Color = color, color
						for _, s in pad.strips do
							s.Color = color
						end
					end
				end
			end
		end
		for _, player in Players:GetPlayers() do
			if not claimed[player] and player:GetAttribute("Pad") then
				player:SetAttribute("Pad", nil)
			end
		end
	end)
end

return Lobby
