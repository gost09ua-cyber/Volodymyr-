--!nonstrict
-- Один матч: завдання, предмети, життя, схованки, перемога/поразка. Усе вирішує сервер.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local MapData = require(Shared.MapData)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local MapBuilder = require(script.Parent.MapBuilder)
local Props = require(script.Parent.Props)
local Monster = require(script.Parent.Monster)
local Mannequins = require(script.Parent.Mannequins)

local Match = {}
Match.__index = Match
Match.current = nil

local SPEED = { walk = Config.WalkSpeed, sprint = Config.SprintSpeed, crouch = Config.CrouchSpeed }
local START = MapBuilder.center(MapData.Start, 3)
local RED_HALL = MapBuilder.center({ x = 25, y = 8, w = 2, h = 2 }, 3)
local BLUE_HALL = MapBuilder.center({ x = 34, y = 18, w = 2, h = 2 }, 3)

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
local function humanoidOf(player)
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

function Match.new(onDone)
	local self = setmetatable({
		onDone = onDone,
		records = {},
		conns = {},
		team = { fuses = 0, inserted = 0, valves = 0, red = false, blue = false, exit = false, digits = {} },
		doors = {},
		power = false,
		running = true,
		exitOpening = false,
		exitOpen = false,
		clock = 0,
	}, Match)

	local folder = Instance.new("Folder")
	folder.Name = "Match"
	self.folder = folder
	self.map = MapBuilder.build(folder)
	self.nav = self.map.nav

	self.code = ""
	for _ = 1, 4 do
		self.code ..= tostring(math.random(0, 9))
	end

	self:placeItems()
	self:wireObjectives()
	self:wireClosets()
	self:setLamps(0.16)

	folder.Parent = workspace
	Match.current = self

	table.insert(self.conns, RunService.Heartbeat:Connect(function(dt)
		if self.running then
			self:step(math.min(dt, 0.2))
		end
	end))
	return self
end

-- ===== гравці =====
function Match:add(player)
	if self.records[player] or not self.running then
		return
	end
	local rec = {
		player = player,
		lives = Config.Lives,
		alive = true,
		escaped = false,
		stamina = 100,
		battery = 100,
		mode = "walk",
		light = false,
		closet = nil,
		safeUntil = self.clock + 5,
		busy = false,
		conns = {},
	}
	self.records[player] = rec
	player:SetAttribute("InMatch", true)
	player:SetAttribute("Alive", true)
	player:SetAttribute("Lives", rec.lives)
	player:SetAttribute("Battery", 100)
	player:SetAttribute("Stamina", 100)
	player:SetAttribute("Light", false)
	player:SetAttribute("Hidden", false)
	player:SetAttribute("Mode", "walk")

	local function setup(char, respawned)
		local hum = char:WaitForChild("Humanoid", 10)
		local root = char:WaitForChild("HumanoidRootPart", 10)
		local head = char:WaitForChild("Head", 10)
		if not hum or not root or not head or not self.records[player] or not self.running then
			return
		end
		hum.UseJumpPower = false
		hum.JumpHeight = 0
		hum.WalkSpeed = SPEED[rec.mode]
		-- світло, яке бачать інші гравці
		local torch = Instance.new("SpotLight")
		torch.Name = "Torch"
		torch.Angle = 58
		torch.Range = 46
		torch.Brightness = 2.2
		torch.Shadows = true
		torch.Face = Enum.NormalId.Front
		torch.Color = if player:GetAttribute("GoldLight") then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(232, 236, 220)
		torch.Enabled = rec.light
		torch.Parent = head
		rec.torch = torch
		table.insert(rec.conns, hum.Died:Connect(function()
			if self.running and rec.alive and not rec.escaped then
				self:leaveCloset(rec)
				rec.lives -= 1
				player:SetAttribute("Lives", math.max(rec.lives, 0))
				if rec.lives <= 0 then
					self:kill(rec)
				end
			end
		end))
		if respawned then
			task.wait(0.2) -- Roblox спершу сам ставить персонажа на спавн
		end
		if rec.alive and not rec.escaped then
			self:toStart(rec)
		else
			self:toLimbo(rec)
		end
	end
	table.insert(rec.conns, player.CharacterAdded:Connect(function(char)
		setup(char, true)
	end))
	if player.Character then
		task.spawn(setup, player.Character, false)
	end
	Net.send(player, "MatchBegin")
	self:pushState()
end

function Match:toStart(rec)
	local char = rec.player.Character
	local root = rootOf(rec.player)
	if not char or not root then
		return
	end
	-- прокидаємось на початку найдальшої відкритої зони (але не там, де вона)
	local home = START
	for _, c in { { "Blue", BLUE_HALL }, { "Red", RED_HALL } } do
		if self.doors[c[1]] and not self.exitOpening then
			if not self.monster or (self.monster.pos - c[2]).Magnitude > 60 then
				home = c[2]
				break
			end
		end
	end
	local offset = Vector3.new(math.random(-30, 30) / 10, 0.4, math.random(-30, 30) / 10)
	root.Anchored = false
	char:PivotTo(CFrame.lookAt(home + offset, home + offset + Vector3.new(0, 0, -10)))
	rec.safeUntil = self.clock + 6
end

function Match:toLimbo(rec)
	local char = rec.player.Character
	local root = rootOf(rec.player)
	if char and root then
		char:PivotTo(CFrame.new(MapData.LIMBO))
		root.Anchored = true
	end
end

function Match:kill(rec)
	rec.alive = false
	rec.light = false
	rec.player:SetAttribute("Alive", false)
	rec.player:SetAttribute("Light", false)
	self:broadcast("Msg", `{rec.player.DisplayName} більше немає...`, "bad")
	self:toLimbo(rec)
	self:checkEnd()
end

function Match:remove(player)
	local rec = self.records[player]
	if not rec then
		return
	end
	if rec.closet then
		rec.closet.occupant = nil
	end
	for _, c in rec.conns do
		c:Disconnect()
	end
	self.records[player] = nil
	if self.running then
		self:checkEnd()
	end
end

function Match:broadcast(name, ...)
	for player in self.records do
		Net.send(player, name, ...)
	end
end

function Match:active(player)
	local rec = self.records[player]
	if self.running and rec and rec.alive and not rec.escaped and not rec.busy then
		return rec
	end
	return nil
end

-- ===== ProximityPrompt з перевіркою на сервері =====
function Match:onPrompt(prompt, handler, allowHidden)
	prompt.Triggered:Connect(function(player)
		local rec = self:active(player)
		local root = rootOf(player)
		if not rec or not root or (rec.closet and not allowHidden) then
			return
		end
		local parent = prompt.Parent
		if not parent or (parent.Position - root.Position).Magnitude > 15 then
			return
		end
		handler(player, rec, root)
	end)
end

function Match:noise(pos, radius)
	if self.monster then
		self.monster:hear(pos, radius)
	end
end

-- ===== предмети =====
function Match:placeItems()
	local spots = self.map.spots
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = self.folder

	-- беремо місце; по можливості в кімнаті, де ще нічого важливого немає
	local usedRooms = {}
	local function take(zone, important)
		local list = spots[zone]
		for i, s in list do
			if not important or not usedRooms[s.room] then
				usedRooms[s.room] = usedRooms[s.room] or important
				table.remove(list, i)
				return s.cf
			end
		end
		return assert(table.remove(list), "Немає місця для предмета").cf
	end

	local function pickup(m, handle, name, hint, fn)
		local prompt = Props.prompt(handle, "Взяти", name, 0)
		self:onPrompt(prompt, function(player, rec)
			if m.Parent == nil then
				return
			end
			if fn(player, rec) == false then
				return
			end
			m:Destroy()
			if hint then
				self:broadcast("Msg", `{player.DisplayName}: {hint}`, "good")
			end
			self:pushState()
		end)
	end

	for i = 1, Config.Fuses do
		local m, h = Props.fuse(items, take(1, true))
		pickup(m, h, "Запобіжник", "знайдено запобіжник", function(player)
			self.team.fuses += 1
			self:broadcast("Event", "Pickup", h.Position)
		end)
	end
	local red, rh = Props.key(items, take(1, true), Color3.fromRGB(220, 40, 34))
	pickup(red, rh, "Червоний ключ", "знайдено червоний ключ", function()
		self.team.red = true
		self:broadcast("Event", "Keys", rh.Position)
	end)
	local blue, bh = Props.key(items, take(2, true), Color3.fromRGB(50, 100, 255))
	pickup(blue, bh, "Синій ключ", "знайдено синій ключ", function()
		self.team.blue = true
		self:broadcast("Event", "Keys", bh.Position)
	end)

	for order, zone in { 1, 2, 3, 3 } do
		local digit = string.sub(self.code, order, order)
		local m, h = Props.note(items, take(zone, true), digit, order)
		pickup(m, h, "Записка", nil, function(player)
			self.team.digits[order] = digit
			self:broadcast("Event", "Paper", h.Position)
			self:broadcast("Msg", `Записка №{order}: на ній кров'ю написано «{digit}»`, "note")
		end)
	end

	for zone, count in { 5, 4, 4 } do
		for _ = 1, count do
			local m, h = Props.battery(items, take(zone, false))
			pickup(m, h, "Батарейка", nil, function(player, rec)
				if rec.battery > 92 then
					Net.send(player, "Msg", "Ліхтарик і так заряджений", "info")
					return false
				end
				rec.battery = math.min(100, rec.battery + Config.BatteryPickup)
				Net.send(player, "Event", "Pickup", h.Position)
				Net.send(player, "Msg", `Батарейка: +{Config.BatteryPickup}%`, "good")
				return true
			end)
		end
	end
	-- аптечка: по одній на зону
	for zone = 1, 3 do
		local m, h = Props.medkit(items, take(zone, false))
		pickup(m, h, "Аптечка", nil, function(player, rec)
			if rec.lives >= Config.Lives then
				Net.send(player, "Msg", "Ти цілий. Залиш її на потім або для друга", "info")
				return false
			end
			rec.lives += 1
			player:SetAttribute("Lives", rec.lives)
			Net.send(player, "Event", "Pickup", h.Position)
			Net.send(player, "Msg", "Аптечка: +1 життя", "good")
			return true
		end)
	end
	self.items = items
end

-- ===== завдання =====
function Match:openDoor(id, message)
	local door = self.map.doors[id]
	if self.doors[id] then
		return
	end
	self.doors[id] = true
	self.nav:setDoor(door.data, true)
	self:broadcast("Event", "Door", door.slab.Position)
	door.model:Destroy()
	workspace:SetAttribute("Door" .. id, true)
	if message then
		self:broadcast("Msg", message, "good")
	end
	self:pushState()
end

function Match:progress()
	local n = 0
	for _, done in { self.power, self.doors.Red, self.team.valves >= Config.Valves, self.doors.Blue, self.team.exit } do
		if done then
			n += 1
		end
	end
	return n
end

function Match:wireObjectives()
	local map, team = self.map, self.team

	-- 1. генератор
	local gen = map.generator
	local genPrompt = Props.prompt(gen.panel, "Вставити запобіжники", "Генератор", 1.5)
	self:onPrompt(genPrompt, function(player)
		if self.power then
			return
		end
		if team.fuses == 0 then
			Net.send(player, "Msg", `Потрібні запобіжники ({team.inserted}/{Config.Fuses}). Шукай на столах і полицях`, "info")
			return
		end
		team.inserted += team.fuses
		team.fuses = 0
		for i = 1, math.min(team.inserted, #gen.slots) do
			gen.slots[i].Color = Color3.fromRGB(255, 190, 90)
			gen.slots[i].Material = Enum.Material.Neon
		end
		self:broadcast("Event", "Spark", gen.panel.Position)
		self:noise(gen.panel.Position, 90)
		if team.inserted >= Config.Fuses then
			self.power = true
			genPrompt.Enabled = false
			workspace:SetAttribute("Power", true)
			self:setLamps(0.5)
			self:broadcast("Event", "Power", gen.panel.Position)
			self:broadcast("Msg", "Живлення увімкнено. Вона теж це почула...", "good")
		end
		self:pushState()
	end)

	-- 2. кольорові двері
	for _, d in { { "Red", "red", "Червоний замок", "червоний ключ" }, { "Blue", "blue", "Синій замок", "синій ключ" } } do
		local id, key = d[1], d[2]
		local prompt = Props.prompt(map.doors[id].lock, "Відімкнути", d[3], 1)
		self:onPrompt(prompt, function(player)
			if not team[key] then
				Net.send(player, "Event", "Locked", map.doors[id].lock.Position)
				Net.send(player, "Msg", `Замкнено. Потрібен {d[4]}`, "info")
				return
			end
			self:openDoor(id, `{d[3]} відчинено`)
		end)
	end

	-- короткий шлях: засув лише з боку палати 13
	local bolt = map.doors.Bolt
	self:onPrompt(Props.prompt(bolt.lock, "Відсунути засув", "Аварійні двері", 2), function(player, _, root)
		if root.Position.X < bolt.slab.Position.X then
			Net.send(player, "Event", "Locked", bolt.lock.Position)
			Net.send(player, "Msg", "Засув з іншого боку", "info")
			return
		end
		self:openDoor("Bolt", "Відкрито короткий шлях до каплиці")
	end)

	-- 3. вентилі
	for _, v in map.valves do
		local prompt = Props.prompt(v.wheel, "Перекрити газ", "Вентиль", 4)
		self:onPrompt(prompt, function(player)
			if v.done then
				return
			end
			v.done = true
			prompt.Enabled = false
			v.lamp.Color = Color3.fromRGB(40, 220, 80)
			v.light.Color = Color3.fromRGB(40, 220, 80)
			team.valves += 1
			self:broadcast("Event", "Valve", v.wheel.Position)
			self:broadcast("Msg", `Газ перекрито: {team.valves}/{Config.Valves}`, "good")
			self:noise(v.wheel.Position, 100)
			self:pushState()
		end)
	end

	-- 4. сейф
	local safe = map.safe
	self.safePrompt = Props.prompt(safe.pad, "Ввести код", "Сейф директора", 0)
	self:onPrompt(self.safePrompt, function(player)
		if not self.power then
			Net.send(player, "Msg", "Сейф не працює без електрики", "info")
			return
		end
		Net.send(player, "OpenSafe")
	end)

	-- 5. вихід
	local exit = map.doors.Exit
	local exitPrompt = Props.prompt(exit.lock, "Відчинити ворота", "ВИХІД", 3)
	self:onPrompt(exitPrompt, function(player)
		if self.exitOpening then
			return
		end
		local missing = {}
		if not self.power then
			table.insert(missing, "електрика")
		end
		if team.valves < Config.Valves then
			table.insert(missing, "перекритий газ")
		end
		if not team.exit then
			table.insert(missing, "головний ключ із сейфа")
		end
		if #missing > 0 then
			Net.send(player, "Event", "Locked", exit.lock.Position)
			Net.send(player, "Msg", "Ще потрібно: " .. table.concat(missing, ", "), "info")
			return
		end
		self.exitOpening = true
		exitPrompt.Enabled = false
		workspace:SetAttribute("Final", true)
		self:spawnMonster()
		self.monster.enraged = true
		self:broadcast("Event", "Final", exit.lock.Position)
		self:broadcast("Msg", `Ворота відчиняються {Config.ExitOpenTime} секунд. ТІКАЙТЕ ВІД НЕЇ!`, "bad")
		self:pushState()
		task.delay(Config.ExitOpenTime, function()
			if self.running then
				self.exitOpen = true
				self:openDoor("Exit", "ВОРОТА ВІДЧИНЕНО! БІЖИ!")
			end
		end)
	end)
end

function Match:tryCode(player, code)
	local rec = self:active(player)
	local root = rootOf(player)
	if not rec or not root or rec.closet or type(code) ~= "string" or not string.match(code, "^%d%d%d%d$") then
		return
	end
	local safe = self.map.safe
	if not self.power or self.team.exit or (safe.pad.Position - root.Position).Magnitude > 16 then
		return
	end
	if code ~= self.code then
		self:broadcast("Event", "WrongCode", safe.pad.Position)
		Net.send(player, "Msg", "Неправильний код! Вона почула сигнал...", "bad")
		self:noise(safe.pad.Position, 200)
		return
	end
	self.team.exit = true
	self.safePrompt.Enabled = false
	safe.door:Destroy()
	safe.pad:Destroy()
	self:broadcast("Event", "SafeOpen", safe.spot.Position)
	self:broadcast("Msg", "Сейф відкрито! Головний ключ у вас. Біжіть до ВИХОДУ в приймальні", "good")
	self:pushState()
end

function Match:pushState()
	local t = self.team
	local digits = ""
	local found = 0
	for i = 1, 4 do
		digits ..= (t.digits[i] or "_") .. (if i < 4 then " " else "")
		if t.digits[i] then
			found += 1
		end
	end
	local list = {}
	local function add(text, done)
		table.insert(list, { text = text, done = done and true or false })
	end
	add(`Запобіжники в генератор: {t.inserted}/{Config.Fuses}` .. (if t.fuses > 0 then ` (у руках {t.fuses})` else ""), self.power)
	add(if t.red then "Відімкни червоні двері" else "Знайди червоний ключ", self.doors.Red)
	if self.doors.Red then
		add(`Перекрий газ: {t.valves}/{Config.Valves}`, t.valves >= Config.Valves)
		add(if t.blue then "Відімкни сині двері" else "Знайди синій ключ", self.doors.Blue)
	end
	if self.doors.Blue or found > 0 then
		add(`Код сейфа: {digits}`, t.exit)
	end
	if t.exit then
		add(if self.exitOpen then "БІЖИ ДО ВИХОДУ!" elseif self.exitOpening then "ВИЖИВИ, доки відчиняються ворота" else "Відчини головний вихід", false)
	end
	self:broadcast("State", { objectives = list, final = self.exitOpening })
end

-- ===== світло =====
function Match:setLamps(chance)
	for _, l in self.map.lamps do
		local on = math.random() < chance
		l:SetAttribute("On", on)
		l:SetAttribute("Broken", on and math.random() < 0.55)
	end
end

-- ===== схованки =====
function Match:wireClosets()
	for _, c in self.map.closets do
		local prompt = Props.prompt(c.handle, "Сховатися", "Шафа", 0)
		c.prompt = prompt
		self:onPrompt(prompt, function(player, rec, root)
			if rec.closet == c then
				self:leaveCloset(rec)
				return
			end
			if rec.closet then
				return
			end
			if c.occupant then
				Net.send(player, "Msg", "Тут уже хтось ховається", "info")
				return
			end
			c.occupant = player
			rec.closet = c
			self:setLight(rec, false)
			player:SetAttribute("Hidden", true)
			prompt.ActionText = "Вийти / зайнято"
			root.Anchored = true
			player.Character:PivotTo(c.inside)
			self:broadcast("Event", "Locker", c.handle.Position)
		end, true)
	end
end

function Match:leaveCloset(rec)
	local c = rec.closet
	if not c then
		return
	end
	rec.closet = nil
	c.occupant = nil
	c.prompt.ActionText = "Сховатися"
	rec.player:SetAttribute("Hidden", false)
	local root = rootOf(rec.player)
	if root then
		rec.player.Character:PivotTo(c.outside)
		root.Anchored = false
	end
	self:broadcast("Event", "Locker", c.handle.Position)
end

-- ===== ліхтарик і рух =====
function Match:setLight(rec, on)
	rec.light = on and rec.battery > 0
	rec.player:SetAttribute("Light", rec.light)
	if rec.torch then
		rec.torch.Enabled = rec.light
	end
end

function Match:toggleLight(player)
	local rec = self:active(player)
	if rec and not rec.closet then
		if rec.battery <= 0 and not rec.light then
			Net.send(player, "Msg", "Батарейка сіла! Шукай нову", "bad")
			return
		end
		self:setLight(rec, not rec.light)
	end
end

function Match:setMode(player, mode)
	local rec = self:active(player)
	if rec and type(mode) == "string" and SPEED[mode] then
		if mode == "sprint" and rec.stamina < 12 then
			mode = "walk"
		end
		self:applyMode(rec, mode)
	end
end

function Match:applyMode(rec, mode)
	rec.mode = mode
	rec.player:SetAttribute("Mode", mode)
	local hum = humanoidOf(rec.player)
	if hum then
		hum.WalkSpeed = SPEED[mode]
	end
end

-- ===== монстр =====
function Match:targets()
	local list = {}
	for player, rec in self.records do
		local root = rootOf(player)
		if rec.alive and not rec.escaped and not rec.busy and root and self.clock > rec.safeUntil then
			table.insert(list, {
				id = player,
				rec = rec,
				pos = Vector3.new(root.Position.X, 0, root.Position.Z),
				look = root.CFrame.LookVector,
				hidden = rec.closet ~= nil,
				mode = rec.mode,
				light = rec.light,
				closetOut = rec.closet and Vector3.new(rec.closet.outside.Position.X, 0, rec.closet.outside.Position.Z),
			})
		end
	end
	return list
end

function Match:spawnMonster()
	if self.monster then
		return
	end
	local root = Props.part(self.folder, "MonsterRoot", Vector3.new(1, 1, 1), CFrame.new(Nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y)), Color3.new(), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	root:SetAttribute("State", "patrol")
	CollectionService:AddTag(root, "Monster")
	self.monster = Monster.new(self.nav, root, {
		targets = function()
			return self:targets()
		end,
		catch = function(t)
			self:caught(t.rec, "monster")
		end,
		event = function(name, pos)
			self:broadcast("Event", name, pos)
		end,
	})
	self:broadcast("Event", "Awake", root.Position)
	self:broadcast("Msg", "Ти більше не один тут...", "bad")
end

function Match:caught(rec, kind)
	if rec.busy or not rec.alive then
		return
	end
	rec.busy = true
	self:leaveCloset(rec)
	self:setLight(rec, false)
	rec.lives -= 1
	rec.player:SetAttribute("Lives", rec.lives)
	local root = rootOf(rec.player)
	if root then
		root.Anchored = true
	end
	Net.send(rec.player, "Caught", rec.lives, kind)
	self:broadcast("Event", "Scream", root and root.Position or START)
	task.delay(2.8, function()
		rec.busy = false
		if not self.running or not self.records[rec.player] then
			return
		end
		if rec.lives <= 0 then
			self:kill(rec)
		else
			self:toStart(rec)
		end
	end)
end

-- ===== головний цикл =====
function Match:step(dt)
	self.clock += dt
	if not self.monster and (self.clock > Config.MonsterDelay or self:progress() >= 1) then
		self:spawnMonster()
	end
	for player, rec in self.records do
		local root = rootOf(player)
		if rec.alive and not rec.escaped and root then
			-- витривалість
			local v = root.AssemblyLinearVelocity
			local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 2
			if rec.mode == "sprint" and moving and not rec.closet then
				rec.stamina = math.max(0, rec.stamina - Config.StaminaDrain * dt)
				if rec.stamina <= 0 then
					self:applyMode(rec, "walk")
					Net.send(player, "Event", "Tired", root.Position)
				end
				rec.noiseAt = (rec.noiseAt or 0) - dt
				if rec.noiseAt <= 0 then
					rec.noiseAt = 0.8
					self:noise(root.Position, 62)
				end
			else
				rec.stamina = math.min(100, rec.stamina + Config.StaminaRegen * dt)
			end
			-- батарейка
			if rec.light then
				rec.battery = math.max(0, rec.battery - Config.BatteryDrain * dt)
				if rec.battery <= 0 then
					self:setLight(rec, false)
					Net.send(player, "Msg", "Ліхтарик згас...", "bad")
				end
			end
			-- атрибути шлемо цілими числами, щоб не забивати мережу
			local st, bt = math.floor(rec.stamina / 4) * 4, math.ceil(rec.battery)
			if player:GetAttribute("Stamina") ~= st then
				player:SetAttribute("Stamina", st)
			end
			if player:GetAttribute("Battery") ~= bt then
				player:SetAttribute("Battery", bt)
			end
			-- втеча
			if self.exitOpen and not rec.busy then
				local _, cy = Nav.toCell(root.Position)
				if cy >= MapData.Porch.y then
					rec.escaped = true
					player:SetAttribute("Alive", false)
					self:broadcast("Msg", `{player.DisplayName} ВТІК!`, "good")
					self:toLimbo(rec)
					self:checkEnd()
					if not self.running then
						return
					end
				end
			end
		end
	end
	if self.monster then
		self.monster.speedBonus = self:progress() * Config.ChaseSpeedPerObjective
		self.monster:step(dt)
	end
	if self.doors.Blue then
		if not self.mannequins then
			self.mannequins = Mannequins.new(self.nav, self.folder, {
				targets = function()
					return self:targets()
				end,
				catch = function(t)
					self:caught(t.rec, "mannequin")
				end,
				event = function(name, pos)
					self:broadcast("Event", name, pos)
				end,
			})
		end
		self.mannequins:step(dt)
	end
end

function Match:checkEnd()
	if not self.running then
		return
	end
	local escaped = {}
	for player, rec in self.records do
		if rec.alive and not rec.escaped then
			return -- ще хтось грає
		end
		if rec.escaped then
			table.insert(escaped, player.DisplayName)
		end
	end
	self.running = false
	self:broadcast("Ending", #escaped > 0, escaped, math.floor(self.clock))
	task.delay(next(self.records) and 11 or 0, function()
		self:destroy()
	end)
end

function Match:destroy()
	local players = {}
	for player, rec in self.records do
		table.insert(players, player)
		for _, c in rec.conns do
			c:Disconnect()
		end
	end
	for _, c in self.conns do
		c:Disconnect()
	end
	table.clear(self.records)
	self.folder:Destroy()
	for _, name in { "Power", "Final", "DoorRed", "DoorBlue", "DoorBolt", "DoorExit" } do
		workspace:SetAttribute(name, nil)
	end
	Match.current = nil
	for _, player in players do
		if player.Parent then
			player:SetAttribute("InMatch", false)
			player:SetAttribute("Hidden", false)
			player:SetAttribute("Light", false)
		end
	end
	self.onDone(players)
end

return Match
