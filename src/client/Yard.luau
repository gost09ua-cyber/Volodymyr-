--!nonstrict
-- ЖИВЕ ЛОБІ: вступний проліт камери, дощ і гроза, вода, сирена швидкої, вікна лікарні, безкінечний ліс,
-- тінь на балконі й Віра за скляними дверима. Усе лише на екрані гравця, сервер цим не займається.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapData = require(ReplicatedStorage.Shared.MapData)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local World = require(script.Parent.World)
local Creature = require(script.Parent.Creature)

-- loops: скільки разів ліс уже завернув гравця назад; trip: команда приїхала до лікарні в самій грі (Arrive.luau)
local Yard = { loops = 0, trip = false }
local player = Players.LocalPlayer
local O = MapData.LOBBY -- від цієї точки рахується все; на початку гри вона переїжджає до справжньої лікарні
local homes = {} -- де висіло те, що хитається
local C, V, A = Color3.fromRGB, Vector3.new, CFrame.Angles
local FLASH = C(205, 215, 255)
local GLASS = O + V(0, 3, -114) -- скляні двері в кінці зали

local function inYard()
	return player:GetAttribute("InMatch") ~= true
end
-- де камера відносно середини двору
local function here()
	return workspace.CurrentCamera.CFrame.Position - O
end
local function inHall(p)
	return p.Z < -65 and p.Z > -113 and math.abs(p.X) < 47 and p.Y < 22
end

-- ===== вступ: дорога в лісі -> ворота -> алея -> вхід -> зала з ліфтами -> за спину гравця =====
local PATH = {
	{ 0, V(4, 7, 200), V(0, 9, 120) },
	{ 4.5, V(0, 7, 112), V(0, 15, 20) },
	{ 7.5, V(-3, 10, 50), V(0, 26, -60) },
	{ 10.5, V(0, 10, -36), V(0, 10, -90) },
	{ 13.5, V(0, 10.5, -80), V(0, 9, -120) },
	{ 15.5, V(0, 10.5, -84), V(0, 9, -120) },
}
local CAPTIONS = {
	{ 0.4, "2000 рік. Нічне телешоу отримує лист без підпису" },
	{ 4.6, "«Лікарня закрита з 1980 року. Зніміть палату 13»" },
	{ 8.8, "«І не спускайтеся в підвал»" },
}
local function pathAt(t)
	for i = 1, #PATH - 1 do
		local a, b = PATH[i], PATH[i + 1]
		if t <= b[1] then
			local k = (t - a[1]) / (b[1] - a[1])
			k = k * k * (3 - 2 * k)
			return a[2]:Lerp(b[2], k), a[3]:Lerp(b[3], k)
		end
	end
	return PATH[#PATH][2], PATH[#PATH][3]
end

function Yard.intro()
	local cam = workspace.CurrentCamera
	local bars = Fx.make("ScreenGui", { Name = "Intro", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 15 }, player.PlayerGui)
	for _, y in { 0, 0.87 } do
		Fx.make("Frame", { Name = "Bar", Size = UDim2.fromScale(1, 0.13), Position = UDim2.fromScale(0, y), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, bars)
	end
	local caption = Hud.text({ Name = "Caption", Text = "", Size = UDim2.fromScale(0.8, 0.065), Position = UDim2.fromScale(0.1, 0.9) }, bars)
	local skip = false
	local tap = UserInputService.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space then
			skip = true
		end
	end)
	Hud.hide(true)
	Fx.setBlack(0)
	Fx.fade(1, 2)
	local t, creak, seen = 0, false, false
	while t < PATH[#PATH][1] and not skip and inYard() do
		t += task.wait()
		cam.CameraType = Enum.CameraType.Scriptable
		local pos, look = pathAt(t)
		cam.CFrame = CFrame.lookAt(O + pos, O + look)
		if t > 3.2 and not creak then
			creak = true
			Sfx.at("Gate", O + V(0, 8, 78), 1.2, 0.8, 200, 6)
		end
		if t > 9.6 and not seen then -- удар у скло припаде якраз на кінець прольоту
			seen = true
			task.spawn(Yard.tease)
		end
		for _, c in CAPTIONS do
			if t > c[1] and t < c[1] + 4 and caption.Text ~= c[2] and caption:GetAttribute("From") ~= c[1] then
				caption:SetAttribute("From", c[1])
				caption.Text = c[2]
				Sfx.play("Paper", 0.6)
			end
		end
	end
	if not skip then
		Fx.fade(0, 0.25)
		task.wait(0.3)
	end
	tap:Disconnect()
	bars:Destroy()
	Hud.hide(false)
	if inYard() then
		cam.CameraType = Enum.CameraType.Custom
	end
	Fx.fade(1, 0.6)
end

-- ===== погода: у залі темніше, у лісі туман густішає =====
-- hall: під дахом; deep: 0 біля воріт, 1 у глибині лісу; dry: наскільки відсунути дощ, щоб не лило крізь дах
local rain: any
local function weather(p, dt, hall, deep, dry)
	local mood = World.haze
	if not mood then
		return
	end
	local k = math.min(1, dt * 3)
	mood.Density += ((if hall then 0.2 else 0.36 + deep * 0.3) - mood.Density) * k
	mood.Haze += ((if hall then 0 else 1.6 + deep * 1.2) - mood.Haze) * k
	mood.Color = C(92, 104, 132):Lerp(C(46, 54, 74), deep)
	local want = if hall then C(58, 64, 70) else C(120, 128, 156):Lerp(C(84, 92, 116), deep)
	Lighting.Ambient = Lighting.Ambient:Lerp(want, k)
	Lighting.OutdoorAmbient = Lighting.Ambient
	if not rain then
		rain = Fx.make("Part", { Name = "Rain", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = V(64, 1, 64) }, workspace)
		Fx.make("ParticleEmitter", {
			Name = "Drops", Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(C(170, 185, 210)),
			Transparency = NumberSequence.new(0.55), Size = NumberSequence.new(0.16), Squash = NumberSequence.new(2.6),
			Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Bottom,
			Lifetime = NumberRange.new(0.62), Speed = NumberRange.new(62, 70), Rate = 260, SpreadAngle = Vector2.new(2, 2), LightInfluence = 0.4,
		}, rain)
	end
	rain.Drops.Enabled = not hall
	-- над самою лікарнею дощу не сиплемо: інакше краплі падали б крізь дах у залу
	rain.CFrame = CFrame.new(O + V(p.X, p.Y + 34, math.max(p.Z - 6, -18) + (dry or 0)))
end

-- ===== вікна лікарні живуть своїм життям =====
local redLight = 1 -- червоне вікно: гасне, коли тінь міняє місце
local function windows(now)
	for i, w in CollectionService:GetTagged("YardWindow") do
		local kind, base = w:GetAttribute("Kind"), w:GetAttribute("Base") or 1
		local k = 1
		if kind == "tv" then
			k = 0.55 + math.noise(math.floor(now * 14) * 0.7, i) * 0.9
		elseif kind == "warm" then
			-- інколи світло гасне: там хтось є
			k = if math.noise(now * 0.21, i * 5.1) > 0.33 then 0.05 else 0.85 + math.noise(now * 6, i) * 0.4
		elseif kind == "red" then
			k = redLight
		end
		local l = w:FindFirstChildOfClass("PointLight")
		if l then
			l.Brightness = base * math.max(0, k)
		end
		local full = w:GetAttribute("Full")
		if not full then
			full = w.Color
			w:SetAttribute("Full", full)
		end
		w.Color = Color3.new(0.02, 0.02, 0.03):Lerp(full, math.clamp(k, 0, 1))
	end
end

-- ===== тінь у червоному вікні. Підійдеш ближче — її вже немає =====
local SPOTS = { V(0.9, 21.6, -62.6), V(-1.1, 21.6, -62.4), V(2.4, 21.6, -58), V(-4.6, 21.6, -57.6) }
local shade: any, shadeAt, shadeSpot, shadeUntil = nil, 0, SPOTS[1], 0
local struck = false -- мить, коли тінь видно у спалаху блискавки
local function watcher(p, now, dt, seen, near)
	if not seen then
		if shade then
			shade:destroy()
			shade = nil
		end
		redLight = 1
		return
	end
	if not shade then
		shade = Creature.new("shadow", workspace)
		shadeUntil = now + 14
	end
	if now > shadeUntil then
		-- світло блимає, і вона вже стоїть в іншому місці
		shadeUntil, shadeAt = now + math.random(11, 24), now + 0.45
		shadeSpot = SPOTS[math.random(#SPOTS)]
	end
	redLight = if now < shadeAt then 0 else 1
	if now > shadeAt and not struck then
		local at = O + (if near then V(0, -80, 0) else shadeSpot)
		local eye = O + p
		shade:pose(CFrame.lookAt(at, V(eye.X, at.Y, eye.Z)), dt, 0, "idle")
	end
end

-- ===== гроза: блискавка освітлює двір, грім доходить пізніше. Інколи в спалаху видно ще когось =====
local stormAt, flash = os.clock() + 20, 0
local function storm(now, hall)
	if now > stormAt then
		stormAt = now + math.random(28, 55)
		flash = if hall then 0 else 1
		if flash > 0 and shade and not Sfx.soft and math.random() < 0.5 then
			local cam = workspace.CurrentCamera.CFrame
			local flat = V(cam.LookVector.X, 0, cam.LookVector.Z)
			if flat.Magnitude > 0.1 then
				local at = V(cam.X, 0, cam.Z) + flat.Unit * 46 + V(math.random(-8, 8), 0, 0)
				struck = true
				shade:pose(CFrame.lookAt(at, V(cam.X, at.Y, cam.Z)), 0, 0, "reach")
				task.delay(0.55, function()
					struck = false
				end)
			end
		end
		task.delay(1.4, function()
			if inYard() or Yard.trip then
				Sfx.play("Thunder", if hall then 0.4 else 0.7, 0.8, 8)
			end
		end)
	end
	local mood = Lighting:FindFirstChild("Mood")
	if flash > 0 and mood then
		flash = math.max(0, flash - 0.03)
		local k = if flash > 0.75 or (flash < 0.55 and flash > 0.35) then 0.3 else 0
		mood.Brightness = if Sfx.soft then k * 0.3 else k
		mood.TintColor = if k > 0 then FLASH else C(236, 244, 236)
	end
end

-- небо над лікарнею: погода, вікна, тінь і гроза разом. Приїзд (Arrive.luau) користується цим самим
function Yard.sky(p, now, dt, o)
	weather(p, dt, o.hall, o.deep, o.dry)
	windows(now)
	watcher(p, now, dt, o.seen, o.near)
	storm(now, o.hall)
end
function Yard.clear()
	flash = 0
	if rain then
		rain.Drops.Enabled = false
	end
	if shade then
		shade:destroy()
		shade = nil
	end
end
function Yard.from(origin)
	O = origin
end

-- лампи блимають, підвішене хитається на вітрі, стулки воріт риплять
function Yard.sway(folder, now, gates)
	for i, lamp in CollectionService:GetTagged("YardLamp") do
		local l = lamp:FindFirstChildOfClass("PointLight")
		if l then
			local n = math.noise(now * 5, i * 7.3)
			l.Brightness = (if n > 0.42 then 0.15 else 1 + n * 0.3) * (lamp:GetAttribute("Base") or 1.5)
		end
	end
	for i, m in CollectionService:GetTagged("YardSway") do
		homes[m] = homes[m] or m:GetPivot()
		local k = 0.05 + math.max(0, math.noise(now * 0.4, i)) * 0.14
		m:PivotTo(homes[m] * A(math.sin(now * 1.5 + i) * k, 0, math.sin(now * 1.1 + i * 2) * k))
	end
	if gates then
		for name, side in { GateL = -1, GateR = 1 } do
			local leaf = folder:FindFirstChild(name)
			if leaf then
				homes[leaf] = homes[leaf] or leaf:GetPivot()
				leaf:PivotTo(homes[leaf] * A(0, side * math.sin(now * 0.6 + side) * 0.05, 0))
			end
		end
	end
end

-- ===== ВІРА ЗА СКЛОМ: лампи гаснуть одна за одною, вона щоразу ближче, удар у двері =====
local teasing = false
function Yard.tease()
	local folder = workspace:FindFirstChild("Lobby")
	local model = folder and folder:FindFirstChild("Teaser")
	if teasing or not model then
		return
	end
	teasing = true
	local lamps: any = {}
	for i = 1, 5 do
		local p = model:FindFirstChild("Lamp" .. i)
		lamps[i] = { p, p:FindFirstChildOfClass("PointLight"), p.Color }
	end
	local function set(i, on)
		local l = lamps[i]
		l[1].Color, l[2].Enabled = if on then l[3] else C(16, 17, 16), on
	end
	local c = Creature.new("nurse", workspace)
	local function stand(z, seconds, mood)
		local t = 0
		while t < seconds do
			local dt = RunService.Heartbeat:Wait()
			t += dt
			c:pose(CFrame.new(O + V(math.sin(z) * 0.8, 3, z)) * A(0, math.pi, 0), dt, 0, mood)
		end
	end
	for i = 5, 1, -1 do
		set(i, false)
		Sfx.at("Click", lamps[i][1].Position, 1.4, 0.6, 90, 3)
		task.wait(0.22)
	end
	task.wait(0.7)
	-- ближче з кожним спалахом. М'який режим страху: лишається далеко й не б'є
	local steps: { number } = if Sfx.soft then { 5, 4 } else { 5, 4, 2 }
	for _, i in steps do
		set(i, true)
		Sfx.at("Spark", lamps[i][1].Position, 0.9, 1.1, 90, 2)
		stand(-113 - i * 11 - 1, if i == 5 then 0.95 else 0.55, "idle")
		set(i, false)
		stand(-400, 0.32, "idle")
	end
	if not Sfx.soft then
		set(1, true)
		c.jaw = 1.1
		Sfx.at("Bang1", GLASS + V(0, 6, 0), 2, 0.9, 130, 4)
		Sfx.at("ScreamShort", GLASS + V(0, 7, -2), 1.1, 0.85, 110, 4)
		if (workspace.CurrentCamera.CFrame.Position - GLASS).Magnitude < 60 then
			Fx.shake(0.6)
		end
		stand(-116.4, 0.6, "reach")
		set(1, false)
	end
	c:destroy()
	task.wait(1.1)
	for i = 1, 5 do
		set(i, true)
		task.wait(0.12)
	end
	teasing = false
end

-- ===== безкінечний ліс =====
-- плитки дороги однакові, тож крок назад на одну плитку непомітний: туман ховає все далі
function Yard.wrap(root)
	local p = root.Position - O
	-- лише на самій дорозі: на початку гри гравець уже в лікарні, а InMatch сюди ще не долетів
	if p.Z < MapData.WRAP or p.Z > MapData.WRAP + MapData.TILE * 2 or math.abs(p.X) > 60 then
		return false
	end
	root.CFrame -= V(0, 0, MapData.TILE)
	Yard.loops += 1
	return true
end
-- на другому колі чути кроки позаду, на третьому хтось стоїть на дорозі
local function lost(root)
	if Yard.loops % 3 == 2 then
		task.spawn(function()
			for i = 1, 7 do
				Sfx.at("Step", root.Position + V(math.sin(i) * 2, -2, -13), 0.7, 1.1, 60, 2)
				task.wait(0.42)
			end
			Sfx.at("Whisper1", root.Position + V(0, 2, -6), 1.2, 1, 50, 6)
		end)
	elseif Yard.loops % 3 == 0 then
		task.spawn(function()
			local c = Creature.new("shadow", workspace)
			local at = O + V(0, 0, root.Position.Z - O.Z + 74)
			local t = 0
			while t < 14 and inYard() and (root.Position - at).Magnitude > 42 and (root.Position - at).Magnitude < 100 do
				local dt = RunService.Heartbeat:Wait()
				t += dt
				c:pose(CFrame.lookAt(at, V(root.Position.X, at.Y, root.Position.Z)), dt, 0, "idle")
			end
			c:destroy()
			Sfx.at("Cry", at + V(0, 5, 0), 0.9, 0.8, 120, 6)
		end)
	end
end

-- ===== ліфт поїхав: кабіна тремтить, лампа блимає, темрява =====
local function ride(folder)
	local i = player:GetAttribute("Ride")
	if not i then
		return
	end
	local m = folder:FindFirstChild("Lift" .. i)
	local lamp = m and m:FindFirstChild("CabinLamp")
	local l = lamp and lamp:FindFirstChildOfClass("PointLight")
	Sfx.play("Gate", 0.6, 1.2, 4)
	task.wait(1.1)
	Sfx.play("Thud", 1, 0.6)
	Fx.shake(0.5)
	for k = 1, 9 do
		if l then
			l.Enabled = k % 2 == 0
			lamp.Transparency = if l.Enabled then 0 else 0.8
		end
		Fx.shake(0.12)
		task.wait(0.13)
	end
	Fx.fade(0, 0.35)
	local stop = os.clock() + 14
	while player:GetAttribute("Ride") and os.clock() < stop do
		task.wait(0.1)
	end
	if l then
		l.Enabled, lamp.Transparency = true, 0
	end
	Fx.fade(1, 0.8)
end

-- «сніг» на екрані старого телевізора; on каже, чи його зараз хтось бачить
function Yard.snow(screen, on)
	local gui = Fx.make("SurfaceGui", { Name = "Snow", Face = Enum.NormalId.Front, CanvasSize = Vector2.new(200, 160), LightInfluence = 0, ClipsDescendants = true }, screen)
	local bars = {}
	for i = 1, 26 do
		bars[i] = Fx.make("Frame", { BorderSizePixel = 0, BackgroundColor3 = if i % 2 == 0 then C(230, 236, 240) else C(12, 14, 16) }, gui)
	end
	task.spawn(function()
		while screen.Parent do
			if on() then
				for _, b in bars do
					b.Position = UDim2.fromScale(math.random() * 1.1 - 0.2, math.random())
					b.Size = UDim2.fromScale(0.1 + math.random() * 0.6, 0.01 + math.random() * 0.05)
					b.BackgroundTransparency = 0.2 + math.random() * 0.6
				end
			end
			task.wait(0.07)
		end
	end)
end

-- тринадцяте фото: на ньому сам гравець. Підійдеш — обличчя перекреслене
local function portrait(folder)
	local frame = folder:FindFirstChild("Frame13")
	if not frame then
		return
	end
	local gui = Fx.make("SurfaceGui", { Name = "Photo", Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 50, LightInfluence = 0.6 }, frame)
	Fx.make("ImageLabel", { Name = "Face", Size = UDim2.fromScale(1, 0.84), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ImageColor3 = C(196, 172, 128), Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150` }, gui)
	Fx.make("TextLabel", { Name = "Number", Size = UDim2.fromScale(1, 0.18), Position = UDim2.fromScale(0, 0.82), BackgroundColor3 = C(26, 22, 18), BorderSizePixel = 0, TextColor3 = C(200, 40, 30), Font = Enum.Font.Oswald, TextScaled = true, Text = `13 · {player.DisplayName}` }, gui)
	local cross = Fx.make("Frame", { Name = "Cross", Size = UDim2.fromScale(1, 0.84), BackgroundTransparency = 1, Visible = false }, gui)
	for _, turn in { 24, -24 } do
		Fx.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.9, 0.05), Rotation = turn, BackgroundColor3 = C(130, 8, 6), BorderSizePixel = 0 }, cross)
	end
	return cross
end

function Yard.init()
	local folder, cross
	local sirenAt, crowAt, creakAt, teaseAt, chairAt = 0, os.clock() + 12, 0, 0, 0
	local entered = false
	local loops: any = {}

	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby")
		if workspace:GetAttribute("MatchServer") then
			return -- сервер матчу: лобі тут порожнє
		end
		folder = lobby
		cross = portrait(folder)
		if folder:FindFirstChild("TvScreen") then
			Yard.snow(folder.TvScreen, function()
				return inYard() and inHall(here())
			end)
		end
		player:GetAttributeChangedSignal("Ride"):Connect(function()
			ride(folder)
		end)
		-- вступ показуємо один раз за сеанс і не тим, хто повернувся з лікарні
		local seen = false
		pcall(function()
			seen = TeleportService:GetTeleportSetting("SeenIntro") == true
			TeleportService:SetTeleportSetting("SeenIntro", true)
		end)
		if not seen and inYard() then
			if not game:IsLoaded() then
				game.Loaded:Wait()
			end
			Yard.intro()
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		if not folder then
			return
		end
		local yard = inYard()
		if not loops.water then
			local spot = folder:FindFirstChild("Jet")
			if not spot then
				return
			end
			loops.water = Sfx.loop("Fountain", 0, 1, spot)
			loops.water.RollOffMaxDistance = 75
			loops.water.RollOffMinDistance = 9
			loops.wind = Sfx.loop("Wind", 0, 0.8)
			loops.rain = Sfx.loop("Rain", 0)
			loops.buzz = Sfx.loop("LampBuzz", 0)
		end
		local p, now = here(), os.clock()
		local hall = yard and inHall(p)
		loops.water.Volume = if yard then 0.7 else 0
		loops.wind.Volume = if not yard then 0 elseif hall then 0.08 else 0.25
		loops.rain.Volume = if not yard then 0 elseif hall then 0.1 else 0.3
		loops.buzz.Volume = if hall then 0.12 else 0
		if not yard then
			if not Yard.trip then
				Yard.clear()
			end
			return
		end
		Hud.showHelp(hall or p.Z < -113) -- у залі й у ліфтах
		Yard.sky(p, now, dt, {
			hall = hall,
			deep = math.clamp((p.Z - 84) / 60, 0, 1),
			seen = p.Z > -30 and p.Z < 120,
			near = p.Z < -2 and math.abs(p.X) < 40,
		})
		Yard.sway(folder, now, p.Z > 0 and p.Z < 150)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and Yard.wrap(root) then
			lost(root)
		end
		for i, w in CollectionService:GetTagged("YardWater") do
			w.Transparency = 0.38 + math.sin(now * 2.2 + i) * 0.07
		end
		for i, g in CollectionService:GetTagged("YardPoolLight") do
			local l = g:FindFirstChildOfClass("PointLight")
			if l then
				l.Brightness = 1.6 + math.noise(now * 2, i) * 1.4
			end
		end
		-- ліхтарі дороги світять лише поруч із гравцем: спалахують попереду, гаснуть за спиною
		for _, lamp in CollectionService:GetTagged("RoadLamp") do
			local away = math.abs(lamp.Position.Z - O.Z - p.Z)
			local reach = lamp:GetAttribute("Reach")
			local on = away < reach - 4 or (away < reach and math.noise(now * 9, 3) > 0)
			local l = lamp:FindFirstChildOfClass("PointLight")
			if l and l.Enabled ~= on then
				l.Enabled = on
				lamp.Material, lamp.Color = if on then Enum.Material.Neon else Enum.Material.Glass, if on then C(255, 196, 120) else C(24, 24, 26)
			end
		end
		-- вивіска: стара трубка тріщить і гасне
		for _, s in CollectionService:GetTagged("YardSign") do
			local on = math.noise(now * 3.1, 4.4) < 0.3 or math.noise(now * 30, 1.7) > 0
			s:FindFirstChildOfClass("PointLight").Brightness = if on then s:GetAttribute("Base") else 0.05
			s:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel").TextTransparency = if on then 0 else 0.75
		end
		if now > sirenAt then
			sirenAt = now + 0.08
			for _, s in CollectionService:GetTagged("YardSiren") do
				local on = (now * 1.7 + (s:GetAttribute("Phase") or 0) * 0.5) % 1 < 0.45
				local l = s:FindFirstChildOfClass("PointLight")
				if l then
					l.Brightness = if on then 1.8 else 0
				end
				s.Transparency = if on then 0 else 0.6
			end
		end
		if now > crowAt then
			crowAt = now + math.random(22, 45)
			if not hall then
				Sfx.at("Crow", O + V(math.random(-50, 50), 20, math.random(0, 60)), 0.8, 0.95, 160, 5)
			end
		end
		-- зала: двері риплять, коли заходиш; візок котиться сам; за склом з'являється Віра
		if hall then
			if not entered then
				entered = true
				teaseAt, chairAt = now + 6, now + 15
				Sfx.at("DoorCreak", O + V(0, 9, -66), 1.3, 0.75, 90, 4)
			end
			if now > teaseAt and not teasing then
				teaseAt = now + math.random(28, 50)
				task.spawn(Yard.tease)
			end
			if now > chairAt then
				chairAt = now + math.random(20, 40)
				local chair = folder:FindFirstChild("LobbyWheelchair")
				if chair then
					task.spawn(function()
						local from = chair:GetPivot()
						homes[chair] = homes[chair] or from
						local to = homes[chair] + V(math.random(-5, 4), 0, math.random(-5, 6))
						Sfx.at("DoorCreak", from.Position, 0.5, 2, 60, 3)
						for k = 1, 60 do
							local e = 1 - (1 - k / 60) ^ 2
							chair:PivotTo(from:Lerp(to, e))
							RunService.Heartbeat:Wait()
						end
					end)
				end
			end
		else
			entered = false
		end
		if cross then
			local close = (p - V(0, 12, -111)).Magnitude < 17
			if close and not cross.Visible then
				Sfx.at("Whisper2", O + V(0, 16, -111), 1, 1, 50, 5)
			end
			cross.Visible = close
		end
		-- гойдалка рипить у такт
		if now > creakAt then
			creakAt = now + 1.7
			if (p - V(46, 8, 34)).Magnitude < 60 then
				Sfx.at("DoorCreak", O + V(51, 11, 34), 0.35, 1.9 + math.random() * 0.2, 55, 1.2)
			end
		end
	end)
end

return Yard
