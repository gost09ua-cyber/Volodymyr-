--!nonstrict
-- РЕЖИСЕР СКРІМЕРІВ. Стежить за напругою і вирішує, коли й чим налякати. Усе локально для кожного гравця.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local Creature = require(script.Parent.Creature)
local Controls = require(script.Parent.Controls)
local World = require(script.Parent.World)
local Story = require(script.Parent.Story)
local Arrive = require(script.Parent.Arrive)
local Thirteen = require(script.Parent.Thirteen)
local Text = require(Shared.Story)

local Scares = { strong = {}, soft = {} }
local player = Players.LocalPlayer
local running = false -- один скрімер за раз
local caughtNow = false

local function flat(v)
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
end
local function eye()
	return workspace.CurrentCamera.CFrame
end
local function floorPos(p)
	return Vector3.new(p.X, 0.1, p.Z)
end
local function ok()
	return Controls.playing() and not caughtNow and not Story.telling
end

-- точка попереду гравця на підлозі, якщо туди є пряма видимість
local function ahead(dist)
	local e = eye()
	local p = floorPos(e.Position) + flat(e.LookVector) * dist
	if World.nav:clear(floorPos(e.Position), p, 1.3) then
		return p
	end
	return nil
end
local function facing(pos)
	local target = floorPos(eye().Position)
	if (target - pos).Magnitude < 0.05 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, target)
end

local function faceLight(creature, color)
	local p = Fx.make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, creature.model)
	Fx.make("PointLight", { Color = color or Color3.fromRGB(255, 170, 130), Range = 9, Brightness = 1.3 }, p)
	return p
end

-- обличчя кидається просто в камеру
local function lunge(style, duration, from)
	local c = Creature.new(style, workspace)
	c.jaw = 0.4
	local lamp = faceLight(c, if style == "shadow" then Color3.fromRGB(255, 60, 40) else nil)
	Hud.hide(true) -- на мить лишається тільки обличчя
	local t = 0
	while t < duration do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		local k = math.min(1, t / 0.16)
		local dist = (from or 9) + (2.1 - (from or 9)) * k * k
		c.jaw = 0.4 + k * 1.1 + math.sin(t * 60) * 0.12
		local shiver = CFrame.new(math.noise(t * 40, 1) * 0.35, math.noise(t * 40, 2) * 0.3, 0)
		local e = eye()
		c:faceAt(e * CFrame.new(0, -0.15, -dist) * shiver * CFrame.Angles(0, math.pi, math.noise(t * 30, 3) * 0.5), dt)
		lamp.CFrame = e * CFrame.new(0, -0.9, -0.5) -- світло знизу: тіні страшніші
	end
	Hud.hide(false)
	c:destroy()
end

-- веде істоту від from до to; shape перетворює точку на підлозі в позу
local function approach(c, from, to, duration, shape, lamp)
	local t = 0
	local speed = (to - from).Magnitude / duration
	while t < duration and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		local pos = from:Lerp(to, math.min(1, t / duration))
		local at = facing(pos)
		c:pose(shape(at), dt, speed * dt, "chase")
		if lamp then
			lamp.CFrame = at * CFrame.new(0, 4.5, -4)
		end
	end
end

-- фінал сильного скрімера: крик і обличчя в камеру
local function finish(from)
	if ok() then
		Sfx.scream(if math.random() < 0.5 then "Scream1" else "Scream2", 1.7, 1.05 + math.random() * 0.2, 3)
		Sfx.scream("ScareHit", 1.2)
		Fx.shake(1)
		lunge("nurse", 0.75, from)
	end
	return true
end

-- ===== СИЛЬНІ =====
function Scares.strong.lunge()
	World.blackout(1)
	Sfx.play("Breath", 0.8)
	task.wait(0.9)
	if not ok() then
		return true
	end
	Sfx.scream("Scream1", 1.6, 1.1, 3)
	Sfx.scream("ScareHit", 1.4)
	Fx.shake(1)
	lunge("nurse", 0.95)
	return true
end

-- хтось стоїть за спиною. Поки не обернешся
function Scares.strong.behind()
	local e = eye()
	local back = floorPos(e.Position) - flat(e.LookVector) * 7
	if not World.nav:clear(floorPos(e.Position), back, 1) then
		return false
	end
	local c = Creature.new("nurse", workspace)
	c:pose(facing(back), 0, 0, "idle")
	Sfx.at("Whisper1", back + Vector3.new(0, 5, 0), 1.6, 1, 60, 9)
	if math.random() < 0.6 then
		Hud.bigText("НЕ ОБЕРТАЙСЯ", nil, 1.2)
	end
	local t = 0
	while t < 9 and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		c:pose(facing(back), dt, 0, "idle")
		local now = eye()
		local to = back - floorPos(now.Position)
		if to.Magnitude > 34 then
			break
		end
		if flat(now.LookVector):Dot(flat(to)) > 0.72 then
			c:destroy()
			Sfx.scream("Scream2", 1.7, 1.15, 3.5)
			Fx.shake(1)
			lunge("nurse", 0.8, math.max(4, to.Magnitude))
			return true
		end
	end
	c:destroy()
	return true
end

-- силует у кінці коридору: світло гасне — він ближче
function Scares.strong.stalker()
	local far = ahead(40) or ahead(30)
	if not far then
		return false
	end
	local c = Creature.new("nurse", workspace)
	local start = floorPos(eye().Position)
	c:pose(facing(far), 0, 0, "idle")
	Sfx.play("FearHit", 0.7, 1, 6)
	for _, frac in { 1, 0.62, 0.32 } do
		local pos = start:Lerp(far, frac)
		local t = 0
		while t < (if frac == 1 then 1.7 else 0.9) and ok() do
			local dt = RunService.RenderStepped:Wait()
			t += dt
			c:pose(facing(pos), dt, 0, if frac < 0.5 then "reach" else "idle")
		end
		World.blackout(0.35)
		Fx.setBlack(0)
		Sfx.play("Spark", 0.5, 1.2, 2)
		task.wait(0.28)
		Fx.setBlack(1)
	end
	c:destroy()
	if ok() then
		Sfx.scream("Scream1", 1.6, 1.2, 3)
		Fx.shake(1)
		lunge("nurse", 0.7, 5)
	end
	return true
end

-- тіло падає зі стелі й гойдається перед обличчям
function Scares.strong.hanging()
	local pos = ahead(7)
	if not pos then
		return false
	end
	local c = Creature.new("nurse", workspace)
	c.jaw = 1.2
	Sfx.at("Thud", pos + Vector3.new(0, 8, 0), 2, 0.8, 80)
	Sfx.scream("ScreamShort", 1.3, 0.9)
	Sfx.scream("ScareHit", 1)
	Fx.shake(0.8)
	local base = facing(pos)
	local t = 0
	while t < 2.6 and not caughtNow do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		local drop = math.max(0, 1 - t / 0.13) * 9
		local sway = math.sin(t * 5) * 0.25 * math.exp(-t * 0.5)
		-- догори ногами, обличчя на рівні очей
		c:pose(base * CFrame.new(0, 13 + drop, 0) * CFrame.Angles(sway, 0, math.pi), dt, 0, "idle")
	end
	World.blackout(0.6)
	c:destroy()
	return true
end

-- йде на тебе по СТЕЛІ, догори ногами
function Scares.strong.ceiling()
	local far = ahead(34) or ahead(26)
	if not far then
		return false
	end
	local c = Creature.new("nurse", workspace)
	c.jaw = 0.9
	local lamp = faceLight(c)
	local start = floorPos(eye().Position)
	Sfx.at("Growl2", far + Vector3.new(0, 8, 0), 1.8, 0.7, 120, 6)
	approach(c, far, start:Lerp(far, 0.2), 2.3, function(at)
		return at * CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, math.pi)
	end, lamp)
	c:destroy()
	return finish(5)
end

-- повзе підлогою, швидко, як павук
function Scares.strong.crawler()
	local far = ahead(36) or ahead(27)
	if not far then
		return false
	end
	local c = Creature.new("nurse", workspace)
	c.jaw, c.headPitch = 1, 1.15
	local lamp = faceLight(c)
	local start = floorPos(eye().Position)
	Sfx.at("Growl1", far, 2, 1.1, 120, 4)
	task.spawn(function()
		for i = 1, 7 do
			Sfx.at("Step", far:Lerp(start, i / 8), 1.8, 1.5, 100, 2)
			task.wait(0.17)
		end
	end)
	approach(c, far, start:Lerp(far, 0.16), 1.35, function(at)
		return at * CFrame.new(0, 0.3, 3.5) * CFrame.Angles(-1.25, 0, 0)
	end, lamp)
	c:destroy()
	return finish(5)
end

-- ліхтарик гасне... вмикається — а вона вже стоїть перед тобою
function Scares.strong.reveal()
	local spot = ahead(6)
	if not spot then
		return false
	end
	Controls.deadUntil = os.clock() + 2.4
	World.blackout(2.4)
	Sfx.play("Click", 0.8, 0.8, 3)
	task.wait(0.7)
	Sfx.play("Breath", 1.1, 0.85, 6)
	task.wait(1.7)
	spot = ahead(6)
	if not ok() or not spot then
		return true
	end
	local c = Creature.new("nurse", workspace)
	local lamp = faceLight(c)
	Sfx.play("Click", 0.8, 1, 3)
	Sfx.scream("FearHit", 1.3, 1.2, 4)
	Hud.hide(true)
	local t = 0
	-- просто стоїть і дивиться. Це найгірше
	while t < 1.1 and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		-- вона вища за двері: нахиляємо, щоб обличчя було навпроти твого
		local now = eye().Position
		local target = Vector3.new(spot.X, now.Y + 0.2, spot.Z)
		c:faceAt(CFrame.lookAt(target, now), dt, "idle")
		lamp.CFrame = CFrame.new(target:Lerp(now, 0.45) - Vector3.new(0, 1, 0))
	end
	Hud.hide(false)
	c:destroy()
	return finish(4)
end

-- світло блимає — і навколо стоять вони всі
function Scares.strong.crowd()
	local e = eye()
	local center, look = floorPos(e.Position), flat(e.LookVector)
	local spots = {}
	for i = -3, 3 do
		for _, d in { 15, 11, 8 } do
			local p = center + CFrame.Angles(0, i * 0.3, 0):VectorToWorldSpace(look) * d
			if World.nav:clear(center, p, 1.2) then
				table.insert(spots, p)
				break
			end
		end
	end
	if #spots < 3 then
		return false
	end
	World.blackout(0.5)
	Fx.setBlack(0)
	Sfx.play("Spark", 0.8, 0.8, 2)
	task.wait(0.35)
	local all = {}
	for _, p in spots do
		local c = Creature.new("shadow", workspace)
		table.insert(all, { c = c, p = p })
	end
	Fx.setBlack(1)
	Sfx.play("Whisper1", 1.4, 1.2, 5)
	Sfx.scream("FearHit", 1, 1, 4)
	local t = 0
	while t < 1.8 and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		for _, it in all do
			it.c:pose(facing(it.p) * CFrame.new(0, -2, 0), dt, 0, if t > 1.1 then "reach" else "idle")
		end
	end
	Fx.setBlack(0)
	for _, it in all do
		it.c:destroy()
	end
	task.wait(0.25)
	Fx.setBlack(1)
	return finish(4)
end

-- тінь біжить просто крізь тебе
function Scares.strong.charge()
	local far = ahead(44) or ahead(32)
	if not far then
		return false
	end
	local c = Creature.new("shadow", workspace)
	c.jaw = 1.2
	Sfx.scream("Scream3", 1.3, 1.15, 3)
	local start = floorPos(eye().Position)
	approach(c, far, start:Lerp(far, 0.05), 0.95, function(at)
		return at
	end)
	c:destroy()
	if ok() then
		Sfx.scream("ScareHit", 1.4)
		Fx.shake(1)
		World.blackout(0.8)
	end
	return true
end

-- ===== ТИХІ =====
function Scares.soft.runner()
	local e = eye()
	for _, d in { 34, 26, 20 } do
		local mid = ahead(d)
		if mid then
			local side = Vector3.new(-flat(e.LookVector).Z, 0, flat(e.LookVector).X) * (if math.random() < 0.5 then 1 else -1)
			local from, to = mid - side * 5, mid + side * 8
			local c = Creature.new("shadow", workspace)
			Sfx.at("Step", mid, 2, 1.3, 90, 2)
			Sfx.play("Whisper2", 0.6, 1.4, 3)
			local t = 0
			while t < 0.55 do
				local dt = RunService.RenderStepped:Wait()
				t += dt
				c:pose(CFrame.lookAt(from, to) + (to - from) * math.min(1, t / 0.55), dt, 24 * dt, "chase")
			end
			c:destroy()
			return true
		end
	end
	return false
end

function Scares.soft.banging()
	local around = eye().Position
	for _ = 1, math.random(3, 5) do
		local a = math.random() * math.pi * 2
		Sfx.at(if math.random() < 0.5 then "Bang1" else "DoorSlam", around + Vector3.new(math.cos(a), 0, math.sin(a)) * 16, 1.6, 0.8 + math.random() * 0.3, 90, 4)
		Fx.shake(0.28)
		World.blackout(0.15)
		task.wait(0.25 + math.random() * 0.4)
	end
	return true
end

function Scares.soft.laugh()
	local e = eye()
	local pos = e.Position - flat(e.LookVector) * 14
	Sfx.at(if math.random() < 0.5 then "Laugh1" else "Laugh2", pos, 1.5, 0.8, 80, 10)
	if math.random() < 0.4 then
		Sfx.at("MusicBox", pos, 0.7, 0.6, 90, 14)
	end
	return true
end

function Scares.soft.whisper()
	local lines = { "Я ТЕБЕ БАЧУ", "ОБЕРНИСЬ", "ТИ НЕ ВИЙДЕШ", "ЛЯГАЙ У ЛІЖКО", "ВОНА ПОРУЧ", "ЧОМУ ТИ ТУТ?" }
	Sfx.play("Whisper1", 0.9, 0.95, 8)
	Hud.bigText(lines[math.random(#lines)], Color3.fromRGB(140, 14, 10), 0.8)
	return true
end

function Scares.soft.knock()
	local e = eye()
	Sfx.at("Knock", e.Position + e.RightVector * 9 * (if math.random() < 0.5 then 1 else -1), 1.8, 0.9, 70, 5)
	return true
end

function Scares.soft.blackout()
	Sfx.play("Spark", 0.7, 0.8, 3)
	World.blackout(4)
	task.wait(1.2)
	Sfx.play("Breath", 0.9, 0.9)
	return true
end

-- обличчя на одну мить. Чи здалося?
function Scares.soft.flash()
	Sfx.scream("ScareHit", 0.9, 1.3, 2)
	Fx.shake(0.4)
	lunge("nurse", 0.2, 3)
	return true
end

-- стоїть удалині й дивиться. Підійдеш — зникне
function Scares.soft.watcher()
	local spot = ahead(38) or ahead(30) or ahead(24)
	if not spot then
		return false
	end
	local c = Creature.new("shadow", workspace)
	Sfx.at("Whisper2", spot + Vector3.new(0, 6, 0), 1.6, 0.8, 90, 6)
	local t = 0
	while t < 5 and ok() and (spot - floorPos(eye().Position)).Magnitude > 17 do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		c:pose(facing(spot), dt, 0, "idle")
	end
	World.blackout(0.4)
	c:destroy()
	return true
end

-- кроки за спиною, дедалі швидші... і тиша
function Scares.soft.follower()
	for i = 1, 8 do
		if not ok() then
			return true
		end
		local e = eye()
		Sfx.at("Step", floorPos(e.Position) - flat(e.LookVector) * (20 - i * 2.1), 1.3 + i * 0.12, 0.8 + i * 0.04, 80, 2)
		task.wait(0.52 - i * 0.045)
	end
	task.wait(0.9)
	Sfx.play("Gasp", 1.2, 0.6, 3)
	return true
end

-- у шафі: вона зазирає крізь щілини
function Scares.peek()
	local e = eye()
	local low = player:GetAttribute("UnderBed") == true
	local pos = floorPos(e.Position) + flat(e.LookVector) * (if low then 4 else 5.2)
	local side = flat(e.RightVector) * (if math.random() < 0.5 then -1 else 1)
	local c = Creature.new("nurse", workspace)
	local lamp = faceLight(c, Color3.fromRGB(150, 160, 170))
	Sfx.play("Breath", 1.1, 0.85)
	local t = 0
	while t < 2.6 and player:GetAttribute("Hidden") and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		local now = eye()
		local rise = math.clamp(t / 0.7, 0, 1) - math.clamp((t - 2) / 0.6, 0, 1)
		local target, roll
		if low then
			-- під ліжком: лягає щокою на підлогу й зазирає збоку
			target = Vector3.new(pos.X, now.Position.Y + 0.05, pos.Z) + side * (1 - rise) * 5
			roll = CFrame.Angles(0, 0, math.rad(82) * (if side:Dot(now.RightVector) > 0 then 1 else -1))
		else
			target, roll = Vector3.new(pos.X, now.Position.Y - 4 + rise * 4, pos.Z), CFrame.new()
		end
		c:faceAt(CFrame.lookAt(target, Vector3.new(now.Position.X, target.Y, now.Position.Z)) * roll, dt, "idle")
		lamp.CFrame = CFrame.new(target:Lerp(now.Position, 0.4))
	end
	c:destroy()
	return true
end

-- ===== тебе спіймали =====
-- напав манекен: його лице просто перед очима, голова сіпається
local function dollFace(at)
	local live = workspace:FindFirstChild("LiveMannequin", true)
	if not live then
		return false
	end
	local m = live:Clone()
	for _, p in m:GetDescendants() do
		if p:IsA("Weld") then
			p:Destroy()
		elseif p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	local head = m:FindFirstChild("Head")
	m.PrimaryPart = head.PrimaryPart
	local lamp = Fx.make("PointLight", { Color = Color3.fromRGB(255, 190, 160), Range = 10, Brightness = 1.6 }, head.PrimaryPart)
	m.Parent = workspace
	local t = 0
	while t < 1.5 do
		t += task.wait()
		local near = 4.2 - math.min(1, t / 0.18) * 2.3
		local jerk = math.floor(t * 14)
		local turn = CFrame.Angles(math.noise(jerk, 1) * 0.25, math.pi + math.noise(jerk, 2) * 0.35, math.noise(jerk, 3) * 0.6)
		m:PivotTo(at * CFrame.new(0, -0.8, -near) * turn)
		lamp.Brightness = 1.2 + math.random()
	end
	m:Destroy()
	return true
end

local function onCaught(livesLeft, kind, spare)
	caughtNow = true
	Hud.closeSafe()
	if kind == "thirteen" then
		Thirteen.dream(livesLeft, spare)
		caughtNow = false
		return
	end
	local cam = workspace.CurrentCamera
	local frozen = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	Sfx.scream("Scream1", 2, if kind == "mannequin" then 0.8 else 1, 3)
	Sfx.scream("ScareHit", 1.6)
	Fx.setBlack(0)
	task.wait(0.12)
	Fx.setBlack(1)
	Fx.shake(1)
	task.spawn(function()
		for _ = 1, 6 do
			Fx.shake(0.4)
			task.wait(0.2)
		end
	end)
	cam.CFrame = frozen
	if not (kind == "mannequin" and dollFace(frozen)) then
		lunge("nurse", 1.5, 6)
	end
	Fx.setBlack(0)
	Sfx.play("Thud", 1, 0.7)
	task.wait(1.15) -- за цей час сервер переносить нас на початок
	cam.CameraType = Enum.CameraType.Custom
	if livesLeft > 0 then
		Hud.bigText(`ТИ ПРОКИНУВСЯ. ЖИТТІВ: {livesLeft}`, Color3.fromRGB(220, 210, 190), 1.6)
	else
		Hud.bigText("ТИ ЗАЛИШИВСЯ ТУТ НАЗАВЖДИ", nil, 2.4)
	end
	Fx.fade(1, 1.6)
	caughtNow = false
end

local function runScare(fn)
	if running then
		return false
	end
	running = true
	local success, result = pcall(fn)
	running = false
	if not success then
		Hud.hide(false)
		Fx.setBlack(1)
		warn("[Скрімер]", result)
	end
	return success and result
end

-- ТИША ПЕРЕД СКРІМЕРОМ: гул зникає, ліхтарик блимає, позаду хтось ступає щораз ближче.
-- Інколи після цього нічого не стається... і лякає трохи пізніше, коли людина видихнула.
local function calmEnough()
	return ok() and not World.chasing and World.visit == 0 and not player:GetAttribute("Hidden") and not workspace:GetAttribute("Final")
end
local function tension()
	World.hush = 1
	local gap = 0.9 + math.random() * 0.6
	for i = 1, 5 do
		task.wait(gap)
		if not calmEnough() then
			World.hush = 0
			return false
		end
		local e = eye()
		Sfx.at("Step", floorPos(e.Position) - flat(e.LookVector) * (19 - i * 3), 0.5 + i * 0.12, 0.6, 60, 2)
	end
	task.wait(1.2)
	World.hush = 0
	if math.random() < Config.FalseAlarmChance then
		task.wait(3 + math.random() * 6)
	end
	return calmEnough()
end

local recent = {} -- окремо для сильних і слабких: повтор лише тоді, коли показали майже всі
local function pickFrom(pool)
	local names = {}
	for name in pool do
		table.insert(names, name)
	end
	recent[pool] = recent[pool] or {}
	local seen = recent[pool]
	for _ = 1, 24 do
		local name = names[math.random(#names)]
		if not table.find(seen, name) and runScare(pool[name]) then
			table.insert(seen, name)
			if #seen > #names - 3 then
				table.remove(seen, 1)
			end
			return true
		end
	end
	return false
end

function Scares.init()
	Net.onClient("Caught", function(lives, kind, spare)
		task.spawn(onCaught, lives, kind, spare)
	end)
	Net.onClient("Ending", function(won, names, seconds, limit)
		if won then
			Sfx.play("Win", 0.8, 1, 30)
		else
			Sfx.scream("Scream2", 1, 0.8)
		end
		Hud.showEnding(won, names, seconds, limit)
		Story.ending(won)
	end)
	Net.onClient("MatchBegin", function()
		Fx.setBlack(0)
		Story.intro()
		local calm, trip = workspace:GetAttribute("Calm"), workspace:GetAttribute("Arrive")
		Arrive.face()
		Hud.bigText(if trip then "ПАЛАТА 13\nДійдіть до лікарні" elseif calm then "ПАЛАТА 13\nЗніміть сюжет: 0/4" else "ПАЛАТА 13\nзнайди вихід", Color3.fromRGB(220, 210, 190), 3)
		if calm then
			local line = if trip then Text.Radio.Arrive else Text.Radio.Start
			task.spawn(Story.radio, line[1], line[2])
		end
		task.wait(1)
		Fx.fade(1, 3)
	end)

	local calmUntil, strongAt, trapAt, trapReady = 0, 0, nil, 0
	-- пастки: лякаємо саме тоді, коли людина зраділа знахідці
	local TRAPS = { Keys = 0.5, Paper = 0.25, Valve = 0.35, WrongCode = 0.8, Door = 0.4 }
	World.onEvent = function(name, pos)
		if name == "Shot3" then
			task.delay(4.5, function()
				if ok() and workspace:GetAttribute("Calm") then
					runScare(Scares.soft.watcher) -- «за вами хтось стояв»
				end
			end)
		end
		local chance = TRAPS[name]
		local now = os.clock()
		if chance and now > trapReady and ok() and (pos - eye().Position).Magnitude < 20 and math.random() < chance then
			trapReady = now + Config.TrapScareCooldown
			trapAt = now + 0.7 + math.random() * 1.6
		end
	end
	local visited = {}
	local wasPlaying, wasHidden = false, false
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			local playing = ok() and not workspace:GetAttribute("Calm") -- під час ефіру скрімерів немає
			if playing and not wasPlaying then
				calmUntil = now + 35 -- спершу дай людині видихнути
				strongAt = now + 70
				trapAt, trapReady = nil, now + 45
				if player:GetAttribute("Lives") == player:GetAttribute("MaxLives") then
					table.clear(visited)
				end
			end
			wasPlaying = playing
			if playing then
				local hidden = player:GetAttribute("Hidden") == true
				if hidden and not wasHidden and World.visit == 0 and math.random() < Config.ClosetPeekChance then
					wasHidden = true
					task.wait(1.6)
					if player:GetAttribute("Hidden") then
						runScare(Scares.peek)
					end
				end
				wasHidden = hidden
				local level = Config.Difficulty[workspace:GetAttribute("Difficulty") or Config.DefaultDifficulty]
				local pause = Config.StrongScareCooldown * level.Scares
				if World.chasing then
					-- справжня погоня страшніша за будь-який скрімер: після неї даємо спокій
					calmUntil = math.max(calmUntil, now + 20)
					strongAt = math.max(strongAt, now + 45)
				elseif World.visit > 0 then -- поки поруч Тринадцятий, скрімерів немає
					calmUntil = math.max(calmUntil, now + 15)
					strongAt = math.max(strongAt, now + 30)
				end
				-- не заважаємо справжній погоні
				if not hidden and not World.chasing and World.visit == 0 and not workspace:GetAttribute("Final") then
					local cx, cy = Nav.toCell(eye().Position)
					local room = Nav.roomAt(cx, cy)
					local newRoom = room and room.kind ~= "corridor" and not visited[room.id]
					if newRoom then
						visited[room.id] = true
						if now > strongAt and math.random() < Config.RoomScareChance then
							calmUntil = now + math.random(1, 3) -- скоро буде страшно
						end
					end
					if trapAt and now > trapAt then
						trapAt = nil
						if pickFrom(Scares.strong) then
							strongAt = os.clock() + pause
							calmUntil = math.max(calmUntil, os.clock() + 25)
						end
					elseif now > calmUntil then
						if now > strongAt then
							if tension() and pickFrom(Scares.strong) then
								strongAt = os.clock() + pause
							end
						else
							pickFrom(Scares.soft)
						end
						local span = math.random(Config.ScareMin, Config.ScareMax)
						calmUntil = os.clock() + span * level.Scares
					end
				end
			end
		end
	end)
end

return Scares
