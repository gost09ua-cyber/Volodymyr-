--!nonstrict
-- ПРИЇЗД на екрані гравця: дощ і гроза, тінь у червоному вікні, двигун, аварійка, сніг на моніторах фургона.
-- Фургон, ліс, подвір'я й двері будує та рухає сервер (server/Arrive), лікарня така сама, як у лобі (Yard).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local MapData = require(game:GetService("ReplicatedStorage").Shared.MapData)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local World = require(script.Parent.World)
local Creature = require(script.Parent.Creature)
local Yard = require(script.Parent.Yard)

local Arrive = {}
local player = Players.LocalPlayer
local C, V = Color3.fromRGB, Vector3.new
local DOOR = V(72, 7, 206.8) -- вхід до лікарні
Arrive.FAR = V(72, 0, 128) -- там у темному коридорі хтось стоїть, доки не ввімкнеться світло

local function outside()
	local match = workspace:FindFirstChild("Match")
	return match and match:FindFirstChild("Outside")
end
local function floorOf(folder)
	local van = folder and folder:FindFirstChild("Van")
	return van and van:FindFirstChild("Floor")
end
-- чи точка всередині фургона
local function inVan(floor, p)
	local rel = floor.CFrame:PointToObjectSpace(p)
	return math.abs(rel.X) < 4.2 and math.abs(rel.Z) < 9.8 and rel.Y > 0 and rel.Y < 8.5
end

-- текст вступу згас: гравець дивиться просто на двері фургона, за вікном ліс і дощ.
-- На телефоні — на саму ручку: тоді кнопка «Вийти» посеред екрана, а не під кнопкою «ПРИСІСТИ»
function Arrive.face()
	local folder = outside()
	local at = folder and folder:FindFirstChild(if Hud.phone then "VanHandle" else "VanGlass", true)
	local cam = workspace.CurrentCamera
	if at and workspace:GetAttribute("Arrive") then
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, V(at.Position.X, cam.CFrame.Position.Y - 0.2, at.Position.Z))
	end
end

-- екран режисера: він уже бачить лікарню. Єдине червоне вікно, і в ньому хтось є
local function camera(screen)
	local gui = Fx.make("SurfaceGui", { Name = "Live", Face = Enum.NormalId.Front, CanvasSize = Vector2.new(200, 160), LightInfluence = 0, ClipsDescendants = true }, screen)
	local function box(x, y, w, h, color)
		return Fx.make("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BorderSizePixel = 0 }, gui)
	end
	box(0, 0, 200, 160, C(24, 32, 44))
	box(0, 118, 200, 42, C(12, 15, 18))
	box(18, 52, 164, 66, C(58, 62, 66))
	box(86, 38, 28, 80, C(70, 74, 78))
	for row = 0, 2 do
		for i = 0, 5 do
			box(26 + i * 25 + (if i > 2 then 10 else 0), 58 + row * 20, 12, 13, C(16, 20, 26))
		end
	end
	local red = box(93, 60, 14, 18, C(190, 24, 18))
	local shade = box(98, 65, 4, 13, C(10, 4, 4))
	local line = box(0, 0, 200, 7, C(200, 214, 226))
	line.BackgroundTransparency = 0.86
	local dot = box(160, 12, 9, 9, C(230, 30, 24))
	Fx.make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	Fx.make("TextLabel", { Text = "CAM 1", Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(70, 20), BackgroundTransparency = 1, TextColor3 = C(214, 222, 228), Font = Enum.Font.Code, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left }, gui)
	return function(now)
		line.Position = UDim2.fromOffset(0, now * 46 % 170 - 8)
		dot.Visible = now % 1 < 0.6
		local there = now % 9 < 7.4 -- тінь то стоїть, то зникає разом зі світлом
		shade.Visible, red.BackgroundTransparency = there, if now % 9 > 7.2 and now % 9 < 7.7 then 0.9 else 0
	end
end

-- фургон живе: махають двірники, крутяться бобіни, режисер хитає головою
local homes = {}
local function living(now)
	local function move(name, turn)
		for i, p in CollectionService:GetTagged(name) do
			homes[p] = homes[p] or (if p:IsA("Model") then p:GetPivot() else p.CFrame)
			local cf = homes[p] * turn(i)
			if p:IsA("Model") then
				p:PivotTo(cf)
			else
				p.CFrame = cf
			end
		end
	end
	local swing = CFrame.Angles(0, 0, 0.35 - math.sin(now * 2.6) * 0.72)
	move("VanWiper", function()
		return swing
	end)
	move("VanReel", function(i)
		return CFrame.Angles(now * (1.6 + i % 3 * 0.3), 0, 0)
	end)
	local nod = CFrame.Angles(math.sin(now * 1.1) * 0.05 + 0.04, math.noise(now * 0.3, 2.5) * 0.7, 0)
	move("VanDirector", function()
		return nod
	end)
end

-- двері відчинились, а струму ще немає: у кінці коридору видно постать. Світло доходить до неї, а там нікого.
-- Ні крику, ні удару: це ще спокійна частина гри
local ghost: any, seen, fade = nil, false, 0
local function figure(cam, now, dt)
	if workspace:GetAttribute("Arrive") == "open" then
		fade = now + 1.3 -- стільки світло йде від дверей до неї
		if not seen and not Sfx.soft then
			seen, ghost = true, Creature.new("shadow", workspace)
		end
	elseif not ghost then
		seen = false
	end
	if not ghost then
		return
	end
	if now > fade or (cam - Arrive.FAR).Magnitude < 44 then
		ghost:destroy()
		ghost = nil
	else
		ghost:pose(CFrame.lookAt(Arrive.FAR, V(cam.X, 0, cam.Z)), dt, 0, "idle")
	end
end

function Arrive.init()
	local loops: any, night: any
	local screens = {}
	local crowAt, blinkAt, lit = 0, 0, false
	local live: any

	local function start(folder, floor)
		Yard.trip = true
		Yard.from(MapData.FRONT)
		crowAt = os.clock() + 14
		loops = {
			rain = Sfx.loop("Rain", 0),
			wind = Sfx.loop("Wind", 0, 0.8),
			engine = Sfx.loop("Generator", 0.55, 0.62, floor),
		}
		loops.engine.RollOffMaxDistance, loops.engine.RollOffMinDistance = 95, 8
		-- з освітленої приймальні надворі видно лише ніч
		night = Fx.make("Part", { Name = "NightDoor", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = V(14, 14, 0.1), Position = DOOR, Color = C(6, 8, 13), Material = Enum.Material.SmoothPlastic, Transparency = 1 }, folder)
		for _, s in CollectionService:GetTagged("VanScreen") do
			if not screens[s] then
				screens[s] = true
				if s:GetAttribute("Kind") == "camera" then
					live = camera(s)
					continue
				end
				Yard.snow(s, function()
					return inVan(floor, workspace.CurrentCamera.CFrame.Position)
				end)
			end
		end
	end
	local function stop()
		Yard.trip = false
		Yard.clear()
		Yard.from(MapData.LOBBY)
		for _, s in loops do
			s:Destroy()
		end
		if ghost then
			ghost:destroy()
			ghost = nil
		end
		loops, live = nil, nil
		table.clear(screens)
		table.clear(homes)
	end

	RunService.Heartbeat:Connect(function(dt)
		local folder = if player:GetAttribute("InMatch") and workspace:GetAttribute("Outside") then outside() else nil
		local floor = floorOf(folder)
		if not floor then
			if loops then
				stop()
			end
			return
		end
		if not loops then
			start(folder, floor)
		end
		local now = os.clock()
		local cam = workspace.CurrentCamera.CFrame.Position
		local out, van = World.out, inVan(floor, cam)
		loops.rain.Volume = if van then 0.2 elseif out then 0.34 else 0.07
		loops.rain.PlaybackSpeed = if van then 0.8 else 1 -- по даху фургона дощ стукає глухіше
		loops.wind.Volume = if van then 0.07 elseif out then 0.26 else 0.05
		night.Transparency = if out or workspace:GetAttribute("Arrive") then 1 else 0.18

		figure(cam, now, dt)
		if out then
			local p = cam - MapData.FRONT
			local x = cam.X - MapData.GATE_X
			Yard.sky(p, now, dt, {
				hall = false,
				deep = math.clamp(-x / 110, 0, 1) * 0.7,
				dry = if van then 34 else 0,
				seen = x > -70,
				near = math.abs(p.X) < 34,
			})
			Yard.sway(folder, now, x > -90)
			if now > crowAt then
				crowAt = now + math.random(16, 30)
				Sfx.at("Crow", cam + V(math.random(-40, 40), 22, math.random(-40, 40)), 0.7, 0.95, 160, 5)
			end
		else
			Yard.clear()
		end
		if (cam - floor.Position).Magnitude < 90 then
			living(now)
			if live and van then
				live(now)
			end
		end
		if now > blinkAt then
			blinkAt, lit = now + 0.5, not lit
			for _, b in CollectionService:GetTagged("VanBlinker") do
				b.Transparency = if lit then 0 else 0.7
			end
			if van then
				Sfx.play("Click", 0.1, if lit then 0.7 else 0.55, 1)
			end
		end
	end)
end

return Arrive
