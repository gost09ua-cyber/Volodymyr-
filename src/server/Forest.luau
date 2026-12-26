--!nonstrict
-- СВІТ ЗА ВОРОТАМИ: земля з рельєфом, мокра дорога, справжні сосни (офіційний набір Roblox, ServerStorage.Nature).
-- Дорога складена з однакових плиток: клієнт (Yard) непомітно повертає гравця на одну плитку назад, тому ліс не кінчається.
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapData = require(ReplicatedStorage.Shared.MapData)
local Props = require(script.Parent.Props)

local Forest = {}
local part = Props.part
local M, C = Enum.Material, Color3.fromRGB
local O, TILE = MapData.LOBBY, MapData.TILE
local WOOD, IRON = C(44, 34, 27), C(26, 26, 28)
Forest.HALF = 31 -- половина ширини, де можна ходити за воротами: далі надто густо

local function at(x, y, z)
	return CFrame.new(O + Vector3.new(x, y, z))
end
Forest.at = at

-- свій генератор: ліс на кожному сервері однаковий, а математика гри лишається випадковою
local seed = 13
local function rnd(a, b)
	seed = (seed * 16807) % 2147483647
	return a + (b - a) * seed / 2147483647
end

-- наскільки рослина вросла в землю (у розмірах набору): інакше дерево стоїть на коренях, як павук
local SINK = { Bare = 12, Pine = 2.4, BareThin = 0.55, Log = 2.2, Rock = 2, Fern = 0.15 }
local TINT = C(150, 156, 146) -- набір зроблено для сонячного лісу, а в нас ніч
-- рослина чи камінь із набору: cf — точка на землі, scale — від розміру в наборі. solid — у стовбур можна впертися
function Forest.place(folder, name, cf, scale, solid)
	local store = ServerStorage:FindFirstChild("Nature")
	local source = store and store:FindFirstChild(name)
	if source then
		local m = source:Clone()
		m:ScaleTo(scale)
		local box, size = m:GetBoundingBox()
		m:PivotTo(cf * CFrame.new(0, size.Y / 2 - (SINK[name] or 0) * scale, 0) * box.Rotation:Inverse() * box:ToObjectSpace(m:GetPivot()))
		for _, p in m:GetChildren() do
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			local look = p:FindFirstChildOfClass("SurfaceAppearance")
			if look then
				look.Color = TINT
			end
			p.Parent = folder
		end
		m:Destroy()
	end
	if solid then
		part(folder, "Trunk", Vector3.new(solid, 12, solid), cf * CFrame.new(0, 6, 0), WOOD, M.Wood, { Transparency = 1 })
	end
end

-- ===== земля =====
local function ground(folder)
	-- запасна плита під рельєфом: ніхто не провалиться, навіть якщо рельєф ще вантажиться
	part(folder, "Ground", Vector3.new(420, 2, 560), at(0, -1.4, 84), C(38, 36, 30), M.Ground)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end
	for material, color in { LeafyGrass = C(52, 58, 40), Grass = C(58, 62, 42), Ground = C(60, 50, 40), Mud = C(44, 37, 31) } do
		terrain:SetMaterialColor(M[material], color)
	end
	local x0, z0 = math.floor((O.X - 176) / 4) * 4, math.floor((O.Z - 72) / 4) * 4
	local nx, nz = 88, 104
	local materials, solid = {}, {}
	for i = 1, nx do
		materials[i], solid[i] = { {}, {} }, { {}, {} }
		for k = 1, nz do
			local wx, wz = x0 + i * 4 - 2, z0 + k * 4 - 2
			local x, z = wx - O.X, wz - O.Z
			local kind, bump -- bump: горбок у стадах
			if z > 78 then
				-- у лісі рельєф повторюється з плиткою, інакше стрибок на плитку назад було б видно
				local a = (wz % TILE) / TILE * math.pi * 2
				local u, v = math.cos(a) * 1.1, math.sin(a) * 1.1
				kind, bump = math.noise(wx * 0.07, u, v), math.noise(wx * 0.05 + 40, u * 1.4, v * 1.4)
				bump = math.clamp((math.abs(x) - 12) / 24, 0, 1) * math.clamp(bump * 3 + 0.8, 0, 1.8)
			else
				kind, bump = math.noise(wx * 0.06, wz * 0.06, 7), math.noise(wx * 0.05, wz * 0.05, 3)
				bump = if math.abs(x) > 80 then math.clamp(bump * 3 + 0.8, 0, 1.8) else 0
			end
			local top = if kind > 0.24 then M.Ground elseif kind < -0.3 then M.Mud elseif kind < 0 then M.LeafyGrass else M.Grass
			-- верхній шар заповнений наполовину: тоді поверхня рівно на нулі (виміряно в Studio)
			materials[i][1][k], solid[i][1][k] = M.Ground, 1
			materials[i][2][k], solid[i][2][k] = top, 0.49 + bump / 4
		end
	end
	terrain:WriteVoxels(Region3.new(Vector3.new(x0, -8, z0), Vector3.new(x0 + nx * 4, 0, z0 + nz * 4)), 4, materials, solid)
	local clouds = Instance.new("Clouds")
	clouds.Cover, clouds.Density, clouds.Color = 0.86, 0.75, C(52, 58, 74)
	clouds.Parent = terrain
end

-- ===== дорога =====
-- стовп із дротами й ліхтарем, що ледь жевріє
local function pole(tile, z)
	local x = -12.5
	part(tile, "Pole", Vector3.new(0.9, 27, 0.9), at(x, 13, z) * CFrame.Angles(0.02, 0, -0.03), WOOD, M.Wood)
	part(tile, "PoleArm", Vector3.new(5, 0.4, 0.4), at(x + 0.5, 25, z), WOOD, M.Wood, { CanCollide = false })
	for _, side in { -2, 2 } do
		-- дріт провисає до середини прольоту
		for half = 0, 1 do
			local a = O + Vector3.new(x + 0.5 + side, if half == 0 then 25.2 else 22.8, z + half * TILE / 2)
			local b = O + Vector3.new(x + 0.5 + side, if half == 0 then 22.8 else 25.2, z + (half + 1) * TILE / 2)
			part(tile, "Wire", Vector3.new(0.09, 0.09, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), C(10, 10, 12), M.Metal, { CanCollide = false, CastShadow = false })
		end
	end
	part(tile, "PoleBracket", Vector3.new(4.4, 0.25, 0.25), at(x + 2.2, 18.6, z) * CFrame.Angles(0, 0, 0.16), IRON, M.Metal, { CanCollide = false })
	local bulb = part(tile, "RoadLamp", Vector3.new(1.3, 0.5, 1), at(x + 4.4, 18.8, z), C(255, 196, 120), M.Neon, { CanCollide = false })
	local l = Props.light(bulb, C(255, 170, 90), 32, 1.5)
	l.Parent = bulb
	-- клієнт світить лише ті ліхтарі, що поруч: вони спалахують попереду й гаснуть за спиною
	bulb:SetAttribute("Reach", 62)
	CollectionService:AddTag(bulb, "RoadLamp")
end

-- дитячий візочок на узбіччі: стоїть на кожній плитці. Хто йде довго, той зрозуміє, що ходить колом
local function pram(tile, cf)
	local BLACK = C(22, 20, 22)
	part(tile, "PramBody", Vector3.new(1.9, 1.3, 3), cf * CFrame.new(0, 2.3, 0), BLACK, M.Fabric)
	part(tile, "PramHood", Vector3.new(2, 2, 2), cf * CFrame.new(0, 3.1, 0.7), BLACK, M.Fabric, { Shape = Enum.PartType.Ball })
	part(tile, "PramInside", Vector3.new(1.5, 0.2, 2.2), cf * CFrame.new(0, 2.98, -0.3), C(96, 88, 80), M.Fabric)
	part(tile, "PramHandle", Vector3.new(1.8, 0.14, 0.14), cf * CFrame.new(0, 3.9, 2.6), IRON, M.Metal, { CanCollide = false })
	for _, x in { -0.9, 0.9 } do
		part(tile, "PramRod", Vector3.new(0.12, 0.12, 2.1), cf * CFrame.new(x, 3.4, 1.8) * CFrame.Angles(0.5, 0, 0), IRON, M.Metal, { CanCollide = false })
		for _, z in { -1.2, 1.2 } do
			part(tile, "PramWheel", Vector3.new(0.18, 1.6, 1.6), cf * CFrame.new(x * 1.1, 0.8, z), C(34, 32, 32), M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
	end
end

-- одна плитка дороги: однаковий набір дерев, каміння й папороті
local function tiles(folder)
	local plan = {}
	local function add(name, x, z, scale, solid)
		table.insert(plan, { name, x, z, scale, solid, rnd(0, 6.28), rnd(-0.04, 0.04) })
	end
	for gz = 0, 2 do
		for gx = 1, 5 do
			for _, side in { -1, 1 } do
				local x = side * (gx * 14.5 + 3 + rnd(-4, 4))
				local z = gz * TILE / 3 + rnd(2, 11)
				local walk = math.abs(x) < Forest.HALF
				local kind = rnd(0, 1)
				if kind < 0.68 then
					add("Pine", x, z, rnd(0.36, 0.56), if walk then 2.4 else nil)
				elseif kind < 0.86 then
					add("Bare", x, z, rnd(0.3, 0.46), if walk then 2 else nil)
				else
					add("BareThin", x, z, rnd(1.1, 1.7), if walk then 1.2 else nil)
				end
			end
		end
	end
	for i = 1, 7 do
		add("Fern", (if i % 2 == 0 then 1 else -1) * rnd(11, 30), rnd(1, 39), rnd(0.8, 1.7))
	end
	add("Log", 24, 9, 0.42)
	add("Log", -27, 30, 0.36)
	add("Rock", 13, 33, 0.8, 3)
	add("Rock", -28, 12, 1.3, 5)
	for _, p in { { 9, 6 }, { -9, 20 }, { 10, 27 }, { -20, 5 }, { 21, 18 } } do
		add("Leaves", p[1], p[2], rnd(0.7, 1.1))
	end
	for k = 0, MapData.TILES - 1 do
		local tile = Instance.new("Model")
		tile.Name = "Tile" .. k
		local z = MapData.ROAD + k * TILE
		for _, p in plan do
			Forest.place(tile, p[1], at(p[2], 0, z + p[3]) * CFrame.Angles(p[7], p[6], p[7]), p[4], p[5])
		end
		pole(tile, z + 14)
		pram(tile, at(9.6, 0, z + 31) * CFrame.Angles(0, 2.5, 0))
		CollectionService:AddTag(tile, "ForestTile")
		tile.Parent = folder
	end
	-- мокра ґрунтівка з двома коліями
	local length = MapData.TILES * TILE + 6
	local mid = MapData.ROAD - 6 + length / 2
	part(folder, "Road", Vector3.new(15, 0.3, length), at(0, -0.02, mid), C(96, 82, 70), M.Mud, { MaterialVariant = "Mud MV", CastShadow = false })
	for _, x in { -3.4, 3.4 } do
		part(folder, "RoadTrack", Vector3.new(1.9, 0.3, length), at(x, 0.01, mid), C(74, 63, 54), M.Mud, { MaterialVariant = "Mud MV", CastShadow = false })
	end
end

-- вказівник і межі: убік густо, назад — лише вздовж дороги
local function edges(folder)
	local cf = at(13.4, 0, 99) * CFrame.Angles(0, -0.35, 0.05)
	for _, x in { -3.6, 3.6 } do
		part(folder, "RoadSignPost", Vector3.new(0.5, 8, 0.5), cf * CFrame.new(x, 3.6, 0), WOOD, M.Wood)
	end
	local board = part(folder, "RoadSign", Vector3.new(9.4, 2.6, 0.35), cf * CFrame.new(0, 6.3, 0.2), C(38, 44, 40), M.WoodPlanks)
	Props.text(board, Enum.NormalId.Back, "ТИХА ГАВАНЬ", C(196, 188, 160))
	local length = MapData.TILES * TILE + 12
	local mid = MapData.ROAD - 6 + length / 2
	for _, side in { -1, 1 } do
		part(folder, "Border", Vector3.new(1, 60, length), at(side * (Forest.HALF + 1.5), 30, mid), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	-- кінець останньої плитки: пагорб і стіна сосен у тумані, щоб дорога не впиралась у порожнє небо
	local last = MapData.ROAD + MapData.TILES * TILE
	part(folder, "EndHill", Vector3.new(240, 30, 6), at(0, 6, last + 14), C(20, 22, 20), M.Ground)
	for i = -6, 6 do
		Forest.place(folder, "Pine", at(i * 11 + rnd(-2, 2), 0, last + 6 + i % 2 * 4) * CFrame.Angles(0, i, 0), rnd(0.42, 0.56))
	end
	part(folder, "Border", Vector3.new(80, 60, 1), at(0, 30, MapData.ROAD + MapData.TILES * TILE - 6), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
end

-- ліс довкола подвір'я: стіна сосен одразу за огорожею, обрію не видно ніде
local function around(folder)
	local ring = Instance.new("Model")
	ring.Name = "Ring"
	for row = 0, 2 do
		for i = 0, 11 do
			for _, side in { -1, 1 } do
				local x = side * (87 + row * 14 + rnd(-4, 4))
				local z = -62 + i * 12.6 + rnd(-4, 4)
				Forest.place(ring, if rnd(0, 1) < 0.82 then "Pine" else "Bare", at(x, 0, z) * CFrame.Angles(0, rnd(0, 6.28), 0), rnd(0.4, 0.62))
			end
		end
	end
	ring.Parent = folder
end

function Forest.build(folder)
	ground(folder)
	tiles(folder)
	around(folder)
	edges(folder)
end

return Forest
