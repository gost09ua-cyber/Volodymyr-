--!nonstrict
-- ФУРГОН: телевізійна студія на колесах, якою приїхала команда. Перед дивиться у -Z, бокові двері праворуч (+X).
-- Сервер лише будує. Двірники, бобіни, аварійку, сніг на моніторах і режисера оживляє клієнт (client/Arrive).
local CollectionService = game:GetService("CollectionService")
local Props = require(script.Parent.Props)

local Van = {}
local part = Props.part
local M, C, V, A = Enum.Material, Color3.fromRGB, Vector3.new, CFrame.Angles
local BODY, RED, CREAM, DARK, STEEL = C(170, 164, 148), C(142, 34, 28), C(240, 230, 208), C(24, 24, 26), C(104, 106, 108)
local PLY, NIGHT = C(112, 88, 62), C(120, 140, 150)
local SOFT = { CanCollide = false, CastShadow = false }
local ROUND = { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false }
local LETTER = "«Лікарня закрита з 1980 року. Зніміть палату 13»\n«І не спускайтеся в підвал»"

local function group(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
local function tag(p, name)
	CollectionService:AddTag(p, name)
	return p
end
local function spot(p, face, range, angle, power, color)
	local l = Instance.new("SpotLight")
	l.Face, l.Range, l.Angle, l.Brightness, l.Color = face, range, angle, power, color
	l.Parent = p
end

-- ===== кузов =====
local function shell(m, b)
	part(m, "Floor", V(8, 0.4, 19), b * CFrame.new(0, 1.7, 0.5), C(52, 52, 54), M.DiamondPlate)
	part(m, "Roof", V(8.2, 0.4, 17.4), b * CFrame.new(0, 9.8, 1.4), BODY, M.Metal)
	part(m, "Side", V(0.3, 7.7, 16), b * CFrame.new(-3.95, 5.75, 2), BODY, M.Metal)
	part(m, "Side", V(0.3, 7.7, 3.4), b * CFrame.new(3.95, 5.75, -4.3), BODY, M.Metal)
	part(m, "Side", V(0.3, 7.7, 5.4), b * CFrame.new(3.95, 5.75, 7.3), BODY, M.Metal)
	part(m, "Header", V(0.3, 0.7, 7.2), b * CFrame.new(3.95, 9.25, 1), BODY, M.Metal)
	part(m, "Back", V(8.2, 7.7, 0.3), b * CFrame.new(0, 5.75, 10.05), BODY, M.Metal)
	part(m, "Seam", V(0.12, 7.4, 0.1), b * CFrame.new(0, 5.75, 10.22), DARK, M.Metal, SOFT)
	-- зсередини обшито фанерою
	for _, p in { { 0.1, 7.3, 15.7, -3.74, 5.6, 2 }, { 0.1, 7.3, 3.3, 3.74, 5.6, -4.3 }, { 0.1, 7.3, 5.3, 3.74, 5.6, 7.3 }, { 0.1, 0.7, 7.2, 3.74, 9.2, 1 }, { 7.4, 7.3, 0.1, 0, 5.6, 9.85 } } do
		part(m, "Ply", V(p[1], p[2], p[3]), b * CFrame.new(p[4], p[5], p[6]), PLY, M.WoodPlanks, SOFT)
	end
	part(m, "PlyRoof", V(7.5, 0.1, 15.6), b * CFrame.new(0, 9.55, 1.9), C(128, 116, 98), M.WoodPlanks, SOFT)
	for _, z in { -2.6, 4.8 } do
		part(m, "Rib", V(7.5, 0.25, 0.35), b * CFrame.new(0, 9.4, z), STEEL, M.Metal, SOFT)
	end
	for _, s in { -1, 1 } do
		part(m, "RoofEdge", V(17.4, 0.8, 0.8), b * CFrame.new(s * 3.75, 9.65, 1.4) * A(0, math.pi / 2, 0), BODY, M.Metal, ROUND)
		part(m, "RearGlass", V(2.6, 1.9, 0.1), b * CFrame.new(s * 1.9, 7.3, 10.23), C(12, 14, 18), M.Glass, SOFT)
		local tail = part(m, "TailLight", V(0.8, 1.6, 0.2), b * CFrame.new(s * 3.4, 4, 10.3), C(200, 20, 14), M.Neon, SOFT)
		spot(tail, Enum.NormalId.Back, 18, 110, 1.6, C(255, 30, 20))
		for _, z in { -9.4, 10.3 } do
			tag(part(m, "Blinker", V(0.6, 0.7, 0.2), b * CFrame.new(s * 3.8, 2.6, z), C(255, 150, 30), M.Neon, SOFT), "VanBlinker")
		end
		for _, z in { -6.4, 6.6 } do
			part(m, "Tyre", V(1.1, 3.2, 3.2), b * CFrame.new(s * 3.75, 1.55, z), C(18, 18, 18), M.Rubber, ROUND)
			part(m, "Hub", V(1.2, 1.5, 1.5), b * CFrame.new(s * 3.77, 1.55, z), STEEL, M.Metal, ROUND)
		end
	end
	-- червона смуга з назвою передачі
	local band = part(m, "Band", V(0.1, 1.5, 16), b * CFrame.new(-4.14, 4.6, 2), RED, M.Metal, SOFT)
	Props.text(band, Enum.NormalId.Left, "НІЧНИЙ ЕФІР", CREAM)
	for _, p in { { 3.4, -4.3 }, { 5.4, 7.3 } } do
		part(m, "Band", V(0.1, 1.5, p[1]), b * CFrame.new(4.14, 4.6, p[2]), RED, M.Metal, SOFT)
	end
	part(m, "Rail", V(0.12, 0.2, 5.4), b * CFrame.new(4.14, 5.7, 7.3), DARK, M.Metal, SOFT)
	part(m, "Step", V(1.6, 0.4, 7), b * CFrame.new(4.7, 0.75, 1), DARK, M.DiamondPlate)
	-- антена й тарілка на даху
	part(m, "Mast", V(0.25, 5, 0.25), b * CFrame.new(-2.6, 12.4, 7.6), STEEL, M.Metal, SOFT)
	part(m, "Dish", V(0.3, 4, 4), b * CFrame.new(0.8, 12, 5.4) * A(0, 0.5, 0.7), C(150, 150, 146), M.Metal, ROUND)
	part(m, "DishFoot", V(0.5, 2, 0.5), b * CFrame.new(0.8, 10.8, 5.4), STEEL, M.Metal, SOFT)
	-- двигун працює: з труби йде пара
	local pipe = part(m, "Exhaust", V(0.8, 0.4, 0.4), b * CFrame.new(-2.6, 1.1, 10.4) * A(0, math.pi / 2, 0), DARK, M.Metal, ROUND)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(C(150, 150, 158))
	e.Size, e.Transparency = NumberSequence.new(0.6, 3.4), NumberSequence.new(0.72, 1)
	e.Lifetime, e.Speed, e.Rate, e.SpreadAngle = NumberRange.new(1.6, 2.4), NumberRange.new(2, 3), 7, Vector2.new(14, 14)
	e.Acceleration, e.EmissionDirection = V(0, 1.6, 0), Enum.NormalId.Left
	e.Parent = pipe
end

-- ===== кабіна: крізь лобове скло видно дорогу у світлі фар =====
local function headlight(m, cf)
	local lamp = part(m, "Headlight", V(1.3, 1.1, 0.3), cf, C(255, 244, 214), M.Neon, SOFT)
	spot(lamp, Enum.NormalId.Front, 60, 56, 5, C(255, 236, 196))
	-- стовп світла в тумані
	local a, z = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, z.Position = V(0, 0, -0.2), V(0, -1.5, -46)
	a.Parent, z.Parent = lamp, lamp
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, z
	beam.Width0, beam.Width1, beam.FaceCamera = 1.2, 17, true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(C(255, 232, 190))
	beam.Transparency = NumberSequence.new(0.9, 1)
	beam.Parent = lamp
end

local function cab(m, b)
	part(m, "Divider", V(7.6, 2.8, 0.2), b * CFrame.new(0, 3.3, -5.9), PLY, M.WoodPlanks)
	part(m, "Nose", V(8.2, 3.3, 0.5), b * CFrame.new(0, 3.55, -9.1), BODY, M.Metal)
	part(m, "Grille", V(3.8, 1.4, 0.1), b * CFrame.new(0, 3.5, -9.4), DARK, M.Metal, SOFT)
	for k = -1, 1 do
		part(m, "Slat", V(3.6, 0.12, 0.1), b * CFrame.new(0, 3.5 + k * 0.42, -9.46), STEEL, M.Metal, SOFT)
	end
	part(m, "NoseBand", V(8.2, 0.35, 0.1), b * CFrame.new(0, 4.9, -9.38), RED, M.Metal, SOFT)
	part(m, "Bumper", V(8.6, 0.8, 0.6), b * CFrame.new(0, 1.9, -9.5), DARK, M.Metal, SOFT)
	local plate = part(m, "Plate", V(2.2, 0.55, 0.08), b * CFrame.new(0, 1.95, -9.83), C(206, 206, 200), M.Metal, SOFT)
	Props.text(plate, Enum.NormalId.Front, "013-13 HE", C(20, 20, 24))
	local glass = b * CFrame.new(0, 7.25, -8.15) * A(0.42, 0, 0)
	part(m, "Windshield", V(7.7, 5, 0.15), glass, NIGHT, M.Glass, { Transparency = 0.78, CastShadow = false })
	for _, s in { -1, 1 } do
		-- двірники махають (клієнт): крутяться довкола нижнього кінця
		local w = group(m, "Wiper")
		w.PrimaryPart = part(w, "Pin", V(0.2, 0.2, 0.2), glass * CFrame.new(s * 1.8 - 0.6, -2.35, -0.2), DARK, M.Metal, SOFT)
		part(w, "Blade", V(0.14, 3.3, 0.08), glass * CFrame.new(s * 1.8 - 0.6, -0.7, -0.16), DARK, M.Metal, SOFT)
		tag(w, "VanWiper")
		part(m, "Pillar", V(0.3, 5.1, 0.45), glass * CFrame.new(s * 3.95, 0, 0), BODY, M.Metal, SOFT)
		part(m, "CabSide", V(0.3, 3.3, 3.2), b * CFrame.new(s * 3.95, 3.55, -7.5), BODY, M.Metal)
		part(m, "CabGlass", V(0.12, 4.4, 2.6), b * CFrame.new(s * 3.95, 7.4, -7), NIGHT, M.Glass, { Transparency = 0.72, CastShadow = false })
		part(m, "CabSeat", V(2.2, 2.6, 0.6), b * CFrame.new(s * 1.9, 4.5, -6.5) * A(0.1, 0, 0), C(44, 38, 34), M.Leather, SOFT)
		part(m, "HeadRest", V(1.2, 0.7, 0.45), b * CFrame.new(s * 1.9, 6.15, -6.35), C(44, 38, 34), M.Leather, SOFT)
		part(m, "Mirror", V(0.9, 1.3, 0.3), b * CFrame.new(s * 4.7, 6.8, -8.4), DARK, M.SmoothPlastic, SOFT)
		headlight(m, b * CFrame.new(s * 2.9, 3.5, -9.45))
	end
	part(m, "Dash", V(7.6, 0.5, 1.6), b * CFrame.new(0, 5, -8.2), DARK, M.Leather, SOFT)
	part(m, "Wheel", V(0.15, 1.7, 1.7), b * CFrame.new(-1.9, 5.6, -7.4) * A(0.5, math.pi / 2, 0), DARK, M.Leather, ROUND)
end

-- ===== режисер у навушниках. Він сидить спиною до команди й не обертається =====
local function director(m, b)
	local jacket, skin, jeans, wool = C(84, 58, 42), C(198, 158, 130), C(38, 44, 62), C(104, 34, 30)
	part(m, "Stool", V(2.3, 0.4, 2.1), b * CFrame.new(0, 3.2, 6), DARK, M.Leather)
	part(m, "StoolLeg", V(0.5, 1.3, 0.5), b * CFrame.new(0, 2.4, 6), STEEL, M.Metal, SOFT)
	part(m, "Torso", V(2, 2.1, 1), b * CFrame.new(0, 4.45, 6) * A(0.12, 0, 0), jacket, M.Leather)
	part(m, "Collar", V(1.5, 0.3, 1), b * CFrame.new(0, 5.55, 6.12), C(150, 142, 120), M.Leather, SOFT)
	for _, s in { -1, 1 } do
		part(m, "Arm", V(0.9, 0.95, 2.3), b * CFrame.new(s * 1.42, 4.95, 6.95) * A(0.16, s * -0.12, 0), jacket, M.Leather, SOFT)
		part(m, "Hand", V(0.8, 0.45, 0.55), b * CFrame.new(s * 1.26, 4.78, 8.2), skin, M.SmoothPlastic, SOFT)
		part(m, "Leg", V(0.95, 0.9, 2), b * CFrame.new(s * 0.52, 3.72, 6.95), jeans, M.SmoothPlastic, SOFT)
		part(m, "Shin", V(0.9, 1.8, 0.9), b * CFrame.new(s * 0.52, 2.8, 7.6), jeans, M.SmoothPlastic, SOFT)
	end
	local head = group(m, "DirectorHead")
	head.PrimaryPart = part(head, "Neck", V(0.6, 0.5, 0.6), b * CFrame.new(0, 5.7, 6.15), skin, M.SmoothPlastic, SOFT)
	local skull = part(head, "Head", V(2, 1, 1), b * CFrame.new(0, 6.3, 6.2), skin, M.SmoothPlastic, SOFT)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale = Enum.MeshType.Head, V(1.25, 1.25, 1.25)
	mesh.Parent = skull
	part(head, "Hat", V(1.42, 1.2, 1.42), b * CFrame.new(0, 6.66, 6.18), wool, M.Fabric, { CanCollide = false, CastShadow = false, Shape = Enum.PartType.Ball })
	part(head, "HatRoll", V(0.4, 1.46, 1.46), b * CFrame.new(0, 6.6, 6.18) * A(0, 0, math.pi / 2), wool, M.Fabric, ROUND)
	part(head, "Band", V(1.3, 0.14, 0.34), b * CFrame.new(0, 7.32, 6.2), DARK, M.SmoothPlastic, SOFT)
	for _, s in { -1, 1 } do
		part(head, "BandSide", V(0.14, 0.95, 0.34), b * CFrame.new(s * 0.72, 6.86, 6.2) * A(0, 0, s * 0.14), DARK, M.SmoothPlastic, SOFT)
		part(head, "Phones", V(0.32, 0.9, 0.9), b * CFrame.new(s * 0.78, 6.25, 6.2), DARK, M.Leather, ROUND)
	end
	tag(head, "VanDirector")
end

-- ===== студія: магнітофони, стіл із моніторами, лист, з якого все почалося =====
local function studio(m, b)
	for k = 0, 2 do
		part(m, "Rack", V(1.4, 0.15, 9.4), b * CFrame.new(-3, 3.2 + k * 1.9, -0.6), STEEL, M.Metal)
		for i = 0, 3 do
			local box = b * CFrame.new(-3, 3.85 + k * 1.9, -4.2 + i * 2.4)
			part(m, "Deck", V(1.2, 1.05, 2), box, if (i + k) % 3 == 0 then C(66, 64, 62) else DARK, M.Metal, SOFT)
			for d = 0, 2 do
				part(m, "Led", V(0.05, 0.1, 0.1), box * CFrame.new(0.62, -0.32, -0.7 + d * 0.3), if (i + k + d) % 4 == 0 then C(255, 60, 40) else C(90, 230, 120), M.Neon, SOFT)
			end
			if (i + k) % 2 == 0 then
				for _, z in { -0.05, 0.62 } do -- бобіни крутяться: іде запис
					part(m, "Reel", V(0.07, 0.62, 0.62), box * CFrame.new(0.62, 0.12, z), C(74, 62, 48), M.SmoothPlastic, ROUND)
					tag(part(m, "Spoke", V(0.06, 0.52, 0.14), box * CFrame.new(0.66, 0.12, z), C(176, 170, 156), M.Metal, SOFT), "VanReel")
				end
			end
		end
	end
	part(m, "RackPost", V(0.2, 6.6, 0.2), b * CFrame.new(-2.35, 5.2, 4.1), STEEL, M.Metal, SOFT)
	part(m, "Desk", V(7.2, 0.3, 2.2), b * CFrame.new(0, 4.35, 8.7), C(78, 58, 42), M.WoodPlanks)
	for i = -1, 1 do
		local box = b * CFrame.new(i * 2.3, 5.55, 9)
		part(m, "Monitor", V(2.1, 1.9, 1.5), box, C(52, 50, 47), M.Metal)
		local screen = part(m, "VanScreen", V(1.7, 1.4, 0.1), box * CFrame.new(0, 0.05, -0.78), if i == 0 then C(16, 20, 26) else C(120, 132, 140), M.Neon, SOFT)
		screen:SetAttribute("Kind", if i == 0 then "camera" else "snow") -- на середньому вже видно лікарню
		tag(screen, "VanScreen")
		if i ~= 0 then
			Props.light(screen, C(160, 196, 230), 7, 0.7)
		end
	end
	part(m, "Mixer", V(3, 0.3, 0.9), b * CFrame.new(0, 4.62, 7.95) * A(-0.12, 0, 0), DARK, M.Metal, SOFT)
	for i = 0, 7 do
		part(m, "Knob", V(0.14, 0.12, 0.22), b * CFrame.new(-1.2 + i * 0.34, 4.82, 7.86 + i % 3 * 0.12), if i % 3 == 1 then C(220, 60, 40) else C(190, 190, 184), M.SmoothPlastic, SOFT)
	end
	part(m, "Mug", V(0.55, 0.42, 0.42), b * CFrame.new(2.9, 4.78, 7.95) * A(0, 0, math.pi / 2), C(176, 168, 150), M.SmoothPlastic, ROUND)
	-- табличка над моніторами
	local air = part(m, "AirSign", V(4.6, 0.95, 0.15), b * CFrame.new(0, 8.3, 9.7), C(8, 5, 5), M.SmoothPlastic, SOFT)
	local _, glow = Props.text(air, Enum.NormalId.Front, "НІЧНИЙ ЕФІР", C(255, 52, 36))
	glow.LightInfluence, glow.Brightness = 0, 1.8
	Props.light(air, C(255, 40, 26), 8, 0.5)
	-- той самий лист без підпису, пришпилений біля дверей
	local letter = part(m, "Letter", V(0.04, 1.7, 2.3), b * CFrame.new(3.66, 6.7, 6.6) * A(0.05, 0, 0), C(118, 106, 80), M.SmoothPlastic, SOFT)
	local _, page = Props.text(letter, Enum.NormalId.Left, LETTER, C(26, 16, 14))
	page.PixelsPerStud = 120
	part(m, "Pin", V(0.1, 0.16, 0.16), b * CFrame.new(3.62, 7.45, 6.6), C(190, 30, 24), M.SmoothPlastic, ROUND)
	-- котушка кабелю, ящик і запасна камера
	part(m, "Drum", V(1.2, 2.4, 2.4), b * CFrame.new(-1, 3.1, -4.7) * A(0, math.pi / 2, 0), C(34, 32, 30), M.Rubber, ROUND)
	part(m, "DrumCore", V(1.4, 1.1, 1.1), b * CFrame.new(-1, 3.1, -4.7) * A(0, math.pi / 2, 0), C(150, 120, 60), M.Metal, ROUND)
	part(m, "Crate", V(1.8, 1.4, 1.6), b * CFrame.new(1.2, 2.6, -4.8), C(110, 84, 56), M.Cardboard, SOFT)
	part(m, "Camera", V(0.7, 0.8, 1.3), b * CFrame.new(1.2, 3.7, -4.8) * A(0, 0.5, 0), DARK, M.SmoothPlastic, SOFT)
	part(m, "Lens", V(0.6, 0.5, 0.5), b * CFrame.new(1.2, 3.7, -4.8) * A(0, 0.5, 0) * CFrame.new(0, 0, 0.9) * A(0, math.pi / 2, 0), C(40, 40, 44), M.Metal, ROUND)
	director(m, b)
	local lamp = part(m, "VanLamp", V(2.4, 0.18, 0.7), b * CFrame.new(0.4, 9.42, 1), C(255, 214, 160), M.Neon, SOFT)
	Props.light(lamp, C(255, 200, 140), 16, 1.3)
end

-- ===== бокові двері з вікном: від'їжджають назад =====
local function door(m, b)
	local d = group(m, "VanDoor")
	-- { x, товщина, висота, довжина, y, z, колір, матеріал }
	for _, p in {
		{ 4, 0.3, 4.25, 7.3, 3.975, 1, BODY, M.Metal },
		{ 4, 0.3, 0.65, 7.3, 8.625, 1, BODY, M.Metal },
		{ 4, 0.3, 2.2, 1.25, 7.2, -2.025, BODY, M.Metal },
		{ 4, 0.3, 2.2, 1.25, 7.2, 4.025, BODY, M.Metal },
		{ 3.8, 0.1, 4.2, 7.2, 3.95, 1, PLY, M.WoodPlanks },
		{ 3.8, 0.1, 0.6, 7.2, 8.6, 1, PLY, M.WoodPlanks },
		{ 3.8, 0.1, 2.2, 1.2, 7.2, -2, PLY, M.WoodPlanks },
		{ 3.8, 0.1, 2.2, 1.2, 7.2, 4, PLY, M.WoodPlanks },
		{ 3.92, 0.44, 0.16, 5, 6.1, 1, DARK, M.Rubber },
		{ 3.92, 0.44, 0.16, 5, 8.3, 1, DARK, M.Rubber },
		{ 3.92, 0.44, 2.2, 0.16, 7.2, -1.4, DARK, M.Rubber },
		{ 3.92, 0.44, 2.2, 0.16, 7.2, 3.4, DARK, M.Rubber },
	} do
		part(d, "Panel", V(p[2], p[3], p[4]), b * CFrame.new(p[1], p[5], p[6]), p[7], p[8])
	end
	part(d, "VanGlass", V(0.12, 2.2, 4.8), b * CFrame.new(4, 7.2, 1), NIGHT, M.Glass, { Transparency = 0.72, CastShadow = false })
	local name = part(d, "Band", V(0.1, 1.5, 7.3), b * CFrame.new(4.2, 4.6, 1), RED, M.Metal, SOFT)
	Props.text(name, Enum.NormalId.Right, "НІЧНИЙ ЕФІР", CREAM)
	part(d, "HandleBox", V(0.1, 0.8, 1.6), b * CFrame.new(3.72, 5.1, -1.4), DARK, M.Metal, SOFT)
	local handle = part(d, "VanHandle", V(0.2, 0.26, 1.1), b * CFrame.new(3.6, 5.1, -1.4), C(196, 192, 180), M.Metal, SOFT)
	handle:SetAttribute("Glow", true) -- світиться, коли на неї дивляться
	return d, handle
end

function Van.build(folder, b)
	local m = group(folder, "Van")
	shell(m, b)
	cab(m, b)
	studio(m, b)
	local d, handle = door(m, b)
	return { model = m, base = b, door = d, handle = handle }
end

return Van
