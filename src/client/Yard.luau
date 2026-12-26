--!nonstrict
-- ЖИВЕ ПОДВІР'Я в лобі: вступний проліт камери крізь ворота, вода, сирена швидкої, миготливі ліхтарі,
-- далека гроза, крук і той, хто дивиться з вікна. Усе лише на екрані гравця, сервер цим не займається.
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

local Yard = {}
local player = Players.LocalPlayer
local O = MapData.LOBBY
local FLASH = Color3.fromRGB(205, 215, 255)

local function inYard()
	return player:GetAttribute("InMatch") ~= true
end

-- стулки воріт: k = 0 зачинено, 1 відчинено
local function setGate(folder, k)
	for name, side in { GateL = -1, GateR = 1 } do
		local leaf = folder:FindFirstChild(name)
		if leaf then
			leaf:PivotTo(CFrame.new(O + Vector3.new(side * 11, 7.4, 78)) * CFrame.Angles(0, side * k * 1.35, 0))
		end
	end
end

-- точки прольоту: дорога в лісі -> крізь ворота -> над фонтаном -> лікарня -> за спину гравця
local PATH = {
	{ 0, Vector3.new(3, 9, 178), Vector3.new(0, 14, 78) },
	{ 4, Vector3.new(0, 8, 104), Vector3.new(0, 14, 10) },
	{ 7, Vector3.new(-3, 11, 62), Vector3.new(0, 14, 0) },
	{ 10, Vector3.new(-20, 20, 34), Vector3.new(4, 24, -60) },
	{ 13, Vector3.new(0, 9, 70), Vector3.new(0, 6, 40) },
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

function Yard.intro(folder)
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
	local t, creak, slam = 0, false, false
	while t < PATH[#PATH][1] and not skip and inYard() do
		t += task.wait()
		cam.CameraType = Enum.CameraType.Scriptable
		local pos, look = pathAt(t)
		cam.CFrame = CFrame.lookAt(O + pos, O + look)
		setGate(folder, math.clamp((t - 1.5) / 3, 0, 1) - math.clamp((t - 7.4) / 0.5, 0, 1))
		if t > 1.4 and not creak then
			creak = true
			Sfx.at("Gate", O + Vector3.new(0, 8, 78), 1.2, 0.8, 200, 6)
		end
		if t > 7.8 and not slam then
			slam = true
			Sfx.at("DoorSlam", O + Vector3.new(0, 8, 78), 2, 0.7, 260, 6)
			Fx.shake(0.4)
		end
		for _, c in CAPTIONS do
			if t > c[1] and t < c[1] + 4 and caption.Text ~= c[2] and caption:GetAttribute("From") ~= c[1] then
				caption:SetAttribute("From", c[1])
				caption.Text = c[2]
				Sfx.play("Paper", 0.6)
			end
		end
	end
	setGate(folder, 0)
	tap:Disconnect()
	bars:Destroy()
	Hud.hide(false)
	if inYard() then
		cam.CameraType = Enum.CameraType.Custom
	end
	Fx.setBlack(1)
end

function Yard.init()
	local folder
	local sirenAt, crowAt, stormAt, watcherAt, creakAt = 0, os.clock() + 12, os.clock() + 20, os.clock() + 15, 0
	local flash = 0
	local loops: any = {}
	local home

	task.spawn(function()
		folder = workspace:WaitForChild("Lobby")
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
			Yard.intro(folder)
		end
	end)

	RunService.Heartbeat:Connect(function()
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
		end
		loops.water.Volume = if yard then 0.7 else 0
		loops.wind.Volume = if yard then 0.25 else 0
		if not yard then
			if flash > 0 then
				flash = 0
			end
			return
		end
		local now = os.clock()
		for i, w in CollectionService:GetTagged("YardWater") do
			w.Transparency = 0.38 + math.sin(now * 2.2 + i) * 0.07
		end
		for i, p in CollectionService:GetTagged("YardPoolLight") do
			local l = p:FindFirstChildOfClass("PointLight")
			if l then
				l.Brightness = 1.6 + math.noise(now * 2, i) * 1.4
			end
		end
		for i, lamp in CollectionService:GetTagged("YardLamp") do
			local l = lamp:FindFirstChildOfClass("PointLight")
			if l then
				local n = math.noise(now * 5, i * 7.3)
				l.Brightness = (if n > 0.42 then 0.15 else 1 + n * 0.3) * (lamp:GetAttribute("Base") or 1.5)
			end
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
			Sfx.at("Crow", O + Vector3.new(math.random(-50, 50), 20, math.random(0, 60)), 0.8, 0.95, 160, 5)
		end
		-- блискавка освітлює двір, грім доходить пізніше
		if now > stormAt then
			stormAt = now + math.random(28, 55)
			flash = 1
			task.delay(1.4, function()
				if inYard() then
					Sfx.play("Thunder", 0.7, 0.8, 8)
				end
			end)
		end
		local mood = Lighting:FindFirstChild("Mood")
		if flash > 0 and mood then
			flash = math.max(0, flash - 0.03)
			local k = if flash > 0.75 or (flash < 0.55 and flash > 0.35) then 0.3 else 0
			mood.Brightness = if Sfx.soft then k * 0.3 else k
			mood.TintColor = if k > 0 then FLASH else Color3.fromRGB(236, 244, 236)
		end
		-- силует у червоному вікні повільно переходить, доки ніхто не дивиться впритул
		local watcher = folder:FindFirstChild("Watcher")
		if watcher and watcher.PrimaryPart then
			home = home or watcher.PrimaryPart.CFrame
			if now > watcherAt then
				watcherAt = now + math.random(9, 20)
				local x = (math.random() - 0.5) * 5 - 1.5
				watcher:PivotTo(home * CFrame.new(x, 0, if math.random() < 0.25 then 3 else 0))
			end
		end
		-- гойдалка рипить у такт
		if now > creakAt then
			creakAt = now + 1.7
			local cam = workspace.CurrentCamera.CFrame.Position
			if (cam - (O + Vector3.new(46, 8, 34))).Magnitude < 60 then
				Sfx.at("DoorCreak", O + Vector3.new(51, 11, 34), 0.35, 1.9 + math.random() * 0.2, 55, 1.2)
			end
		end
	end)
end

return Yard
