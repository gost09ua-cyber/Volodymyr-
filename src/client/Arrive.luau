--!nonstrict
-- ПРИЇЗД на екрані гравця: дощ і гроза, тінь у червоному вікні, двигун, аварійка, сніг на моніторах фургона.
-- Фургон, ліс, подвір'я й двері будує та рухає сервер (server/Arrive), лікарня така сама, як у лобі (Yard).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local MapData = require(game:GetService("ReplicatedStorage").Shared.MapData)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local World = require(script.Parent.World)
local Yard = require(script.Parent.Yard)

local Arrive = {}
local player = Players.LocalPlayer
local C, V = Color3.fromRGB, Vector3.new
local DOOR = V(72, 7, 206.8) -- вхід до лікарні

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

-- текст вступу згас: гравець дивиться просто на двері фургона
function Arrive.face()
	local folder = outside()
	local handle = folder and folder:FindFirstChild("VanHandle", true)
	local cam = workspace.CurrentCamera
	if handle and workspace:GetAttribute("Arrive") then
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, V(handle.Position.X, cam.CFrame.Position.Y - 0.3, handle.Position.Z))
	end
end

function Arrive.init()
	local loops: any, night: any
	local screens = {}
	local crowAt, blinkAt, lit = 0, 0, false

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
		loops = nil
		table.clear(screens)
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
