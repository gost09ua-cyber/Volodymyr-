--!nonstrict
-- ПРИЇЗД: команда сидить у фургоні посеред нічного лісу. Відчинити двері, пройти дорогою до воріт,
-- перетнути подвір'я й самим відчинити лікарню: аж тоді режисер подає струм і починається зйомка.
-- Подвір'я стоїть просто перед справжнім входом, тож заходять своїми ногами. Коли падає темрява, воно зникає:
-- назад дороги вже немає, а телефону легше. Звук, дощ, блискавки й тінь у вікні: client/Arrive.
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Props = require(script.Parent.Props)
local Forest = require(script.Parent.Forest)
local Front = require(script.Parent.Front)

local Arrive = {}
local part, at = Props.part, Forest.at
local M, C, V, A = Enum.Material, Color3.fromRGB, Vector3.new, CFrame.Angles
local BODY, TRIM, DARK, STEEL = C(38, 52, 66), C(150, 44, 36), C(22, 22, 24), C(92, 94, 96)
local SOFT = { CanCollide = false, CastShadow = false }
local ROUND = { Shape = Enum.PartType.Cylinder, CanCollide = false }

local GATE_X, ROAD_Z = MapData.GATE_X, MapData.ROAD_Z
local TILES = 4 -- скільки лісу довкола дороги
-- уздовж дороги z росте від воріт (78) у ліс, тож усе з лобі лягає сюди без змін
local ROAD = CFrame.new(GATE_X + 78, 0, ROAD_Z) * A(0, -math.pi / 2, 0)
local VAN_Z = 178 -- де стоїть фургон (від тієї ж точки)
local SEATS = { V(1.9, 0, 1), V(1.9, 0, -1.9), V(-0.7, 0, 1), V(-0.7, 0, -1.9), V(1.9, 0, 3.6), V(-0.7, 0, 3.6) }

local function group(folder, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = folder
	return m
end

-- ===== ФУРГОН: телевізійна студія на колесах. Перед дивиться у -Z, двері праворуч =====
local function headlight(m, cf)
	local lamp = part(m, "Headlight", V(1.3, 1.1, 0.3), cf, C(255, 244, 214), M.Neon, SOFT)
	local l = Instance.new("SpotLight")
	l.Face, l.Range, l.Angle, l.Brightness, l.Color = Enum.NormalId.Front, 60, 56, 5, C(255, 236, 196)
	l.Parent = lamp
	-- стовп світла в тумані
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = V(0, 0, -0.2), V(0, -1.5, -46)
	a.Parent, b.Parent = lamp, lamp
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Width0, beam.Width1, beam.FaceCamera = 1.2, 17, true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(C(255, 232, 190))
	beam.Transparency = NumberSequence.new(0.86, 1)
	beam.Parent = lamp
	return lamp
end

-- режисер у навушниках сидить спиною до команди й дивиться в монітори
local function director(m, b)
	local cloth, skin = C(44, 48, 44), C(196, 158, 132)
	part(m, "Stool", V(1.9, 0.3, 1.9), b * CFrame.new(0, 3.3, 6.1), DARK, M.Fabric)
	part(m, "StoolLeg", V(0.4, 1.4, 0.4), b * CFrame.new(0, 2.6, 6.1), STEEL, M.Metal, SOFT)
	part(m, "Torso", V(1.9, 2, 1), b * CFrame.new(0, 4.5, 6.1) * A(0.1, 0, 0), cloth, M.Fabric)
	part(m, "Neck", V(0.6, 0.5, 0.6), b * CFrame.new(0, 5.65, 6.2), skin, M.SmoothPlastic, SOFT)
	part(m, "Head", V(1.15, 1.3, 1.15), b * CFrame.new(0, 6.35, 6.3), skin, M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Ball })
	part(m, "Hair", V(1.25, 0.9, 1.1), b * CFrame.new(0, 6.62, 6.12), C(52, 40, 32), M.Fabric, SOFT)
	part(m, "Band", V(1.5, 0.18, 0.3), b * CFrame.new(0, 7.12, 6.25), DARK, M.SmoothPlastic, SOFT)
	for _, s in { -1, 1 } do
		part(m, "Phones", V(0.3, 0.75, 0.7), b * CFrame.new(s * 0.68, 6.4, 6.3), DARK, M.SmoothPlastic, SOFT)
		part(m, "Arm", V(0.5, 0.5, 2), b * CFrame.new(s * 1.05, 4.75, 7) * A(-0.12, s * 0.16, 0), cloth, M.Fabric, SOFT)
		part(m, "Hand", V(0.4, 0.3, 0.5), b * CFrame.new(s * 0.9, 4.75, 8), skin, M.SmoothPlastic, SOFT)
		part(m, "Leg", V(0.65, 0.6, 1.8), b * CFrame.new(s * 0.5, 3.6, 7), C(40, 44, 58), M.Fabric, SOFT)
		part(m, "Shin", V(0.55, 1.6, 0.55), b * CFrame.new(s * 0.5, 2.7, 7.7), C(40, 44, 58), M.Fabric, SOFT)
	end
end

local function studio(m, b)
	-- полиці з магнітофонами вздовж лівої стінки
	for k = 0, 2 do
		part(m, "Rack", V(1.5, 0.15, 9.4), b * CFrame.new(-3.05, 3.2 + k * 1.9, -0.6), STEEL, M.Metal)
		for i = 0, 3 do
			local box = b * CFrame.new(-3.05, 3.85 + k * 1.9, -4.2 + i * 2.4)
			part(m, "Deck", V(1.3, 1.05, 2), box, if (i + k) % 3 == 0 then C(58, 58, 60) else DARK, M.Metal, SOFT)
			for d = 0, 2 do
				part(m, "Led", V(0.05, 0.12, 0.12), box * CFrame.new(0.68, -0.3, -0.7 + d * 0.32), if (i + k + d) % 4 == 0 then C(255, 60, 40) else C(90, 230, 120), M.Neon, SOFT)
			end
			if (i + k) % 2 == 0 then
				for _, z in { -0.05, 0.6 } do -- бобіни
					part(m, "Reel", V(0.08, 0.7, 0.7), box * CFrame.new(0.68, 0.12, z), C(120, 100, 70), M.SmoothPlastic, ROUND)
				end
			end
		end
	end
	part(m, "RackPost", V(0.2, 6.6, 0.2), b * CFrame.new(-2.35, 5.2, 4.1), STEEL, M.Metal, SOFT)
	-- стіл із моніторами: на них сніг
	part(m, "Desk", V(7.2, 0.3, 2.2), b * CFrame.new(0, 4.35, 8.5), C(70, 54, 40), M.WoodPlanks)
	for i = -1, 1 do
		local box = b * CFrame.new(i * 2.3, 5.55, 8.9)
		part(m, "Monitor", V(2.1, 1.9, 1.7), box, C(48, 46, 44), M.Metal)
		local screen = part(m, "VanScreen", V(1.7, 1.4, 0.1), box * CFrame.new(0, 0.05, -0.88), C(120, 132, 140), M.Neon, SOFT)
		CollectionService:AddTag(screen, "VanScreen")
		if i == 0 then
			Props.light(screen, C(160, 196, 230), 11, 1.1)
		end
	end
	part(m, "Mixer", V(3, 0.3, 1), b * CFrame.new(0, 4.62, 7.7) * A(-0.15, 0, 0), DARK, M.Metal, SOFT)
	-- котушка кабелю, штатив і коробки
	part(m, "Drum", V(1.2, 2.4, 2.4), b * CFrame.new(-1, 2.95, -4.6) * A(0, math.pi / 2, 0), C(30, 30, 30), M.SmoothPlastic, ROUND)
	part(m, "Crate", V(1.8, 1.4, 1.6), b * CFrame.new(1.2, 2.6, -4.7), C(96, 74, 50), M.Cardboard, SOFT)
	director(m, b)
	local lamp = part(m, "VanLamp", V(2.6, 0.2, 0.9), b * CFrame.new(0.6, 9.4, 0.6), C(255, 214, 160), M.Neon, SOFT)
	Props.light(lamp, C(255, 196, 130), 15, 1)
end

local function van(folder, b)
	local m = group(folder, "Van")
	local WET = M.Metal
	part(m, "Floor", V(8, 0.4, 19), b * CFrame.new(0, 1.7, 0.5), C(48, 48, 50), M.DiamondPlate)
	part(m, "Roof", V(8.2, 0.4, 17.4), b * CFrame.new(0, 9.8, 1.4), BODY, WET)
	part(m, "Side", V(0.3, 7.7, 16), b * CFrame.new(-3.95, 5.75, 2), BODY, WET)
	part(m, "Side", V(0.3, 7.7, 3.4), b * CFrame.new(3.95, 5.75, -4.3), BODY, WET)
	part(m, "Side", V(0.3, 7.7, 5.4), b * CFrame.new(3.95, 5.75, 7.3), BODY, WET)
	part(m, "Header", V(0.3, 0.7, 7.2), b * CFrame.new(3.95, 9.25, 1), BODY, WET)
	part(m, "Back", V(8.2, 7.7, 0.3), b * CFrame.new(0, 5.75, 10.05), BODY, WET)
	-- кабіна: крізь лобове скло видно дорогу у світлі фар
	part(m, "Divider", V(7.6, 2.8, 0.2), b * CFrame.new(0, 3.3, -5.9), C(58, 56, 52), M.Metal)
	part(m, "Nose", V(8.2, 3.3, 0.5), b * CFrame.new(0, 3.55, -9.1), BODY, WET)
	part(m, "Windshield", V(7.7, 5, 0.15), b * CFrame.new(0, 7.25, -8.15) * A(0.42, 0, 0), C(120, 140, 150), M.Glass, { Transparency = 0.72, CastShadow = false })
	part(m, "Dash", V(7.6, 0.5, 1.6), b * CFrame.new(0, 5, -8.2), DARK, M.SmoothPlastic, SOFT)
	part(m, "Wheel", V(0.15, 1.7, 1.7), b * CFrame.new(-1.9, 5.5, -7.3) * A(0, 0, 0) * A(0.5, math.pi / 2, 0), DARK, M.SmoothPlastic, ROUND)
	for _, s in { -1, 1 } do
		part(m, "CabSide", V(0.3, 3.3, 3.2), b * CFrame.new(s * 3.95, 3.55, -7.5), BODY, WET)
		part(m, "CabGlass", V(0.15, 3.6, 2.4), b * CFrame.new(s * 3.95, 7, -7.1), C(120, 140, 150), M.Glass, { Transparency = 0.7, CastShadow = false })
		part(m, "CabSeat", V(2, 3.2, 0.6), b * CFrame.new(s * 1.9, 4.6, -6.4), C(40, 38, 36), M.Fabric, SOFT)
		part(m, "Mirror", V(0.9, 1.3, 0.3), b * CFrame.new(s * 4.7, 6.8, -8.4), DARK, M.SmoothPlastic, SOFT)
		headlight(m, b * CFrame.new(s * 2.9, 3.5, -9.45))
		local tail = part(m, "TailLight", V(0.8, 1.6, 0.2), b * CFrame.new(s * 3.4, 4, 10.3), C(200, 20, 14), M.Neon, SOFT)
		Props.light(tail, C(255, 30, 20), 14, 0.8)
		for _, z in { -9.4, 10.3 } do -- аварійка блимає (клієнт)
			CollectionService:AddTag(part(m, "Blinker", V(0.6, 0.7, 0.2), b * CFrame.new(s * 3.8, if z < 0 then 2.5 else 2.7, z), C(255, 150, 30), M.Neon, SOFT), "VanBlinker")
		end
		for _, z in { -6.4, 6.6 } do
			part(m, "Tyre", V(1.1, 3.2, 3.2), b * CFrame.new(s * 3.7, 1.55, z), C(18, 18, 18), M.Slate, ROUND)
			part(m, "Hub", V(1.2, 1.5, 1.5), b * CFrame.new(s * 3.72, 1.55, z), STEEL, M.Metal, ROUND)
		end
	end
	part(m, "Bumper", V(8.6, 0.8, 0.6), b * CFrame.new(0, 1.9, -9.5), DARK, M.Metal, SOFT)
	part(m, "Step", V(1.6, 0.4, 7), b * CFrame.new(4.7, 0.75, 1), DARK, M.DiamondPlate)
	-- смуга й назва передачі
	local band = part(m, "Band", V(0.1, 1.9, 15.6), b * CFrame.new(-4.14, 6.6, 2), TRIM, M.Metal, SOFT)
	Props.text(band, Enum.NormalId.Left, "НІЧНИЙ ЕФІР", C(236, 226, 206))
	-- антена й тарілка на даху
	part(m, "Mast", V(0.25, 5, 0.25), b * CFrame.new(-2.6, 12.4, 7.6), STEEL, M.Metal, SOFT)
	part(m, "Dish", V(0.3, 4, 4), b * CFrame.new(0.8, 12, 5.4) * A(0, 0.5, 0.7), C(150, 150, 146), M.Metal, ROUND)
	part(m, "DishFoot", V(0.5, 2, 0.5), b * CFrame.new(0.8, 10.8, 5.4), STEEL, M.Metal, SOFT)
	studio(m, b)

	-- бокові двері: від'їжджають назад
	local door = group(m, "VanDoor")
	part(door, "Panel", V(0.3, 7.1, 7.3), b * CFrame.new(4, 5.4, 1), BODY, WET)
	part(door, "DoorBand", V(0.1, 1.9, 7.3), b * CFrame.new(4.2, 6.6, 1), TRIM, M.Metal, SOFT)
	local name = part(door, "DoorName", V(0.08, 1.7, 7), b * CFrame.new(4.24, 6.6, 1), TRIM, M.Metal, SOFT)
	Props.text(name, Enum.NormalId.Right, "НІЧНИЙ ЕФІР", C(236, 226, 206))
	local handle = part(door, "VanHandle", V(0.35, 0.4, 1.5), b * CFrame.new(3.7, 5.2, -1.2), C(170, 160, 130), M.Metal, SOFT)
	return { model = m, base = b, door = door, handle = handle }
end

-- ===== подвір'я: доріжка до ґанку, мур, огорожа, дерева =====
-- на плані одразу за муром починаються кімнати другого поверху, тож далі z = 282 нічого садити не можна
local function brickWall(folder, x0, x1, z)
	local brick, stone = C(74, 60, 54), C(104, 102, 96)
	local mid, length = (x0 + x1) / 2, x1 - x0
	part(folder, "YardWall", V(length, 16, 1.6), CFrame.new(mid, 8, z), brick, M.Brick)
	part(folder, "YardWallCap", V(length, 0.7, 2.4), CFrame.new(mid, 16.3, z), stone, M.Limestone)
	for i = 0, length // 22 do
		part(folder, "YardWallPost", V(3, 18, 2.8), CFrame.new(x0 + i * 22, 9, z - 0.6), brick, M.Brick)
		part(folder, "YardWallPostCap", V(3.6, 0.8, 3.4), CFrame.new(x0 + i * 22, 18.3, z - 0.6), stone, M.Limestone)
	end
	for _, p in { { "IvyWide", 18, 1.6 }, { "IvyTall", 47, 1.5 }, { "IvyWide", 84, 1.7 }, { "IvyThin", 116, 1.6 } } do
		Forest.place(folder, p[1], CFrame.new(p[2], 0, z - 1.4) * A(0, math.pi, 0), p[3])
	end
end

local function yard(folder)
	local wet = { MaterialVariant = "Flagstone Puddle MV", CastShadow = false }
	local stone = C(92, 88, 82)
	part(folder, "Path", V(108, 0.3, 12), CFrame.new(GATE_X + 54, -0.02, ROAD_Z), stone, M.Salt, wet)
	part(folder, "Path", V(14, 0.3, 34), CFrame.new(72, 0, 229), stone, M.Salt, wet)
	part(folder, "PorchFloor", V(27, 0.6, 10.4), CFrame.new(72, 0, 210.8), C(98, 96, 90), M.Concrete, { MaterialVariant = "Concrete Wet MV" })
	part(folder, "PorchFloor", V(12, 0.6, 8), CFrame.new(72, 0, 202), C(70, 68, 62), M.Concrete)
	brickWall(folder, -24, 150, 281)
	Forest.fence(folder, CFrame.new(150, 0, 243.5) * A(0, math.pi / 2, 0), 75)
	-- невидимі межі: обійти лікарню не вийде
	for _, w in { { 63, 278.6, 176, 1 }, { 148, 243, 1, 78 } } do
		part(folder, "Border", V(w[3], 60, w[4]), CFrame.new(w[1], 30, w[2]), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	local function plant(name, x, z, scale, solid)
		Forest.place(folder, name, CFrame.new(x, 0, z) * A(0, x * 1.7 + z, 0), scale, solid)
	end
	for i = 0, 8 do -- перед муром
		plant("Pine", -12 + i * 19 + i % 3 * 3, 272 + i % 2 * 3, 0.4 + i % 4 * 0.05, 2.2)
	end
	for i = 0, 4 do -- за огорожею
		plant("Pine", 160 + i % 2 * 12, 214 + i * 14, 0.5)
		plant("Pine", -14 + i % 2 * 6, 186 - i * 14, 0.46 + i % 3 * 0.06)
	end
	for _, p in { { -6, 260, 0.42 }, { 30, 262, 0.4 }, { 108, 260, 0.44 }, { 132, 226, 0.4 }, { 14, 222, 0.36 } } do
		plant("Bare", p[1], p[2], p[3], 1.8)
	end
	for _, p in { { 4, 232, 0.9 }, { 40, 256, 1 }, { 92, 232, 0.8 }, { 112, 250, 1 }, { 56, 224, 0.7 } } do
		plant("Leaves", p[1], p[2], p[3])
	end
	for _, p in { { -14, 256, 1.4 }, { 22, 215, 1.2 }, { 98, 214, 1.5 }, { 124, 268, 1.6 }, { 48, 270, 1.3 } } do
		plant("Fern", p[1], p[2], p[3])
	end
	-- перекинутий візок посеред доріжки
	Props.Furniture.wheelchair(folder, CFrame.new(44, 0.2, 247) * A(0, 0.9, 0))
end

-- свічка на воротах: двадцять років тут нікого немає, а вона горить
local function candle(folder)
	local cf = at(11.6, 0, 82.4)
	part(folder, "Ledge", V(1.4, 0.3, 1.4), cf * CFrame.new(0, 4, 0), C(104, 102, 96), M.Limestone, SOFT)
	part(folder, "Candle", V(0.45, 1.1, 0.45), cf * CFrame.new(0, 4.7, 0), C(212, 200, 170), M.SmoothPlastic, SOFT)
	local flame = part(folder, "Flame", V(0.22, 0.5, 0.22), cf * CFrame.new(0, 5.5, 0), C(255, 176, 80), M.Neon, SOFT)
	Props.light(flame, C(255, 150, 70), 20, 1.4)
	flame:SetAttribute("Base", 1.4)
	CollectionService:AddTag(flame, "YardLamp")
	return flame
end

local function ground(folder)
	part(folder, "Ground", V(300, 2, 90), CFrame.new(126, -1.4, 243), C(38, 36, 30), M.Ground)
	part(folder, "Ground", V(236, 2, 250), CFrame.new(-118, -1.4, 243), C(38, 36, 30), M.Ground)
	Forest.soil(-232, 120, 127, 62, function(x, z)
		if x > 0 and (z < 204 or z > 284) then
			return nil -- там сама лікарня: земля не має підійти під підлогу
		end
		local bump = math.clamp(math.noise(x * 0.05, z * 0.05, 9) * 3 + 0.8, 0, 1.8)
		local flat = if x > GATE_X - 6 then 0 else math.clamp((math.abs(z - ROAD_Z) - 12) / 24, 0, 1)
		return math.noise(x * 0.07, z * 0.07, 2), bump * flat
	end)
end

-- ===== збудувати =====
function Arrive.wanted(match)
	return Config.Show and Config.Arrive and not match.quick
end

function Arrive.build(match)
	if not Arrive.wanted(match) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Outside"
	ground(folder)
	local trip: any = { folder = folder, left = Config.ArriveTime, seats = 0 }
	Forest.within(ROAD, function()
		Forest.road(folder, TILES)
		Forest.gate(folder, true)
		for _, x in { -25, 25 } do
			Forest.fence(folder, at(x, 0, 78), 24)
		end
		trip.candle = candle(folder)
		trip.van = van(folder, at(-2.6, 0, VAN_Z))
		-- дерево впало одразу за фургоном: назад не поїдеш
		Forest.place(folder, "Pine", at(15, 2.2, VAN_Z + 21) * A(0, 0.16, math.pi / 2 - 0.05), 0.4)
		part(folder, "Border", V(66, 60, 1), at(0, 30, VAN_Z + 18), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end)
	yard(folder)
	trip.front = Forest.within(CFrame.new(MapData.FRONT), Front.outside, folder)
	trip.entry = part(folder, "Entry", V(3, 3, 0.4), CFrame.new(72, 4.6, 206.6), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false })
	folder.Parent = match.folder
	match.trip = trip

	trip.out = Props.prompt(trip.van.handle, "Вийти", "", 0.4)
	match:onPrompt(trip.out, function()
		Arrive.getOut(match)
	end)
	trip.enter = Props.prompt(trip.entry, "Відкрити", "ТИХА ГАВАНЬ", 1.4)
	match:onPrompt(trip.enter, function()
		Arrive.open(match)
	end)
end

function Arrive.start(match)
	match.arriving = true
	workspace:SetAttribute("Outside", true)
	workspace:SetAttribute("Arrive", true)
	-- місячне світло за воротами тепер справжнє
	local moon = match.map.moon
	moon.Transparency, moon.CanCollide = 1, false
	moon:FindFirstChildOfClass("PointLight").Enabled = false
	for _, l in match.map.lamps do
		l:SetAttribute("On", false)
	end
end

-- де стоїть гравець на початку: у фургоні обличчям до дверей, а якщо вони вже відчинені — біля них
function Arrive.seat(match)
	local trip = match.trip
	trip.seats = trip.seats % #SEATS + 1
	local s = SEATS[trip.seats]
	local cf = trip.van.base * (if trip.isOut then CFrame.new(9 + s.X, 3, s.Z) else CFrame.new(s.X, 5, s.Z))
	return CFrame.lookAt(cf.Position, cf.Position + (if trip.isOut then -trip.van.base.RightVector + trip.van.base.LookVector * 2 else trip.van.base.RightVector))
end

-- двері фургона від'їхали
function Arrive.getOut(match)
	local trip = match.trip
	if trip.isOut then
		return
	end
	trip.isOut = true
	trip.out:Destroy()
	CollectionService:RemoveTag(trip.van.handle, "Aim")
	for _, p in trip.van.door:GetChildren() do
		p.CanCollide = false
		TweenService:Create(p, TweenInfo.new(1.1, Enum.EasingStyle.Quad), { CFrame = p.CFrame + trip.van.base:VectorToWorldSpace(V(0.45, 0, 5.4)) }):Play()
	end
	match:broadcast("Event", "VanDoor", trip.van.handle.Position)
	match.steps += 1
	match:pushState()
end

-- лікарню відчинено: спершу темрява, потім лампи спалахують одна за одною, від дверей углиб
function Arrive.open(match)
	if not match.arriving then
		return
	end
	match.arriving = false
	match.steps += 1
	local trip = match.trip
	Arrive.getOut(match)
	trip.enter:Destroy()
	CollectionService:RemoveTag(trip.entry, "Aim")
	match:broadcast("Event", "FrontDoor", trip.entry.Position)
	for _, d in trip.front.doors do
		for _, p in d.model:GetChildren() do
			p.CanCollide = false
		end
	end
	task.spawn(function()
		for k = 1, 50 do
			local e = k / 50
			e = e * e * (3 - 2 * e)
			for _, d in trip.front.doors do
				if d.model.Parent then
					d.model:PivotTo(d.hinge * A(0, d.side * 1.7 * e, 0))
				end
			end
			task.wait(0.04)
		end
	end)
	task.delay(3.2, function()
		if match.destroyed or not match.calm then
			return
		end
		workspace:SetAttribute("Arrive", nil)
		match:broadcast("Event", "Lights", trip.entry.Position)
		Front.power(trip.front.bulbs)
		for _, l in match.map.lamps do
			task.delay((l.Position - trip.entry.Position).Magnitude / 55, function()
				if match.calm then
					l:SetAttribute("On", true)
				end
			end)
		end
		match:radio("Start")
	end)
	match:pushState()
end

function Arrive.step(match, dt)
	local trip = match.trip
	trip.left -= dt
	if not trip.seen then
		for player, rec in match.records do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if rec.alive and root and root.Position.X > GATE_X - 16 then
				trip.seen = true
				match:radio("Gate")
				break
			end
		end
	end
	if trip.left <= 0 then
		-- хтось заснув у фургоні: заходимо без нього не будемо чекати вічно
		Arrive.open(match)
		Arrive.inside(match)
	end
end

function Arrive.isOutside(pos)
	return pos.X < 0 or pos.Z > MapData.FLOOR_H * MapData.CELL - 4 and pos.Z < MapData.FLOOR_ROWS * MapData.CELL
end

-- усіх, хто лишився надворі, переносимо в приймальню
function Arrive.inside(match)
	for player, rec in match.records do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if rec.alive and root and Arrive.isOutside(root.Position) then
			match:toStart(rec)
		end
	end
end

-- темрява: двору більше немає
function Arrive.leave(match)
	local trip = match.trip
	if not trip then
		return
	end
	match.arriving = false
	Arrive.inside(match)
	workspace:SetAttribute("Arrive", nil)
	task.delay(0.8, Arrive.clear, match)
end

function Arrive.clear(match)
	local trip = match.trip
	if not trip then
		return
	end
	match.trip = nil
	workspace:SetAttribute("Outside", nil)
	workspace:SetAttribute("Arrive", nil)
	trip.folder:Destroy()
	Forest.soil(-232, 120, 127, 62, function()
		return nil
	end)
	local moon = match.map.moon
	if moon.Parent then
		moon.Transparency, moon.CanCollide = 0, true
		moon:FindFirstChildOfClass("PointLight").Enabled = true
	end
end

return Arrive
