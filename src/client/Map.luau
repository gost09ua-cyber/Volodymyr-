--!nonstrict
-- Мапа вгорі праворуч (з'являється, коли команда знайде план лікарні): ти, друзі, замкнені двері й куди йти. M (або дотик) — збільшити.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local MapData = require(Shared.MapData)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local World = require(script.Parent.World)

local Map = { goals = {}, steps = 0, since = 0 }
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local W, H, CELL = MapData.W, MapData.FLOOR_H + 1, MapData.CELL
local ROWS = MapData.FLOOR_ROWS -- другий поверх на сітці починається після цього рядка
-- картинка, колір і назва кожної позначки: ті самі на мапі, у рядку «куди зараз» і просто в кімнатах
local KIND = {
	shot = { "🎥", C(230, 70, 60), "Зняти" },
	map = { "🗺️", C(70, 150, 220), "Мапа" },
	fuse = { "🔌", C(255, 190, 70), "Запобіжник" },
	power = { "⚡", C(255, 190, 70), "Генератор" },
	red = { "🔑", C(255, 60, 50), "Червоний ключ" },
	redDoor = { "🔓", C(255, 60, 50) },
	blue = { "🔑", C(80, 140, 255), "Синій ключ" },
	blueDoor = { "🔓", C(80, 140, 255) },
	note = { "📝", C(240, 230, 200), "Записка" },
	valve = { "💨", C(90, 220, 110), "Вентиль" },
	safe = { "🔒", C(90, 220, 170), "Сейф" },
	tag = { "🔖", C(255, 130, 180), "Бирка пацієнта" },
	board = { "📋", C(255, 130, 180), "Повісити бирки" },
	exit = { "🏃", C(150, 220, 255), "Вихід" },
	door = { "🚪", C(240, 200, 120) }, -- приїзд: двері лікарні
	up = { "⬆️", C(200, 200, 200) },
	down = { "⬇️", C(200, 200, 200) },
}
Map.KIND = KIND
local DOOR = { Red = C(220, 40, 34), Blue = C(50, 110, 255), Bolt = C(150, 130, 80), Exit = C(150, 220, 255) }

local frame, ratio, you, place, danger
local canvas = {} -- по одному полотну на поверх
local floorNow = 1
local friends, marks, pins, names = {}, {}, {}, {}
local function found()
	return workspace:GetAttribute("MapFound") == true
end
local big = false
local function floorOf(z)
	return if z / CELL > ROWS then 2 else 1
end

local function rect(r, color, transparency, z)
	local floor = Nav.floorAt(r.y)
	return make("Frame", {
		Size = UDim2.fromScale(r.w / W, r.h / H),
		Position = UDim2.fromScale((r.x - 1) / W, (r.y - 1 - (floor - 1) * ROWS) / H),
		BackgroundColor3 = color, BackgroundTransparency = transparency or 0, BorderSizePixel = 0, ZIndex = z or 2,
	}, canvas[floor])
end
local function toMap(x, z)
	return UDim2.fromScale(math.clamp(x / CELL / W, 0, 1), math.clamp((z / CELL - (floorOf(z) - 1) * ROWS) / H, 0, 1))
end
local function dot(size, color, z)
	local d = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(size, size), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z }, canvas[1])
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, d)
	make("UIStroke", { Color = C(0, 0, 0), Thickness = 1 }, d)
	return d
end

-- кружечок із картинкою
function Map.badge(kind, parent, props)
	local k = KIND[kind] or KIND.exit
	local base = { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = k[2], BorderSizePixel = 0 }
	for n, v in props do
		base[n] = v
	end
	local b = make("Frame", base, parent)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, b)
	make("UIStroke", { Color = C(0, 0, 0), Thickness = 1.5 }, b)
	make("TextLabel", { Name = "Icon", Text = k[1], BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(255, 255, 255), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), ZIndex = (base.ZIndex or 1) + 1 }, b)
	return b
end
-- «Синій ключ → Архів»
function Map.describe(g)
	local name = KIND[g.kind] and KIND[g.kind][3]
	return if name then `{name} → {g.where}` else g.where
end
-- підпис під картинкою, видно лише на великій мапі
local function caption(b, kind)
	local name = KIND[kind] and KIND[kind][3]
	if name then
		make("TextLabel", { Name = "Label", Text = name, BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(255, 255, 255), TextStrokeColor3 = C(0, 0, 0), TextStrokeTransparency = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(5, 0.62), ZIndex = 10, Visible = big }, b)
	end
end

local function layout()
	if big then
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.42)
		frame.Size = UDim2.fromScale(0.98, 0.62)
		ratio.AspectRatio = W / H * 2.04
		place.Size = UDim2.fromScale(1, 0.06)
	else
		frame.AnchorPoint = Vector2.new(1, 0)
		frame.Position = if Hud.phone then UDim2.fromScale(0.985, 0.06) else UDim2.fromScale(0.985, 0.15)
		frame.Size = if Hud.phone then UDim2.fromScale(0.36, 0.28) else UDim2.fromScale(0.36, 0.21)
		ratio.AspectRatio = W / H
		place.Size = UDim2.fromScale(1, 0.12)
	end
	-- мала мапа показує твій поверх, велика — обидва поруч
	for f, c in canvas do
		c.Visible = big or f == floorNow
		c.Size = if big then UDim2.fromScale(0.48, 0.92) else UDim2.fromScale(0.95, 0.95)
		c.Position = if big then UDim2.fromScale(f * 0.5 - 0.25, 0.52) else UDim2.fromScale(0.5, 0.5)
		c.Title.Visible = big
	end
end
-- назви кімнат видно лише на великій мапі, на малій вони були б нечитабельні
local function refreshBig()
	layout()
	for _, n in names do
		n.Visible = big
	end
	for _, list in { pins, marks } do
		for _, p in list do
			local label = p:FindFirstChild("Label")
			if label then
				label.Visible = big
			end
		end
	end
	frame.Visible = found()
	frame.BackgroundTransparency = if big then 0.06 else 0.25
	Hud.setMapOpen(big and found())
end
function Map.toggle()
	if found() then
		big = not big
		refreshBig()
	end
end

local goalSpots = {} -- де вже стоїть позначка мети: звичайну там не малюємо
local function setGoals(list)
	Map.goals = list
	for _, m in marks do
		m:Destroy()
	end
	table.clear(marks)
	table.clear(goalSpots)
	local used = {}
	for i, g in list do
		-- кілька речей в одній кімнаті: розсуваємо позначки
		local key = `{g.x // 6}:{g.z // 6}`
		local n = used[key] or 0
		used[key] = n + 1
		goalSpots[key] = true
		local d = Map.badge(g.kind, canvas[floorOf(g.z)], { ZIndex = 6, Position = toMap(g.x + n * 14, g.z) })
		caption(d, g.kind)
		d:SetAttribute("Now", i == 1)
		table.insert(marks, d)
		-- мета на іншому поверсі: стрілка біля сходів
		if i == 1 then
			local s = MapData.Stairs
			for f, row in { s.y, s.up } do
				if f ~= floorOf(g.z) then
					local way = Map.badge(if f == 1 then "up" else "down", canvas[f], { ZIndex = 6, Position = toMap((s.x - 0.5) * CELL, (row - 0.5) * CELL) })
					way:SetAttribute("Now", true)
					table.insert(marks, way)
				end
			end
		end
	end
end

-- генератор, газ, дошка й сейф, які ще попереду. Зроблене з мапи зникає
local function setPlaces(list)
	for _, p in pins do
		p:Destroy()
	end
	table.clear(pins)
	for _, g in list do
		if not g.done and not goalSpots[`{g.x // 6}:{g.z // 6}`] then
			local p = Map.badge(g.kind, canvas[floorOf(g.z)], { ZIndex = 5, Position = toMap(g.x, g.z) })
			p.BackgroundTransparency = 0.45
			p.Icon.TextTransparency = 0.25
			caption(p, g.kind)
			table.insert(pins, p)
		end
	end
end

function Map.init()
	frame = make("TextButton", { Name = "Map", Text = "", AutoButtonColor = false, BackgroundColor3 = C(8, 8, 10), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, Hud.matchFrame())
	ratio = make("UIAspectRatioConstraint", { AspectRatio = W / H }, frame)
	make("UICorner", { CornerRadius = UDim.new(0.03, 0) }, frame)
	make("UIStroke", { Color = C(90, 30, 26), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	for f = 1, 2 do
		canvas[f] = make("Frame", { Name = "Canvas" .. f, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.95, 0.95), BackgroundTransparency = 1 }, frame)
		make("TextLabel", { Name = "Title", Text = `{f} поверх`, BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(226, 218, 198), Size = UDim2.fromScale(0.3, 0.06), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0), ZIndex = 4 }, canvas[f])
	end
	place = make("TextLabel", { Name = "Place", BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(226, 218, 198), TextStrokeTransparency = 0.4, Text = "", Size = UDim2.fromScale(1, 0.12), Position = UDim2.fromScale(0, 1.02) }, frame)

	-- кімнати; закриті частини лікарні темніші, доки не відчиниш двері
	local zones = { {}, {}, {} }
	for _, group in { MapData.Corridors, MapData.Rooms } do
		for _, r in group do
			local f = rect(r, if r.kind == "corridor" then C(70, 74, 80) else C(104, 100, 90), 0)
			table.insert(zones[r.zone], f)
			if r.kind ~= "corridor" then
				local n = make("TextLabel", { Name = "RoomName", Text = r.id, BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextWrapped = true, TextColor3 = C(20, 16, 12), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.94, 0.34), ZIndex = 4, Visible = false }, f)
				if r.zone > 1 then
					n.TextColor3 = C(200, 192, 176)
				end
				table.insert(names, n)
			end
		end
	end
	for _, r in MapData.Openings do
		rect(r, C(88, 88, 86), 0)
	end
	local doors = {}
	for _, d in MapData.Doors do
		doors[d.id] = rect(d, DOOR[d.id], 0, 4)
	end
	local function refreshDoors()
		for id, f in doors do
			f.BackgroundTransparency = if workspace:GetAttribute("Door" .. id) then 0.75 else 0
		end
		for zone, id in { [2] = "Red", [3] = "Blue" } do
			local open = workspace:GetAttribute("Door" .. id)
			for _, f in zones[zone] do
				f.BackgroundTransparency = if open then 0 else 0.7
				local n = f:FindFirstChild("RoomName")
				if n then
					n.TextColor3 = if open then C(20, 16, 12) else C(200, 192, 176)
				end
			end
		end
	end
	for id in doors do
		workspace:GetAttributeChangedSignal("Door" .. id):Connect(refreshDoors)
	end
	refreshDoors()

	danger = dot(0.07, C(255, 20, 16), 7)
	danger.Visible = false
	-- стрілка «ти»: показує, куди дивишся
	you = make("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.06, 0.06), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = C(255, 255, 255), BorderSizePixel = 0, ZIndex = 9 }, canvas[1])
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, you)
	make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.32, 1), BackgroundColor3 = C(255, 255, 255), BorderSizePixel = 0, ZIndex = 9 }, you)
	refreshBig()
	workspace:GetAttributeChangedSignal("MapFound"):Connect(refreshBig)
	frame.Activated:Connect(Map.toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M then
			Map.toggle()
		end
	end)
	Net.onClient("State", function(state)
		if state.steps ~= Map.steps then
			Map.steps, Map.since = state.steps or 0, os.clock()
		end
		setGoals(state.goals or {})
		setPlaces(state.places or {})
	end)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") then
			big = false
			refreshBig()
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.066 or not player:GetAttribute("InMatch") then
			return
		end
		acc = 0
		local now = os.clock()
		for _, m in marks do
			-- головна мета більша й пульсує
			local s = (if big then 0.075 else 0.12) * (if m:GetAttribute("Now") then 1.25 + math.sin(now * 4) * 0.18 else 0.9)
			m.Size = UDim2.fromScale(s, s)
		end
		for _, p in pins do
			local s = if big then 0.062 else 0.09
			p.Size = UDim2.fromScale(s, s)
		end
		-- мертвий дивиться очима друга: показуємо місце камери
		local cam = workspace.CurrentCamera.CFrame
		local pos = cam.Position
		local floor = floorOf(pos.Z)
		if floor ~= floorNow then
			floorNow = floor
			layout()
		end
		you.Parent = canvas[floor]
		you.Position = toMap(pos.X, pos.Z)
		you.Rotation = math.deg(math.atan2(cam.LookVector.X, -cam.LookVector.Z))
		local cx, cy = Nav.toCell(pos)
		local room = Nav.roomAt(cx, cy)
		place.Text = if room then `{room.id} · {floor} поверх` .. (if not Hud.phone then "   [M]" else "") else ""

		local seen = {}
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if p ~= player and root and p:GetAttribute("InMatch") and p:GetAttribute("Alive") then
				local f = friends[p]
				if not f then
					f = dot(0.05, C(80, 230, 255), 8)
					make("TextLabel", { Text = p.DisplayName, BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(150, 240, 255), TextStrokeTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, -0.1), Size = UDim2.fromScale(8, 1.5), ZIndex = 8 }, f)
					friends[p] = f
				end
				f.Parent = canvas[floorOf(root.Position.Z)]
				f.Position = toMap(root.Position.X, root.Position.Z)
				seen[p] = true
			end
		end
		for p, f in friends do
			if not seen[p] then
				f:Destroy()
				friends[p] = nil
			end
		end
		local diff = Config.Difficulty[workspace:GetAttribute("Difficulty") or Config.DefaultDifficulty]
		local at = World.monsterAt()
		danger.Visible = diff.ShowMonster and at ~= nil and World.monsterDist < 75 and now % 0.8 < 0.5
		if at then
			danger.Parent = canvas[floorOf(at.Z)]
			danger.Position = toMap(at.X, at.Z)
		end
	end)
end

return Map
