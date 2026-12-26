--!nonstrict
-- ПРИЇЗД: команда сидить у фургоні посеред нічного лісу. Відчинити двері, пройти дорогою до воріт,
-- перетнути подвір'я й самим відчинити лікарню: аж тоді режисер подає струм і починається зйомка. Сам фургон: Van.luau.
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
local Van = require(script.Parent.Van)

local Arrive = {}
local part, at = Props.part, Forest.at
local M, C, V, A = Enum.Material, Color3.fromRGB, Vector3.new, CFrame.Angles
local SOFT = { CanCollide = false, CastShadow = false }

local GATE_X, ROAD_Z = MapData.GATE_X, MapData.ROAD_Z
local TILES = 4 -- скільки лісу довкола дороги
-- уздовж дороги z росте від воріт (78) у ліс, тож усе з лобі лягає сюди без змін
local ROAD = CFrame.new(GATE_X + 78, 0, ROAD_Z) * A(0, -math.pi / 2, 0)
local VAN_Z = 178 -- де стоїть фургон (від тієї ж точки)
local SEATS = { V(-0.8, 0, 1.2), V(-0.8, 0, -1.7), V(1.9, 0, 1), V(1.9, 0, -1.9), V(-0.8, 0, 3.9), V(1.9, 0, 3.7) }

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

-- двадцять років тут нікого немає, а свічки горять: одна на воротах, три біля дверей
local function candle(folder, cf, height, range)
	part(folder, "Candle", V(0.45, height, 0.45), cf * CFrame.new(0, height / 2, 0), C(212, 200, 170), M.SmoothPlastic, SOFT)
	local flame = part(folder, "Flame", V(0.22, 0.5, 0.22), cf * CFrame.new(0, height + 0.25, 0), C(255, 176, 80), M.Neon, SOFT)
	if range then
		Props.light(flame, C(255, 150, 70), range, 1.4, true) -- з тінями: інакше сяє крізь стіни
		flame:SetAttribute("Base", 1.4)
		CollectionService:AddTag(flame, "YardLamp")
	end
end
local function candles(folder)
	local gate = at(11.6, 4.15, 82.4)
	part(folder, "Ledge", V(1.4, 0.3, 1.4), gate * CFrame.new(0, -0.15, 0), C(104, 102, 96), M.Limestone, SOFT)
	candle(folder, gate, 1.1, 20)
	for _, c in { { 58.1, 215.7, 1.3, 19 }, { 57.5, 214.8, 0.8 }, { 58.4, 214.4, 0.5 } } do -- на бильці ґанку
		candle(folder, CFrame.new(c[1], 1.85, c[2]), c[3], c[4])
	end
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
		candles(folder)
		trip.van = Van.build(folder, at(-2.6, 0, VAN_Z))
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
	workspace:SetAttribute("Arrive", "open") -- двері відчинені, а струму ще немає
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
