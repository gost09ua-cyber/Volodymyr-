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

local Scares = { strong = {}, soft = {}, last = "" }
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
	return Controls.playing() and not caughtNow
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
	Fx.make("PointLight", { Color = color or Color3.fromRGB(255, 170, 130), Range = 9, Brightness = 0.9 }, p)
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

-- у шафі: вона зазирає крізь щілини
function Scares.peek()
	local e = eye()
	local pos = floorPos(e.Position) + flat(e.LookVector) * 5.2
	local c = Creature.new("nurse", workspace)
	local lamp = faceLight(c, Color3.fromRGB(150, 160, 170))
	Sfx.play("Breath", 1.1, 0.85)
	local t = 0
	while t < 2.6 and player:GetAttribute("Hidden") and ok() do
		local dt = RunService.RenderStepped:Wait()
		t += dt
		local now = eye()
		local rise = math.clamp(t / 0.7, 0, 1) - math.clamp((t - 2) / 0.6, 0, 1)
		local target = Vector3.new(pos.X, now.Position.Y - 4 + rise * 4, pos.Z)
		c:faceAt(CFrame.lookAt(target, Vector3.new(now.Position.X, target.Y, now.Position.Z)), dt, "idle")
		lamp.CFrame = CFrame.new(target:Lerp(now.Position, 0.4))
	end
	c:destroy()
	return true
end

-- ===== тебе спіймали =====
local function onCaught(livesLeft, kind)
	caughtNow = true
	Hud.closeSafe()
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
	lunge("nurse", 1.5, 6)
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
		warn("[Скрімер]", result)
	end
	return success and result
end

local function pickFrom(pool)
	local names = {}
	for name in pool do
		table.insert(names, name)
	end
	for _ = 1, 4 do
		local name = names[math.random(#names)]
		if name ~= Scares.last and runScare(pool[name]) then
			Scares.last = name
			return true
		end
	end
	return false
end

function Scares.init()
	Net.onClient("Caught", function(lives, kind)
		task.spawn(onCaught, lives, kind)
	end)
	Net.onClient("Ending", function(won, names, seconds)
		if won then
			Sfx.play("Win", 0.8, 1, 30)
		else
			Sfx.scream("Scream2", 1, 0.8)
		end
		Hud.showEnding(won, names, seconds)
	end)
	Net.onClient("MatchBegin", function()
		Fx.setBlack(0)
		Hud.bigText("ПАЛАТА 13\nзнайди вихід", Color3.fromRGB(220, 210, 190), 3)
		task.wait(1)
		Fx.fade(1, 3)
	end)

	local calmUntil, strongAt = 0, 0
	local visited = {}
	local wasPlaying, wasHidden = false, false
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			local playing = ok()
			if playing and not wasPlaying then
				calmUntil = now + 24 -- спершу дай людині видихнути
				strongAt = now + 45
				if player:GetAttribute("Lives") == Config.Lives then
					table.clear(visited)
				end
			end
			wasPlaying = playing
			if playing then
				local hidden = player:GetAttribute("Hidden") == true
				if hidden and not wasHidden and math.random() < 0.35 then
					wasHidden = true
					task.wait(1.6)
					if player:GetAttribute("Hidden") then
						runScare(Scares.peek)
					end
				end
				wasHidden = hidden
				-- не заважаємо справжній погоні
				if not hidden and not World.chasing and not workspace:GetAttribute("Final") then
					local cx, cy = Nav.toCell(eye().Position)
					local room = Nav.roomAt(cx, cy)
					local newRoom = room and room.kind ~= "corridor" and not visited[room.id]
					if newRoom then
						visited[room.id] = true
						if now > strongAt and math.random() < Config.RoomScareChance then
							calmUntil = now + math.random(1, 3) -- скоро буде страшно
						end
					end
					if now > calmUntil then
						local power = workspace:GetAttribute("Power") == true
						if now > strongAt and math.random() < (if power then 0.6 else 0.45) and pickFrom(Scares.strong) then
							strongAt = os.clock() + Config.StrongScareCooldown
						else
							pickFrom(Scares.soft)
						end
						local span = math.random(Config.ScareMin, Config.ScareMax)
						calmUntil = os.clock() + span * (if power then 0.8 else 1)
					end
				end
			end
		end
	end)
end

return Scares
