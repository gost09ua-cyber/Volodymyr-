--!nonstrict
-- Подвір'я лікарні: фонтан, цвинтар, гойдалка, швидка. За воротами безкінечний ліс (Forest), а в лікарню можна зайти (Front):
-- у залі приймальні чотири ліфти, стань у кабіну, щоб зібрати команду 1–6. Рух і звуки двору робить клієнт: client/Yard.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Net = require(ReplicatedStorage.Shared.Net)
local Story = require(ReplicatedStorage.Shared.Story)
local Props = require(script.Parent.Props)
local Forest = require(script.Parent.Forest)
local Front = require(script.Parent.Front)

local Lobby = {}
local pads = {}
local swings = {}
local part = Props.part
local M, C = Enum.Material, Color3.fromRGB
local O = MapData.LOBBY
local PAD = 13 -- розмір кабіни ліфта
local BRICK, STONE, IRON, ROAD = C(74, 60, 54), C(104, 102, 96), C(26, 26, 28), C(92, 88, 82)
local WET = { MaterialVariant = "Flagstone Puddle MV" }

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

local function gates(folder)
	for _, side in { -1, 1 } do
		fence(folder, at(side * 45, 0, 78), 58)
		fence(folder, at(side * 74, 0, 4) * CFrame.Angles(0, math.pi / 2, 0), 150)
		part(folder, "Pillar", Vector3.new(5, 19, 5), at(side * 13.5, 9.5, 78), BRICK, M.Brick)
		part(folder, "PillarCap", Vector3.new(6.4, 1, 6.4), at(side * 13.5, 19.4, 78), STONE, M.Limestone)
		local lamp = part(folder, "PillarLamp", Vector3.new(2, 2.6, 2), at(side * 13.5, 21.2, 78), C(255, 190, 110), M.Neon)
		Props.light(lamp, C(255, 170, 90), 30, 0.9)
		lamp:SetAttribute("Reach", 84)
		CollectionService:AddTag(lamp, "RoadLamp")
		-- ворота розчинені, стулки ледь гойдаються на вітрі (клієнт)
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
		leaf:PivotTo(hinge.CFrame * CFrame.Angles(0, side * 1.35, 0))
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
	local O2 = at(-36, 0, -12)
	disc(folder, "Plaza", 17, 0.24, O2 * CFrame.new(0, 0.05, 0), ROAD, M.Salt, WET)
	disc(folder, "PlazaRing", 17.8, 0.2, O2 * CFrame.new(0, 0.04, 0), STONE, M.Limestone)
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
	for _, a in { 0, 135, 225 } do
		local b = O2 * CFrame.Angles(0, math.rad(a), 0) * CFrame.new(0, 0, 14)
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

-- мокра алея від воріт просто до входу й доріжки вбік: до фонтана, могил, гойдалки та швидкої
local function roads(folder)
	local y = 0
	local function road(x1, z1, x2, z2, w)
		local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
		local long = (b - a).Magnitude
		local cf = CFrame.lookAt(O + (a + b) / 2, O + b)
		y += 0.012 -- стики доріжок не мерехтять
		part(folder, "Path", Vector3.new(w, 0.2, long), cf * CFrame.new(0, 0.02 + y, 0), ROAD, M.Salt, WET)
		return cf, long
	end
	local cf, long = road(0, 79, 0, -50, 14)
	for _, side in { -1, 1 } do
		part(folder, "Curb", Vector3.new(0.7, 0.45, long), cf * CFrame.new(side * 7.35, 0.1, 0), STONE, M.Limestone)
	end
	road(-7, -12, -21, -12, 7)
	road(-7, 47, -48, 47, 5)
	road(7, 24, 33, 30, 5)
	road(7, -20, 38, -14, 7)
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
	local cf = at(19, 0, 65) * CFrame.Angles(0, -1.35, 0)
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

-- lite: сервер матчу. Лобі там ніхто не бачить, потрібна лише точка, де з'являються гравці
function Lobby.build(lite)
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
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
	if lite then
		part(folder, "Ground", Vector3.new(60, 2, 60), at(0, -1, 58), C(20, 20, 20), M.Ground)
		folder.Parent = workspace
		return folder
	end
	Forest.build(folder)
	gates(folder)
	roads(folder)
	fountain(folder)
	graves(folder)
	playground(folder)
	ambulance(folder)
	-- невидима межа: вийти можна лише крізь ворота
	for _, w in { { 42, 78, 58, 1 }, { -42, 78, 58, 1 }, { 71, 7, 1, 144 }, { -71, 7, 1, 144 } } do
		part(folder, "Border", Vector3.new(w[3], 60, w[4]), at(w[1], 30, w[2]), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	-- голі дерева вздовж алеї та огорожі
	for i, p in { { -18, 62, 0.36 }, { -18, 33, 0.4 }, { 18, 40, 0.38 }, { 19, 6, 0.42 }, { 20, -36, 0.4 }, { -19, -38, 0.42 }, { -60, -46, 0.46 }, { 60, -46, 0.46 }, { -66, 64, 0.44 }, { 64, 70, 0.4 }, { -64, -30, 0.4 }, { -52, 66, 0.36 } } do
		Forest.place(folder, "Bare", at(p[1], 0, p[2]) * CFrame.Angles(0, i * 2.4, 0), p[3], 1.8)
	end
	for _, p in { { -26, 60, 0.9 }, { 16, 22, 0.8 }, { -14, 24, 0.7 }, { 12, -34, 0.8 }, { -58, -20, 1 }, { 40, 60, 0.9 } } do
		Forest.place(folder, "Leaves", at(p[1], 0, p[2]) * CFrame.Angles(0, p[1], 0), p[3])
	end
	-- ліхтарі вздовж алеї
	for _, z in { 56, 30, 4, -22 } do
		for _, x in { -11, 11 } do
			part(folder, "Post", Vector3.new(0.6, 14, 0.6), at(x, 7, z), IRON, M.Metal)
			part(folder, "PostFoot", Vector3.new(1.6, 1.4, 1.6), at(x, 0.7, z), IRON, M.Metal)
			part(folder, "PostCap", Vector3.new(2.2, 0.4, 2.2), at(x, 15.4, z), IRON, M.Metal)
			local dead = x * z == 330 or x * z == -44 -- два давно перегоріли
			local bulb = part(folder, "Bulb", Vector3.new(1.3, 1.6, 1.3), at(x, 14.5, z), if dead then C(50, 46, 40) else C(255, 190, 110), if dead then M.Glass else M.Neon)
			if not dead then
				Props.light(bulb, C(255, 170, 90), 32, 1)
				bulb:SetAttribute("Base", 1)
				CollectionService:AddTag(bulb, "YardLamp")
			end
		end
	end
	-- туман стелиться над травою
	for _, p in { { -44, 30 }, { 44, 14 }, { 0, 104 } } do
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

	for i, l in Front.build(folder) do
		pads[i] = { pos = l.pos, label = l.label, strips = l.strips, light = l.light, shut = l.shut, members = {}, countdown = nil, busy = false, diff = Config.DefaultDifficulty }
	end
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

-- чи стоїть гравець у кабіні цього ліфта
local function inPad(pad, player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not player.Parent or player:GetAttribute("InMatch") then
		return false
	end
	local rel = root.Position - pad.pos
	return math.abs(rel.X) < PAD / 2 and math.abs(rel.Z) < PAD / 2 and rel.Y < 12
end

-- launch(players, difficulty) -> success, message
function Lobby.start(launch)
	Net.onServer("SetDifficulty", 3, 4, function(player, level)
		if type(level) ~= "number" or not Config.Difficulty[level] then
			return
		end
		for _, pad in pads do
			if pad.members[1] == player and not pad.busy then -- вибирає той, хто зайшов першим
				pad.diff = level
			end
		end
	end)
	Net.onServer("StartNow", 1, 2, function(player)
		for _, pad in pads do
			if pad.members[1] == player and pad.countdown and pad.countdown > Config.StartNowCountdown then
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
				-- у тому порядку, як заходили: members[1] — ведучий, він вибирає складність і починає гру
				local members = {}
				for _, list in { pad.members, Players:GetPlayers() } do
					for _, player in list do
						if not claimed[player] and #members < Config.MaxParty and inPad(pad, player) then
							table.insert(members, player)
							claimed[player] = true
						end
					end
				end
				for _, player in members do
					player:SetAttribute("Pad", i)
					player:SetAttribute("PadDiff", pad.diff)
					player:SetAttribute("PadHost", members[1].UserId)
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
						-- двері зачиняються, кабіна їде вниз (тремтіння й темряву показує клієнт), і аж тоді починається гра
						pad.shut(true)
						for _, p in party do
							p:SetAttribute("Ride", i)
						end
						task.wait(Config.RideTime)
						local ok, err = launch(party, pad.diff)
						for _, p in party do
							p:SetAttribute("Ride", nil)
							if not ok then
								Net.send(p, "Msg", err or "Не вдалося почати гру, спробуй ще раз", "bad")
							end
						end
						pad.countdown = nil
						task.wait(if ok then 4 else 0.5)
						pad.shut(false)
						task.wait(1)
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
				player:SetAttribute("PadHost", nil)
			end
		end
	end)
end

return Lobby
