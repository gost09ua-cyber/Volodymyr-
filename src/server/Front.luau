--!nonstrict
-- ЛІКАРНЯ В ЛОБІ: фасад із живими вікнами, ґанок, розчинені двері, зала приймальні з чотирма ліфтами
-- і коридор за склом, де можна побачити Віру. Сервер лише будує й зачиняє ліфти, а оживляє все клієнт (client/Yard).
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Story = require(ReplicatedStorage.Shared.Story)
local Props = require(script.Parent.Props)
local Forest = require(script.Parent.Forest)

local Front = {}
local part, at = Props.part, Forest.at
local M, C, V, A = Enum.Material, Color3.fromRGB, Vector3.new, CFrame.Angles
local PLASTER, BRICK, STONE, IRON, WOOD = C(98, 94, 85), C(78, 56, 48), C(98, 95, 89), C(26, 26, 28), C(58, 42, 30)
local LAMP = C(255, 176, 96)
local SOFT = { CanCollide = false, CastShadow = false }

local function tag(p, name, base)
	if base then
		p:SetAttribute("Base", base)
	end
	CollectionService:AddTag(p, name)
	return p
end
local function group(folder, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = folder
	return m
end
-- стовп: r — радіус, h — висота, cf — низ
local function column(folder, name, r, h, cf, color, material)
	return part(folder, name, V(h, r * 2, r * 2), cf * CFrame.new(0, h / 2, 0) * A(0, 0, math.pi / 2), color, material, { Shape = Enum.PartType.Cylinder })
end
-- стіна з отворами: holes = { { x1, x2, y1, y2 }, ... } зліва направо
local function wall(folder, name, x0, x1, y0, y1, z, depth, holes, color, material, extra)
	local function box(a, b, c, d)
		if b - a > 0.01 and d - c > 0.01 then
			part(folder, name, V(b - a, d - c, depth), at((a + b) / 2, (c + d) / 2, z), color, material, extra)
		end
	end
	local x = x0
	for _, h in holes do
		box(x, h[1], y0, y1)
		box(h[1], h[2], y0, math.min(h[3], y1))
		box(h[1], h[2], math.max(h[4], y0), y1)
		x = h[2]
	end
	box(x, x1, y0, y1)
end

-- ===== фасад =====
local WIN = 7 -- ширина вікна
local COLS = { -62, -48, -34, -20, 20, 34, 48, 62 }
-- що видно у вікні: hall — справжній отвір у залу, решта живе своїм життям
local ROWS = {
	{ y = 11.6, h = 9, "boards", "boards", "hall", "hall", "hall", "hall", "boards", "boards" },
	{ y = 29, h = 8, "dark", "boards", "dark", "shutter", "dark", "boards", "warm", "dark" },
	{ y = 41.4, h = 7.4, "shutter", "dark", "warm", "boards", "dark", "tv", "dark", "boards" },
}
-- та сама лікарня в самій грі: струму ще немає, тож світле в лобі тут темне (крім червоного вікна)
local DARK = { hall = "dark", warm = "dark", tv = "boards" }
local PANE = {
	warm = { C(134, 86, 38), M.Neon, C(255, 170, 80) },
	tv = { C(58, 84, 112), M.Neon, C(130, 180, 255) },
}

local function window(folder, x, y, h, kind)
	for _, s in { -1, 1 } do
		part(folder, "WinFrame", V(0.8, h + 0.2, 0.7), at(x + s * (WIN / 2 + 0.4), y, -63.8), STONE, M.Limestone)
	end
	part(folder, "WinHead", V(WIN + 2.8, 1, 1.2), at(x, y + h / 2 + 0.5, -63.6), STONE, M.Limestone)
	part(folder, "Sill", V(WIN + 2.8, 0.6, 1.7), at(x, y - h / 2 - 0.3, -63.4), STONE, M.Limestone)
	part(folder, "WinBar", V(0.35, h, 0.3), at(x, y, -64.9), WOOD, M.Wood, SOFT)
	part(folder, "WinBar", V(WIN, 0.35, 0.3), at(x, y + h * 0.18, -64.9), WOOD, M.Wood, SOFT)
	if kind == "hall" then
		return -- крізь нього видно залу
	end
	local look = PANE[kind]
	local pane = part(folder, "Pane", V(WIN, h, 0.3), at(x, y, -65.7), if look then look[1] else C(8, 10, 14), if look then look[2] else M.Glass, { CastShadow = false })
	if look then
		Props.light(pane, look[3], 15, 1.1)
		for _, s in { -1, 1 } do
			part(folder, "Curtain", V(1.9, h, 0.2), at(x + s * 2.6, y, -65.4), C(70, 52, 40), M.Fabric, SOFT)
		end
		pane:SetAttribute("Kind", kind)
		tag(pane, "YardWindow", 1.1)
	elseif kind == "boards" then
		for k, tilt in { 0.09, -0.14, 0.05 } do
			part(folder, "Plank", V(WIN + 1.6, 1.3, 0.3), at(x, y - h / 2 + k * h / 4, -63.75) * A(0, 0, tilt), C(74, 58, 44), M.WoodPlanks, { CastShadow = false })
		end
	elseif kind == "shutter" then
		part(folder, "Shutter", V(3.4, h, 0.3), at(x - WIN / 2 - 2.4, y, -63.7), C(48, 60, 54), M.WoodPlanks)
		part(folder, "Shutter", V(3.4, h, 0.3), at(x + WIN / 2 + 1.6, y - 1.1, -63.4) * A(0, 0, -0.2), C(48, 60, 54), M.WoodPlanks)
	end
end

local function wedge(folder, name, size, cf, color, material)
	local w = Instance.new("WedgePart")
	w.Name, w.Anchored, w.Size, w.CFrame, w.Color, w.Material = name, true, size, cf, color, material
	w.Parent = folder
end

local function facade(folder, old)
	local edge = { 0, 22, 35.4, 48 }
	for row, r in ROWS do
		local holes = {}
		for i, x in COLS do
			if row == 1 and i == 5 then
				table.insert(holes, { -7, 7, 3, 17 }) -- вхід
			end
			table.insert(holes, { x - WIN / 2, x + WIN / 2, r.y - r.h / 2, r.y + r.h / 2 })
			window(folder, x, r.y, r.h, old and DARK[r[i]] or r[i])
		end
		wall(folder, "Facade", -72, 72, edge[row], edge[row + 1], -65, 2, holes, PLASTER, M.Plaster)
	end
	part(folder, "Core", V(144, 26, 14), at(0, 35, -73.2), C(40, 38, 36), M.Concrete)
	part(folder, "Roof", V(148, 1.6, 20), at(0, 48.8, -72), C(34, 32, 32), M.Slate)
	part(folder, "Parapet", V(148, 1.6, 1.2), at(0, 50.4, -62.6), STONE, M.Limestone)
	for _, x in { -40, 27 } do
		part(folder, "Chimney", V(4, 9, 4), at(x, 53, -72), BRICK, M.Brick)
	end
	for _, s in { -1, 1 } do
		part(folder, "Plinth", V(58, 3, 1), at(s * 43, 1.5, -63.6), C(92, 90, 84), M.Concrete, { MaterialVariant = "Concrete Wet MV" })
		part(folder, "Cornice", V(60, 0.9, 1.6), at(s * 42, 22, -63.4), STONE, M.Limestone)
		for _, x in { 27, 55 } do
			column(folder, "Pipe", 0.35, 45, at(s * x, 2, -63.4), C(58, 48, 40), M.CorrodedMetal)
		end
	end
	-- тиньк обсипався, видно цеглу: { x, y, ширина, висота }
	for _, p in { { -41, 19, 6, 3.4 }, { -43, 17.2, 3.4, 2.6 }, { -27.5, 33.6, 5, 2.4 }, { -55, 24.6, 5, 3 }, { 41, 6, 5, 4 }, { 43, 4.4, 4, 2.6 }, { 27.5, 45.6, 4.6, 3 }, { 41, 35.2, 5.4, 2.6 }, { 56, 34.6, 6, 3.6 }, { 13.6, 25, 3.4, 5 }, { -13.6, 9, 3, 6 }, { -68.6, 13, 4, 7 }, { 68.6, 39, 4, 6 } } do
		part(folder, "BarePatch", V(p[3], p[4], 0.12), at(p[1], p[2], -63.97) * A(0, 0, 0.02 * (p[1] % 5 - 2)), BRICK, M.Brick, SOFT)
	end
	-- вежі
	for _, s in { -1, 1 } do
		part(folder, "Tower", V(22, 60, 18), at(s * 83, 30, -68), C(98, 90, 80), M.Plaster)
		part(folder, "TowerBase", V(22.8, 7, 18.8), at(s * 83, 3.5, -68), BRICK, M.Brick)
		part(folder, "TowerCap", V(25, 1.6, 21), at(s * 83, 60.8, -68), STONE, M.Limestone)
		for k = 0, 1 do
			wedge(folder, "TowerRoof", V(25, 13, 10.5), at(s * 83, 68.1, -68) * A(0, k * math.pi, 0) * CFrame.new(0, 0, -5.25), C(34, 32, 34), M.Slate)
		end
		for k = 0, 3 do
			local lit = not old and s == 1 and k == 3
			local pane = part(folder, "Pane", V(5, 8, 0.4), at(s * 83, 11 + k * 14, -58.9), if lit then PANE.warm[1] else C(8, 10, 14), if lit then M.Neon else M.Glass, SOFT)
			part(folder, "Sill", V(7, 0.6, 1.2), at(s * 83, 6.7 + k * 14, -58.7), STONE, M.Limestone)
			part(folder, "WinHead", V(7, 0.8, 1), at(s * 83, 15.4 + k * 14, -58.7), STONE, M.Limestone)
			part(folder, "WinBar", V(0.35, 8, 0.2), at(s * 83, 11 + k * 14, -58.6), WOOD, M.Wood, SOFT)
			if lit then
				Props.light(pane, PANE.warm[3], 15, 1.1)
				pane:SetAttribute("Kind", "warm")
				tag(pane, "YardWindow", 1.1)
			end
		end
	end
	-- сухий плющ
	for _, p in { { "IvyWide", -55, 3, 1.3 }, { "IvyTall", -41, 3, 1.5 }, { "IvyWide", 55, 3, 1.5 }, { "IvyThin", 27.6, 3, 1.7 }, { "IvyTall", 69, 3, 1.8 }, { "IvyThin", -68, 3, 1.9 }, { "IvyWide", -83, 0, 1.6, 5 }, { "IvyTall", 84, 0, 1.9, 5 } } do
		Forest.place(folder, p[1], at(p[2], p[3], -63.4 + (p[5] or 0)), p[4])
	end
end

-- лампочка ґанку. old: поки немає струму, вона темна
local function bulbAt(parent, size, cf, range, power, old, extra)
	local b = part(parent, "Bulb", size, cf, if old then C(36, 34, 30) else LAMP, if old then M.Glass else M.Neon, extra)
	Props.light(b, C(255, 170, 90), range, power, extra ~= nil).Enabled = not old
	return tag(b, "YardLamp", power)
end

-- середина: сходи, ґанок із балконом, червоне вікно, вивіска, годинник, що став о 3:13.
-- old: у самій грі двері зачинені, сходів і неонової вивіски немає
local function middle(folder, old)
	local wet = { MaterialVariant = "Concrete Wet MV" }
	local out = { doors = {}, bulbs = {} }
	for k = 1, if old then 0 else 4 do
		local z = -48.4 - k * 1.7
		part(folder, "Stair", V(26, 0.75 * k, 64 + z), at(0, 0.375 * k, (z - 64) / 2), C(98, 96, 90), M.Concrete, wet)
	end
	for _, s in { -1, 1 } do
		part(folder, "Cheek", V(2, 4.4, 15), at(s * 14, 2.2, -56.5), STONE, M.Limestone)
		part(folder, "CheekCap", V(2.6, 0.5, 15.6), at(s * 14, 4.6, -56.5), C(124, 120, 112), M.Limestone)
		part(folder, "LampFoot", V(1, 3.4, 1), at(s * 14, 6.5, -50.6), IRON, M.Metal)
		table.insert(out.bulbs, bulbAt(folder, V(1.3, 1.7, 1.3), at(s * 14, 9, -50.6), 22, 0.7, old))
		for _, x in { 8.7, 12.2 } do
			column(folder, "PorchColumn", 0.95, 16.5, at(s * x, 3, -56.6), C(126, 122, 112), M.Limestone)
			part(folder, "ColumnFoot", V(2.6, 0.7, 2.6), at(s * x, 3.35, -56.6), STONE, M.Limestone)
			part(folder, "ColumnHead", V(2.6, 0.8, 2.6), at(s * x, 19.1, -56.6), STONE, M.Limestone)
		end
		part(folder, "BalconyRail", V(0.7, 0.5, 8), at(s * 13.4, 24.5, -59.6), STONE, M.Limestone)
	end
	part(folder, "PorchRoof", V(28.4, 2, 9.4), at(0, 20.5, -59.7), STONE, M.Limestone)
	local name = part(folder, "PorchName", V(20, 1.7, 0.2), at(0, 20.5, -54.95), C(96, 93, 86), M.Limestone, { Transparency = 1, CanCollide = false })
	Props.text(name, Enum.NormalId.Back, "ТИХА ГАВАНЬ", C(34, 30, 26))
	part(folder, "BalconyRail", V(27.6, 0.5, 0.8), at(0, 24.5, -55.6), STONE, M.Limestone)
	for i = -8, 8 do
		if i ~= 3 and i ~= 4 then -- два стовпчики балкона давно впали
			column(folder, "Baluster", 0.32, 2.8, at(i * 1.6, 21.5, -55.6), C(124, 120, 112), M.Limestone)
		end
	end
	-- ризаліт із балконними дверима: там, у червоному світлі, хтось стоїть (тінь малює клієнт)
	wall(folder, "Bay", -11, 11, 21.5, 50, -63.2, 1.6, { { -3.8, 3.8, 21.6, 34 } }, C(126, 120, 107), M.Plaster)
	local red = part(folder, "RedWindow", V(7.6, 12.4, 0.2), at(0, 27.8, -63.9), C(120, 14, 10), M.Neon, SOFT)
	Props.light(red, C(255, 14, 8), 24, 1)
	red:SetAttribute("Kind", "red")
	tag(red, "YardWindow", 1)
	part(folder, "RedBar", V(0.35, 12.4, 0.2), at(0, 27.8, -63.65), IRON, M.Metal, SOFT)
	for _, y in { 26, 30.4 } do
		part(folder, "RedBar", V(7.6, 0.3, 0.2), at(0, y, -63.65), IRON, M.Metal, SOFT)
	end
	part(folder, "WinHead", V(10.4, 1.1, 1.4), at(0, 34.7, -62), STONE, M.Limestone)
	for _, s in { -1, 1 } do
		part(folder, "WinFrame", V(0.9, 12.6, 0.8), at(s * 4.3, 27.9, -62.1), STONE, M.Limestone)
		part(folder, "BayEdge", V(1.6, 28, 0.6), at(s * 10.4, 36, -62.2), STONE, M.Limestone)
		wedge(folder, "Pediment", V(3.6, 6.4, 13), at(s * -6.5, 53.2, -63) * A(0, s * math.pi / 2, 0), C(108, 104, 96), M.Plaster)
	end
	part(folder, "BayCornice", V(26.4, 1, 4.4), at(0, 49.6, -62.6), STONE, M.Limestone)
	if not old then
		-- вивіска: літери миготять, як стара неонова трубка
		local sign = part(folder, "Sign", V(23, 5.6, 0.5), at(0, 39.2, -62.1), C(18, 15, 15), M.Metal)
		local _, glow = Props.text(sign, Enum.NormalId.Back, Config.Title, C(255, 44, 30))
		glow.LightInfluence, glow.Brightness = 0, 2.4
		Props.light(sign, C(255, 14, 8), 20, 0.4)
		tag(sign, "YardSign", 0.4)
		for _, x in { -9, 9 } do
			part(folder, "SignArm", V(0.4, 1.8, 0.4), at(x, 42.2, -62.1), IRON, M.Metal, SOFT)
		end
	end
	part(folder, "ClockRim", V(0.6, 6, 6), at(0, 46, -62.2) * A(0, math.pi / 2, 0), IRON, M.Metal, { Shape = Enum.PartType.Cylinder })
	local face = part(folder, "ClockFace", V(0.7, 5.2, 5.2), at(0, 46, -62.1) * A(0, math.pi / 2, 0), C(150, 138, 104), if old then M.SmoothPlastic else M.Neon, { Shape = Enum.PartType.Cylinder })
	if not old then
		Props.light(face, C(255, 220, 150), 12, 0.6)
	end
	for _, hand in { { 96.5, 1.5, 0.3 }, { 78, 2.2, 0.2 } } do -- 3:13
		part(folder, "ClockHand", V(hand[3], hand[2], 0.1), at(0, 46, -61.66) * A(0, 0, -math.rad(hand[1])) * CFrame.new(0, hand[2] / 2, 0), IRON, M.Metal, SOFT)
	end
	-- у лобі двері розчинені всередину, а в грі зачинені: їх відчиняє команда. Над ними хитається ліхтар
	for _, s in { -1, 1 } do
		local m = group(folder, "FrontDoor")
		local hinge = if old then at(s * 7, 10, -64.3) else at(s * 7, 10, -68) * A(0, s * 1.35, 0)
		m.PrimaryPart = part(m, "Hinge", V(0.3, 13, 0.3), hinge, IRON, M.Metal, SOFT)
		local leaf = hinge * CFrame.new(s * -3.46, 0, 0)
		part(m, "MainDoor", V(6.9, 14, 0.5), leaf, C(62, 40, 28), M.WoodPlanks)
		part(m, "DoorGlass", V(4, 5, 0.6), leaf * CFrame.new(0, 2.6, 0), C(14, 18, 18), M.Glass, SOFT)
		part(m, "DoorHandle", V(0.3, 2, 1), leaf * CFrame.new(s * -2.8, -0.6, 0), C(140, 116, 60), M.Metal, SOFT)
		if s == 1 then -- планка закриває щілину між стулками
			part(m, "DoorStrip", V(0.6, 14, 0.2), leaf * CFrame.new(-3.46, 0, 0.3), C(48, 32, 24), M.Wood, SOFT)
		end
		table.insert(out.doors, { model = m, side = s, hinge = hinge })
		part(folder, "WinFrame", V(1, 14.4, 0.8), at(s * 7.5, 10.2, -63.8), STONE, M.Limestone)
	end
	part(folder, "WinHead", V(17.4, 1.2, 1.2), at(0, 17.7, -63.6), STONE, M.Limestone)
	local lamp = group(folder, "PorchLamp")
	lamp.PrimaryPart = part(lamp, "Hook", V(0.3, 0.3, 0.3), at(0, 19.4, -59), IRON, M.Metal, SOFT)
	part(lamp, "Chain", V(0.12, 3.4, 0.12), at(0, 17.7, -59), IRON, M.Metal, SOFT)
	part(lamp, "Hood", V(2, 0.3, 2), at(0, 16, -59), IRON, M.Metal, SOFT)
	table.insert(out.bulbs, bulbAt(lamp, V(1.2, 1.4, 1.2), at(0, 15.2, -59), 26, 0.9, old, SOFT))
	tag(lamp, "YardSway")
	return out
end
-- фасад для самої гри (Arrive.luau): { doors = { { model, side, hinge } }, bulbs }
function Front.outside(folder)
	facade(folder, true)
	return middle(folder, true)
end
function Front.power(bulbs)
	for _, b in bulbs do
		b.Color, b.Material = LAMP, M.Neon
		b:FindFirstChildOfClass("PointLight").Enabled = true
	end
end

-- ===== зала приймальні =====
local TILE, TRIM, INNER, FLOOR = C(44, 62, 56), C(34, 32, 28), C(112, 114, 102), C(74, 72, 64)
local BACK = -112 -- задня стіна зали
local GLASS = { -6, 6, 3, 15 } -- отвір замкнених скляних дверей

local function hallLamp(folder, x, z, dead)
	local b = at(x, 20.6, z)
	part(folder, "LampBox", V(6.4, 0.5, 1.6), b, C(44, 44, 42), M.Metal, SOFT)
	local tube = part(folder, "HallLamp", V(6, 0.25, 1.1), b * CFrame.new(0, -0.3, 0), if dead then C(40, 42, 40) else C(214, 226, 208), if dead then M.SmoothPlastic else M.Neon, SOFT)
	if not dead then
		Props.light(tube, C(206, 224, 200), 32, 0.75)
		tag(tube, "YardLamp", 0.75)
	end
end

-- старі фото пацієнтів: сепія, силует і видряпане обличчя
local function portraits(folder, x, from)
	local board = part(folder, "Portraits", V(7.4, 9, 0.3), at(x, 12.6, BACK + 0.3), C(54, 38, 26), M.WoodPlanks)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0.75
	gui.Parent = board
	local function frame(parent, x1, y1, w, h, color, round)
		local f = Instance.new("Frame")
		f.Position, f.Size, f.BackgroundColor3, f.BorderSizePixel = UDim2.fromScale(x1, y1), UDim2.fromScale(w, h), color, 0
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = f
		end
		f.Parent = parent
		return f
	end
	for i = 0, 5 do
		local f = frame(gui, 0.04 + i % 3 * 0.32, 0.03 + i // 3 * 0.49, 0.28, 0.45, C(168, 152, 118))
		f.ClipsDescendants = true
		frame(f, 0.3, 0.17, 0.4, 0.34, C(46, 38, 32), true)
		frame(f, 0.12, 0.5, 0.76, 0.6, C(46, 38, 32), true)
		local line = frame(f, 0.24, 0.32, 0.52, 0.02, C(120, 14, 10))
		line.Rotation = i * 37 % 60 - 30
		local label = Instance.new("TextLabel")
		label.Position, label.Size = UDim2.fromScale(0, 0.82), UDim2.fromScale(1, 0.18)
		label.BackgroundColor3, label.BorderSizePixel, label.TextColor3 = C(26, 22, 18), 0, C(206, 190, 150)
		label.Font, label.TextScaled, label.Text = Enum.Font.Oswald, true, Story.Patients[from + i]
		label.Parent = f
	end
end

local function reception(folder)
	local wood = C(66, 46, 32)
	part(folder, "Counter", V(1, 4, 17), at(-33, 5, -90), wood, M.WoodPlanks)
	part(folder, "CounterTop", V(3, 0.35, 17.8), at(-33.6, 7.15, -90), C(48, 34, 24), M.Wood)
	part(folder, "Counter", V(7, 4, 1), at(-36, 5, -81.9), wood, M.WoodPlanks)
	part(folder, "CounterTop", V(7.6, 0.35, 2.4), at(-36.4, 7.15, -82.2), C(48, 34, 24), M.Wood)
	-- телевізор, що показує самий сніг
	local tv = at(-33.8, 7.35, -95) * A(0, -1.95, 0)
	part(folder, "TvBox", V(3.6, 3, 2.6), tv * CFrame.new(0, 1.5, 0.4), C(36, 32, 30), M.Wood)
	local screen = part(folder, "TvScreen", V(2.7, 2.2, 0.1), tv * CFrame.new(-0.3, 1.6, -0.94), C(120, 132, 140), M.Neon, SOFT)
	Props.light(screen, C(170, 200, 230), 12, 1)
	screen:SetAttribute("Kind", "tv")
	tag(screen, "YardWindow", 1)
	part(folder, "TvKnob", V(0.3, 0.3, 0.2), tv * CFrame.new(1.4, 2, -0.95), C(150, 130, 80), M.Metal, SOFT)
	-- червоний телефон зі знятою слухавкою й дзвінок
	part(folder, "Phone", V(1.2, 0.6, 1.5), at(-33.6, 7.6, -87), C(110, 16, 14), M.SmoothPlastic, SOFT)
	part(folder, "Handset", V(0.35, 0.35, 1.7), at(-32.7, 7.5, -85.4) * A(0, 0.7, 0), C(110, 16, 14), M.SmoothPlastic, SOFT)
	part(folder, "Bell", V(0.5, 0.7, 0.7), at(-33.2, 7.5, -89.4) * A(0, 0, math.pi / 2), C(170, 140, 60), M.Metal, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	local lamp = part(folder, "DeskLamp", V(1.6, 0.5, 0.8), at(-34, 9, -83), C(120, 220, 140), M.Neon, SOFT)
	part(folder, "DeskLampFoot", V(0.2, 1.5, 0.2), at(-34, 8, -83), C(140, 116, 60), M.Metal, SOFT)
	Props.light(lamp, C(110, 230, 140), 13, 0.9)
	tag(lamp, "YardLamp", 0.9)
	for k = 1, 3 do
		part(folder, "Sheet", V(1.1, 0.03, 1.4), at(-33.4, 7.34 + k * 0.03, -91.6) * A(0, k * 0.5, 0), C(176, 166, 136), M.SmoothPlastic, SOFT)
	end
	-- вивіска на ланцюгах
	local sign = group(folder, "ReceptionSign")
	sign.PrimaryPart = part(sign, "Hook", V(0.2, 0.2, 0.2), at(-33, 20.8, -89), IRON, M.Metal, SOFT)
	local plate = part(sign, "Plate", V(0.3, 2.2, 10), at(-33, 15.4, -89), C(28, 58, 54), M.Metal, SOFT)
	Props.text(plate, Enum.NormalId.Right, "Приймальня", C(214, 218, 200)).Parent.LightInfluence = 0.35
	for _, z in { -4.4, 4.4 } do
		part(sign, "Chain", V(0.1, 4.3, 0.1), at(-33, 18.6, -89 + z), IRON, M.Metal, SOFT)
	end
	tag(sign, "YardSway")
	-- за стійкою стоїть манекен. Коли на нього не дивляться, він обертається
	local doll = Props.mannequin(folder, at(-38.6, 3, -89) * A(0, -math.pi / 2, 0), false)
	doll.Name = "ReceptionDoll"
	local left = at(-46, 3, -100) * A(0, -math.pi / 2, 0)
	Props.Furniture.shelf(folder, left * CFrame.new(3, 0, 0))
	Props.Furniture.cabinet(folder, left * CFrame.new(-5.6, 0, 0))
	Props.Furniture.desk(folder, left * CFrame.new(-9.3, 0, 0))
end

local function hall(folder)
	local holes, front = {}, {}
	for i, p in MapData.LIFTS do
		if i == 3 then
			table.insert(holes, GLASS)
		end
		table.insert(holes, { p.X - 5, p.X + 5, 3, 14 })
	end
	for i, x in { -34, -20, 20, 34 } do
		if i == 3 then
			table.insert(front, { -7, 7, 3, 17 })
		end
		table.insert(front, { x - WIN / 2, x + WIN / 2, ROWS[1].y - ROWS[1].h / 2, ROWS[1].y + ROWS[1].h / 2 })
	end
	part(folder, "HallFloor", V(96, 1, 48), at(0, 2.5, -90), FLOOR, M.CeramicTiles)
	part(folder, "HallCeiling", V(96, 1, 48), at(0, 21.5, -90), C(58, 58, 54), M.Concrete)
	for _, w in { { front, -67, 2, -68.1 }, { holes, BACK - 1, 2, BACK + 0.1 } } do
		wall(folder, "HallWall", -48, 48, 3, 21, w[2], w[3], w[1], INNER, M.Plaster)
		wall(folder, "HallBand", -46, 46, 3, 7, w[4], 0.2, w[1], TILE, M.CeramicTiles)
		wall(folder, "HallTrim", -46, 46, 7, 7.25, w[4], 0.4, w[1], TRIM, M.Wood)
	end
	for _, s in { -1, 1 } do
		part(folder, "HallWall", V(2, 18, 44), at(s * 47, 12, -90), INNER, M.Plaster)
		part(folder, "HallBand", V(0.2, 4, 44), at(s * 45.9, 5, -90), TILE, M.CeramicTiles)
		part(folder, "HallTrim", V(0.4, 0.25, 44), at(s * 45.9, 7.12, -90), TRIM, M.Wood)
		for _, c in { { 27, -77 }, { 9.5, -103 } } do -- не заступають ні вікон, ні ліфтів
			part(folder, "HallColumn", V(2.6, 18, 2.6), at(s * c[1], 12, c[2]), INNER, M.Plaster)
			part(folder, "HallColumnFoot", V(3, 4, 3), at(s * c[1], 5, c[2]), TILE, M.CeramicTiles)
			part(folder, "HallColumnHead", V(3.6, 1, 3.6), at(s * c[1], 20.4, c[2]), C(98, 100, 90), M.Plaster)
		end
		hallLamp(folder, s * 20, -80, false)
		hallLamp(folder, s * 27, -100, s == -1)
	end
	hallLamp(folder, 0, -90, false)
	-- затоптана доріжка і слід, що веде до скляних дверей
	part(folder, "Runner", V(7, 0.06, 43), at(0, 3.03, -89.5), C(66, 20, 18), M.Fabric, SOFT)
	for _, x in { -0.8, 0.8 } do
		part(folder, "Drag", V(0.5, 0.05, 26), at(6.4 + x, 3.05, -98) * A(0, 0.14, 0), C(58, 8, 6), M.SmoothPlastic, SOFT)
	end
	for i = 0, 11 do -- плитка обвалилась зі стелі
		part(folder, "Rubble", V(0.6 + i % 3 * 0.4, 0.3, 0.8), at(27 + math.cos(i * 2.4) * (1 + i * 0.35), 3.15, -101 + math.sin(i * 2.4) * (1 + i * 0.3)) * A(0, i, 0.1), C(104, 104, 96), M.Concrete, SOFT)
	end
	-- почекальня праворуч
	local right = at(46, 3, -90) * A(0, math.pi / 2, 0)
	for _, x in { -13, -6, 1 } do
		Props.Furniture.bench(folder, right * CFrame.new(x, 0, 0))
	end
	Props.Furniture.sink(folder, right * CFrame.new(15, 0, 0))
	Props.Furniture.gurney(folder, at(29, 3, -86) * A(0, 0.5, 0))
	Props.Furniture.wheelchair(folder, at(20, 3, -92))
	local chair = folder:FindFirstChild("Wheelchair")
	chair.Name, chair.PrimaryPart = "LobbyWheelchair", chair:FindFirstChild("Seat")
	reception(folder)
	portraits(folder, -27, 1)
	portraits(folder, 27, 7)
	-- тринадцята рамка: у ній кожен гравець бачить себе (фото ставить клієнт)
	part(folder, "FrameWood", V(5.2, 5.2, 0.4), at(0, 18.2, BACK + 0.3), C(70, 48, 28), M.WoodPlanks)
	part(folder, "Frame13", V(4.4, 4.4, 0.2), at(0, 18.2, BACK + 0.55), C(168, 152, 118), M.SmoothPlastic, SOFT)
	local spot = part(folder, "FrameLamp", V(2, 0.3, 0.5), at(0, 20.9, BACK + 1.6), LAMP, M.Neon, SOFT)
	Props.light(spot, LAMP, 9, 1.2)
	tag(spot, "YardLamp", 1.2)
end

-- ===== коридор за склом: звідти на гравців дивиться Віра =====
local function corridor(folder)
	local m = group(folder, "Teaser")
	local long, mid = 62, BACK - 2 - 31
	part(m, "Floor", V(14, 1, long), at(0, 2.5, mid), C(64, 66, 60), M.CeramicTiles)
	part(m, "Ceiling", V(14, 1, long), at(0, 15.5, mid), C(46, 46, 44), M.Concrete)
	for _, s in { -1, 1 } do
		part(m, "Wall", V(1, 12, long), at(s * 6.5, 9, mid), INNER, M.Plaster)
		part(m, "Band", V(0.2, 4, long), at(s * 5.95, 5, mid), TILE, M.CeramicTiles)
		part(m, "Trim", V(0.4, 0.25, long), at(s * 5.95, 7.12, mid), TRIM, M.Wood)
		for _, z in { -130, -152 } do
			part(m, "SideFrame", V(0.3, 9.4, 6), at(s * 5.9, 7.6, z), TRIM, M.Wood)
			part(m, "SideDoor", V(0.4, 9, 5.2), at(s * 5.8, 7.5, z), C(70, 88, 84), M.CorrodedMetal)
			part(m, "SideGlass", V(0.5, 2, 1.6), at(s * 5.8, 9.4, z), C(6, 8, 10), M.Glass)
		end
	end
	part(m, "EndWall", V(14, 12, 1), at(0, 9, mid - long / 2), INNER, M.Plaster)
	local door = part(m, "EndDoor", V(6, 9.6, 0.4), at(0, 7.8, mid - long / 2 + 0.7), C(64, 40, 34), M.CorrodedMetal)
	Props.text(door, Enum.NormalId.Back, "13", C(176, 20, 14), nil, 0.1).Parent.LightInfluence = 0.2
	Props.Furniture.gurney(m, at(-5.8, 3, -141) * A(0, -math.pi / 2, 0))
	for i = 1, 5 do
		local lamp = part(m, "Lamp" .. i, V(4, 0.25, 0.9), at(0, 14.8, BACK - 1 - i * 11), C(206, 220, 196), M.Neon, SOFT)
		Props.light(lamp, C(200, 222, 194), 20, 1.3)
	end
	-- скляні двері на ланцюзі
	part(m, "GlassFrame", V(12, 0.7, 0.8), at(0, 14.65, BACK - 1), IRON, M.Metal)
	for _, s in { -1, 1 } do
		part(m, "GlassFrame", V(0.7, 12, 0.8), at(s * 5.65, 9, BACK - 1), IRON, M.Metal)
		part(m, "GlassFrame", V(0.4, 12, 0.6), at(s * 0.25, 9, BACK - 1), IRON, M.Metal)
		part(m, "GlassFrame", V(5.4, 0.6, 0.6), at(s * 2.8, 3.4, BACK - 1), IRON, M.Metal)
		part(m, "PushBar", V(4.4, 0.3, 0.3), at(s * 2.9, 7, BACK - 0.5), C(150, 120, 60), M.Metal)
		part(m, "GlassPane", V(5.2, 11, 0.2), at(s * 2.9, 9, BACK - 1), C(150, 176, 170), M.Glass, { Transparency = 0.72, CastShadow = false })
	end
	for i = -4, 4 do
		part(m, "ChainLink", V(0.2, 0.55, 0.85), at(i * 0.62, 7.1 - (4 - math.abs(i)) * 0.14, BACK - 0.25) * A(i % 2 * math.pi / 2, math.pi / 2, 0), C(96, 90, 80), M.CorrodedMetal, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	end
	part(m, "Padlock", V(1.1, 1.3, 0.5), at(0, 5.9, BACK - 0.1), C(150, 122, 54), M.Metal, SOFT)
end

-- ===== ліфти: зайди в кабіну, і збереться команда =====
local SHUT = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local function lift(folder, i, p)
	local m = group(folder, "Lift" .. i)
	local b = at(p.X, p.Y, p.Z)
	local face = BACK - p.Z -- від центра кабіни до задньої стіни зали
	local STEEL = C(78, 78, 74)
	part(m, "Floor", V(12.8, 1, 13.4), b * CFrame.new(0, -0.5, 0), C(70, 70, 66), M.DiamondPlate)
	part(m, "Ceiling", V(12.8, 0.6, 13.4), b * CFrame.new(0, 11.8, 0), C(50, 48, 46), M.Metal)
	for _, s in { -1, 1 } do
		part(m, "Side", V(0.5, 11.5, 13.4), b * CFrame.new(s * 6.5, 5.75, 0), STEEL, M.Metal)
		part(m, "HandRail", V(0.3, 0.3, 11), b * CFrame.new(s * 6, 3.6, 0), C(120, 120, 114), M.Metal, SOFT)
		-- низ оббитий деревом, угорі шви між листами сталі
		part(m, "Panel", V(0.12, 3.2, 13), b * CFrame.new(s * 6.2, 1.6, 0), C(58, 40, 28), M.WoodPlanks, SOFT)
		for k = -1, 1 do
			part(m, "Seam", V(0.1, 8, 0.12), b * CFrame.new(s * 6.24, 7.4, k * 3.3), C(34, 34, 32), M.Metal, SOFT)
		end
	end
	part(m, "Panel", V(12.4, 3.2, 0.12), b * CFrame.new(0, 1.6, -6.4), C(58, 40, 28), M.WoodPlanks, SOFT)
	local back = part(m, "Back", V(12.8, 11.5, 0.5), b * CFrame.new(0, 5.75, -6.7), STEEL, M.Metal)
	Props.text(back, Enum.NormalId.Back, tostring(i), C(150, 30, 22), nil, 0.25)
	for k = 0, 4 do -- подряпини зсередини
		part(m, "Scratch", V(0.08, 2.4, 0.05), b * CFrame.new(3.4 + k * 0.3, 5.4, -6.42) * A(0, 0, 0.14), C(88, 12, 9), M.SmoothPlastic, SOFT)
	end
	local lamp = part(m, "CabinLamp", V(3.4, 0.2, 1.4), b * CFrame.new(0, 11.4, 0), C(236, 210, 180), M.Neon, SOFT)
	local light = Props.light(lamp, C(170, 26, 20), 17, 1.4)
	part(m, "Buttons", V(0.2, 2.6, 1.2), b * CFrame.new(6.2, 4.8, 4.4), C(60, 62, 62), M.Metal, SOFT)
	-- рама, світляна кайма й табло над дверима
	local strips = {}
	for _, s in { -1, 1 } do
		part(m, "Frame", V(0.8, 11.8, 0.5), b * CFrame.new(s * 5.4, 5.9, face + 0.1), IRON, M.Metal)
		table.insert(strips, part(m, "Glow", V(0.3, 11.2, 0.3), b * CFrame.new(s * 5.4, 5.6, face + 0.4), C(170, 26, 20), M.Neon, SOFT))
	end
	part(m, "Frame", V(11.6, 0.8, 0.5), b * CFrame.new(0, 11.4, face + 0.1), IRON, M.Metal)
	table.insert(strips, part(m, "Glow", V(11, 0.3, 0.3), b * CFrame.new(0, 11.4, face + 0.4), C(170, 26, 20), M.Neon, SOFT))
	local board = part(m, "Board", V(11.4, 4.8, 0.5), b * CFrame.new(0, 14.6, face + 0.3), C(16, 16, 18), M.Metal)
	local label = Props.text(board, Enum.NormalId.Back, "", C(236, 226, 206))
	label.Parent.LightInfluence = 0 -- табло світиться, його видно здалеку
	local leaves = {}
	for _, s in { -1, 1 } do
		local open = b * CFrame.new(s * 7.5, 5.5, face - 1)
		local leaf = part(m, "LiftDoor", V(5.06, 11, 0.3), open, C(104, 102, 96), M.DiamondPlate)
		table.insert(leaves, { leaf, open, b * CFrame.new(s * 2.53, 5.5, face - 1) })
	end
	return {
		pos = b.Position,
		label = label,
		strips = strips,
		light = light,
		shut = function(on)
			for _, l in leaves do
				TweenService:Create(l[1], SHUT, { CFrame = if on then l[3] else l[2] }):Play()
			end
		end,
	}
end

-- будує все й повертає чотири ліфти: { pos, label, strips, light, shut(on) }
function Front.build(folder)
	facade(folder)
	middle(folder)
	hall(folder)
	corridor(folder)
	local lifts = {}
	for i, p in MapData.LIFTS do
		lifts[i] = lift(folder, i, p)
	end
	return lifts
end

return Front
