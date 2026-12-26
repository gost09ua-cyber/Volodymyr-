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
local STONE, BRICK = C(104, 102, 96), C(74, 60, 54)
local WOOD, IRON = C(44, 34, 27), C(26, 26, 28)
Forest.HALF = 31 -- половина ширини, де можна ходити за воротами: далі надто густо

-- усе тут і у Front рахується від цієї точки: звичайно це лобі, а на початку гри — подвір'я лікарні (Arrive.luau)
local frame = CFrame.new(O)
local function at(x, y, z)
	return frame * CFrame.new(x, y, z)
end
Forest.at = at
function Forest.within(cf, fn, ...)
	local old = frame
	frame = cf
	local result = fn(...)
	frame = old
	return result
end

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
-- рельєф із кубиків 4×4: look(x, z) каже, що це за земля (число -1…1) і який тут горбок у стадах; nil — землі немає
function Forest.soil(x0, z0, nx, nz, look)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end
	for material, color in { LeafyGrass = C(52, 58, 40), Grass = C(58, 62, 42), Ground = C(60, 50, 40), Mud = C(44, 37, 31) } do
		terrain:SetMaterialColor(M[material], color)
	end
	local materials, solid = {}, {}
	for i = 1, nx do
		materials[i], solid[i] = { {}, {} }, { {}, {} }
		for k = 1, nz do
			local kind, bump = look(x0 + i * 4 - 2, z0 + k * 4 - 2)
			if kind then
				local top = if kind > 0.24 then M.Ground elseif kind < -0.3 then M.Mud elseif kind < 0 then M.LeafyGrass else M.Grass
				-- верхній шар заповнений наполовину: тоді поверхня рівно на нулі (виміряно в Studio)
				materials[i][1][k], solid[i][1][k] = M.Ground, 1
				materials[i][2][k], solid[i][2][k] = top, 0.49 + bump / 4
			else
				materials[i][1][k], solid[i][1][k] = M.Air, 0
				materials[i][2][k], solid[i][2][k] = M.Air, 0
			end
		end
	end
	terrain:WriteVoxels(Region3.new(Vector3.new(x0, -8, z0), Vector3.new(x0 + nx * 4, 0, z0 + nz * 4)), 4, materials, solid)
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Color = 0.86, 0.75, C(52, 58, 74)
		clouds.Parent = terrain
	end
end

local function ground(folder)
	-- запасна плита під рельєфом: ніхто не провалиться, навіть якщо рельєф ще вантажиться
	part(folder, "Ground", Vector3.new(420, 2, 560), at(0, -1.4, 84), C(38, 36, 30), M.Ground)
	Forest.soil(math.floor((O.X - 176) / 4) * 4, math.floor((O.Z - 72) / 4) * 4, 88, 104, function(wx, wz)
		local x, z = wx - O.X, wz - O.Z
		if z > 78 then
			-- у лісі рельєф повторюється з плиткою, інакше стрибок на плитку назад було б видно
			local a = (wz % TILE) / TILE * math.pi * 2
			local u, v = math.cos(a) * 1.1, math.sin(a) * 1.1
			local bump = math.noise(wx * 0.05 + 40, u * 1.4, v * 1.4)
			return math.noise(wx * 0.07, u, v), math.clamp((math.abs(x) - 12) / 24, 0, 1) * math.clamp(bump * 3 + 0.8, 0, 1.8)
		end
		local bump = math.noise(wx * 0.05, wz * 0.05, 3)
		return math.noise(wx * 0.06, wz * 0.06, 7), if math.abs(x) > 80 then math.clamp(bump * 3 + 0.8, 0, 1.8) else 0
	end)
end

-- ===== огорожа й ворота =====
function Forest.fence(folder, cf, length)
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

-- ворота розчинені, стулки ледь гойдаються на вітрі (клієнт). dead: струму немає, ліхтарі на стовпах темні
function Forest.gate(folder, dead)
	for _, side in { -1, 1 } do
		part(folder, "Pillar", Vector3.new(5, 19, 5), at(side * 13.5, 9.5, 78), BRICK, M.Brick)
		part(folder, "PillarCap", Vector3.new(6.4, 1, 6.4), at(side * 13.5, 19.4, 78), STONE, M.Limestone)
		local lamp = part(folder, "PillarLamp", Vector3.new(2, 2.6, 2), at(side * 13.5, 21.2, 78), if dead then C(30, 30, 32) else C(255, 190, 110), if dead then M.Glass else M.Neon)
		if not dead then
			Props.light(lamp, C(255, 170, 90), 30, 0.9)
			lamp:SetAttribute("Reach", 84)
			CollectionService:AddTag(lamp, "RoadLamp")
		end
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

-- ===== дорога =====
-- стовп із дротами й ліхтарем, що ледь жевріє (dead: не світить зовсім)
local function pole(tile, z, dead)
	local x = -12.5
	part(tile, "Pole", Vector3.new(0.9, 27, 0.9), at(x, 13, z) * CFrame.Angles(0.02, 0, -0.03), WOOD, M.Wood)
	part(tile, "PoleArm", Vector3.new(5, 0.4, 0.4), at(x + 0.5, 25, z), WOOD, M.Wood, { CanCollide = false })
	for _, side in { -2, 2 } do
		-- дріт провисає до середини прольоту
		for half = 0, 1 do
			local a = at(x + 0.5 + side, if half == 0 then 25.2 else 22.8, z + half * TILE / 2).Position
			local b = at(x + 0.5 + side, if half == 0 then 22.8 else 25.2, z + (half + 1) * TILE / 2).Position
			part(tile, "Wire", Vector3.new(0.09, 0.09, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), C(10, 10, 12), M.Metal, { CanCollide = false, CastShadow = false })
		end
	end
	part(tile, "PoleBracket", Vector3.new(4.4, 0.25, 0.25), at(x + 2.2, 18.6, z) * CFrame.Angles(0, 0, 0.16), IRON, M.Metal, { CanCollide = false })
	local bulb = part(tile, "RoadLamp", Vector3.new(1.3, 0.5, 1), at(x + 4.4, 18.8, z), if dead then C(24, 24, 26) else C(255, 196, 120), if dead then M.Glass else M.Neon, { CanCollide = false })
	if dead then
		return
	end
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

-- одна плитка дороги: однаковий набір дерев, каміння й папороті.
-- real: справжня дорога до лікарні, а не безкінечна — стовпи без світла, візочок лише один
local function tiles(folder, count, real)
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
	for k = 0, count - 1 do
		local tile = Instance.new("Model")
		tile.Name = "Tile" .. k
		local z = MapData.ROAD + k * TILE
		for _, p in plan do
			Forest.place(tile, p[1], at(p[2], 0, z + p[3]) * CFrame.Angles(p[7], p[6], p[7]), p[4], p[5])
		end
		pole(tile, z + 14, real)
		if not real or k == 1 then
			pram(tile, at(9.6, 0, z + 31) * CFrame.Angles(0, 2.5, 0))
		end
		CollectionService:AddTag(tile, "ForestTile")
		tile.Parent = folder
	end
	-- мокра ґрунтівка з двома коліями
	local length = count * TILE + 6
	local mid = MapData.ROAD - 6 + length / 2
	part(folder, "Road", Vector3.new(15, 0.3, length), at(0, -0.02, mid), C(96, 82, 70), M.Mud, { MaterialVariant = "Mud MV", CastShadow = false })
	for _, x in { -3.4, 3.4 } do
		part(folder, "RoadTrack", Vector3.new(1.9, 0.3, length), at(x, 0.01, mid), C(74, 63, 54), M.Mud, { MaterialVariant = "Mud MV", CastShadow = false })
	end
end

-- вказівник і межі: убік густо, назад — лише вздовж дороги
local function edges(folder, count)
	local cf = at(13.4, 0, 99) * CFrame.Angles(0, -0.35, 0.05)
	for _, x in { -3.6, 3.6 } do
		part(folder, "RoadSignPost", Vector3.new(0.5, 8, 0.5), cf * CFrame.new(x, 3.6, 0), WOOD, M.Wood)
	end
	local board = part(folder, "RoadSign", Vector3.new(9.4, 2.6, 0.35), cf * CFrame.new(0, 6.3, 0.2), C(38, 44, 40), M.WoodPlanks)
	Props.text(board, Enum.NormalId.Back, "ТИХА ГАВАНЬ", C(196, 188, 160))
	local length = count * TILE + 12
	local mid = MapData.ROAD - 6 + length / 2
	for _, side in { -1, 1 } do
		part(folder, "Border", Vector3.new(1, 60, length), at(side * (Forest.HALF + 1.5), 30, mid), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	-- кінець останньої плитки: пагорб і стіна сосен у тумані, щоб дорога не впиралась у порожнє небо
	local last = MapData.ROAD + count * TILE
	part(folder, "EndHill", Vector3.new(240, 30, 6), at(0, 6, last + 14), C(20, 22, 20), M.Ground)
	for i = -6, 6 do
		Forest.place(folder, "Pine", at(i * 11 + rnd(-2, 2), 0, last + 6 + i % 2 * 4) * CFrame.Angles(0, i, 0), rnd(0.42, 0.56))
	end
	part(folder, "Border", Vector3.new(80, 60, 1), at(0, 30, last - 6), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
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
	tiles(folder, MapData.TILES)
	around(folder)
	edges(folder, MapData.TILES)
end
-- дорога, якою команда приїздить у самій грі
function Forest.road(folder, count)
	tiles(folder, count, true)
	edges(folder, count)
end

return Forest
