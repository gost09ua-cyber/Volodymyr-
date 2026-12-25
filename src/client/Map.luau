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
local Controls = require(script.Parent.Controls)

local Map = { goals = {}, steps = 0 }
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local W, H, CELL = MapData.W, MapData.FLOOR_H + 1, MapData.CELL
local ROWS = MapData.FLOOR_ROWS -- другий поверх на сітці починається після цього рядка
local KIND = {
	fuse = C(255, 190, 70), power = C(255, 190, 70), red = C(255, 60, 50), blue = C(80, 140, 255),
	note = C(240, 230, 200), valve = C(90, 220, 110), safe = C(90, 220, 170), tag = C(255, 130, 180), board = C(255, 130, 180), exit = C(150, 220, 255),
}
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

local function layout()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if big then
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.42)
		frame.Size = UDim2.fromScale(0.98, 0.62)
		ratio.AspectRatio = W / H * 2.04
		place.Size = UDim2.fromScale(1, 0.06)
	else
		frame.AnchorPoint = Vector2.new(1, 0)
		-- на телефоні праворуч живуть кнопки, тому мапа трохи лівіше
		frame.Position = if touch then UDim2.fromScale(0.86, 0.02) else UDim2.fromScale(0.985, 0.15)
		frame.Size = UDim2.fromScale(0.36, 0.21)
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
	for _, p in pins do
		p.Label.Visible = big
	end
	frame.Visible = found()
end
function Map.toggle()
	if found() then
		big = not big
		refreshBig()
	end
end

local function setGoals(list)
	Map.goals = list
	for _, m in marks do
		m:Destroy()
	end
	table.clear(marks)
	local used = {}
	for _, g in list do
		-- кілька речей в одній кімнаті: розсуваємо позначки
		local key = `{g.x // 6}:{g.z // 6}`
		local n = used[key] or 0
		used[key] = n + 1
		local d = dot(0.05, KIND[g.kind] or C(255, 255, 255), 6)
		d.Position = toMap(g.x + n * 9, g.z)
		d.Parent = canvas[floorOf(g.z)]
		table.insert(marks, d)
		-- мета на іншому поверсі: така сама точка блимає біля сходів
		local s = MapData.Stairs
		for f, row in { s.y, s.up } do
			if f ~= floorOf(g.z) and not used[`{f}{g.kind}`] then
				used[`{f}{g.kind}`] = 1
				local way = dot(0.05, KIND[g.kind] or C(255, 255, 255), 6)
				way.Position = toMap((s.x - 0.5) * CELL + (#marks % 3 - 1) * 7, (row - 0.5) * CELL)
				way.Parent = canvas[f]
				table.insert(marks, way)
			end
		end
	end
end

-- генератор, газ, дошка й сейф: квадратики з підписами
local function setPlaces(list)
	for _, p in pins do
		p:Destroy()
	end
	table.clear(pins)
	for _, g in list do
		local color = if g.done then C(90, 90, 90) else KIND[g.kind]
		local p = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.042, 0.042), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = toMap(g.x, g.z), BackgroundColor3 = color, BorderSizePixel = 0, Rotation = 45, ZIndex = 5 }, canvas[floorOf(g.z)])
		make("UIStroke", { Color = C(0, 0, 0), Thickness = 1 }, p)
		local label = make("TextLabel", { Name = "Label", Text = g.name, Rotation = -45, BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = color, TextStrokeTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.35, -0.35), Size = UDim2.fromScale(6, 1.1), ZIndex = 10, Visible = big }, p)
		label.TextStrokeColor3 = C(0, 0, 0)
		table.insert(pins, p)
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
	Controls.onMap = Map.toggle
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
		Map.steps = state.steps or 0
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
		for i, m in marks do
			local s = 0.05 + math.sin(now * 4 + i) * 0.01
			m.Size = UDim2.fromScale(s, s)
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
		place.Text = if room then `{room.id} · {floor} поверх` .. (if UserInputService.KeyboardEnabled then "   [M]" else "") else ""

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
