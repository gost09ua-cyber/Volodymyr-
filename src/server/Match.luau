--!nonstrict
-- Один матч: завдання, предмети, життя, схованки, перемога/поразка. Усе вирішує сервер.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local MapData = require(Shared.MapData)
local Nav = require(Shared.Nav)
local Net = require(Shared.Net)
local Story = require(Shared.Story)
local MapBuilder = require(script.Parent.MapBuilder)
local Props = require(script.Parent.Props)
local Monster = require(script.Parent.Monster)
local Mannequins = require(script.Parent.Mannequins)
local Thirteen = require(script.Parent.Thirteen)
local Show = require(script.Parent.Show)
local Arrive = require(script.Parent.Arrive)

local Match = {}
Match.__index = Match
Match.current = nil
Match.onWin = nil -- (гравець, складність): хтось утік. Ставить init

local SPEED = { walk = Config.WalkSpeed, sprint = Config.SprintSpeed, crouch = Config.CrouchSpeed }
local START = MapBuilder.center(MapData.Start, 3)
local LOBBY_EDGE = -50 -- лікарня починається з z = 0, а все, що далеко позаду неї, це вже лобі та його ліс
local RED_HALL = MapBuilder.center({ x = 25, y = 8, w = 2, h = 2 }, 3)
local BLUE_HALL = MapBuilder.center({ x = 34, y = 18, w = 2, h = 2 }, 3)
local HATCH = MapBuilder.center({ x = MapData.MonsterStart.x, y = MapData.MonsterStart.y, w = 1, h = 1 }, 3) + Vector3.new(0, 0, 7.5) -- край люка в підвал

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end
local function humanoidOf(player)
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

-- party — розмір команди: від нього залежить, скільки роботи (Config.Plan); quick — «ще раз»: знімаємо лише люк
function Match.new(onDone, level, party, quick)
	if type(level) ~= "number" or not Config.Difficulty[level] then
		level = Config.DefaultDifficulty
	end
	party = math.clamp(party or 1, 1, Config.MaxParty)
	local plan = Config.work(level, party)
	-- за великою командою вона стежить пильніше
	local diff = table.clone(Config.Difficulty[level])
	diff.Rest /= 1 + 0.07 * (party - 1)
	diff.Near += 0.015 * (party - 1)
	local self = setmetatable({
		onDone = onDone,
		diff = diff,
		level = level,
		party = party,
		plan = plan,
		chapter = 1,
		steps = 0, -- росте з кожним успіхом: клієнт бачить, що команда не застрягла
		stepAt = 0, -- коли був останній успіх
		helped = diff.Stuck == nil, -- чи показує мапа зараз кімнати зі схованими речами
		warm = nil, -- скільки секунд ще розганяється генератор
		pressure = nil, -- скільки секунд ще спадає тиск
		valve = 0, -- номер вентиля, який зараз можна крутити
		lost = {}, -- ще не знайдені важливі предмети: { kind, room, zone, spot }
		tapes = 0,
		taken = {}, -- речі, які вже забрали
		records = {},
		conns = {},
		team = { fuses = 0, inserted = 0, valves = 0, red = false, blue = false, exit = false, tags = 0, hung = 0, digits = {} },
		doors = {},
		power = false,
		running = true,
		exitOpening = false,
		exitOpen = false,
		clock = 0,
		quick = quick == true,
		calm = false, -- іде ефір: світло, без монстра (Show.luau)
		arriving = false, -- команда ще йде до лікарні (Arrive.luau)
		trip = nil, -- фургон, ліс і подвір'я, поки вони є
		nightAt = 0, -- коли згасло світло
	}, Match)

	local folder = Instance.new("Folder")
	folder.Name = "Match"
	self.folder = folder
	self.map = MapBuilder.build(folder, plan.Valves, plan.Fuses)
	self.nav = self.map.nav

	self.code = ""
	for _ = 1, 4 do
		self.code ..= tostring(math.random(0, 9))
	end

	self:placeItems()
	self:wireObjectives()
	self:wireClosets()
	self:wirePortals()
	Show.build(self)
	workspace:SetAttribute("Difficulty", level)
	folder.Parent = workspace
	Match.current = self
	if Config.Show then
		Show.start(self)
	else
		self:setLamps(0.16)
		self:startChapter(1)
	end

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
		lives = self.diff.Lives,
		alive = true,
		escaped = false,
		stamina = 100,
		battery = 100,
		mode = "walk",
		light = false, -- світить ліхтарик: вона його бачить
		film = false, -- знімає камера: бачить у темряві, але не світить
		hand = "camera", -- ми телевізійники: у руках стара камера, ліхтарик у рюкзаку
		closet = nil,
		safeUntil = self.clock + 5,
		busy = false,
		conns = {},
	}
	self.records[player] = rec
	player:SetAttribute("InMatch", true)
	player:SetAttribute("Alive", true)
	player:SetAttribute("Lives", rec.lives)
	player:SetAttribute("MaxLives", rec.lives)
	player:SetAttribute("Battery", 100)
	player:SetAttribute("Stamina", 100)
	player:SetAttribute("Light", false)
	player:SetAttribute("Film", false)
	player:SetAttribute("Hand", rec.hand)
	player:SetAttribute("Hidden", false)
	player:SetAttribute("NewStatus", nil)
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

-- asleep — ішов уві сні за Тринадцятим: прокидається на краю люка в підвал
function Match:toStart(rec, asleep)
	local char = rec.player.Character
	local root = rootOf(rec.player)
	if not char or not root then
		return
	end
	-- прокидаємось на початку найдальшої відкритої зони (але не там, де вона)
	local home = START
	for _, c in { { "Blue", BLUE_HALL }, { "Red", RED_HALL } } do
		if self.doors[c[1]] and self.chapter < 5 then -- у розділі «Сейф» усе важливе вже біля старту
			if not self.monster or (self.monster.pos - c[2]).Magnitude > 60 then
				home = c[2]
				break
			end
		end
	end
	local spread = 3
	if asleep and (not self.monster or (self.monster.pos - HATCH).Magnitude > 60) then
		home, spread = HATCH, 1
	end
	local offset = Vector3.new(math.random(-10, 10) / 10 * spread, 0.4, math.random(-10, 10) / 10 * spread)
	root.Anchored = false
	char:PivotTo(if self.arriving then Arrive.seat(self) else CFrame.lookAt(home + offset, home + offset + Vector3.new(0, 0, -10)))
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
	rec.player:SetAttribute("Alive", false)
	self:setLight(rec, false)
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
		rec.closet.handle:SetAttribute("Occupant", nil)
		rec.closet.prompt.ActionText = "Сховатися"
	end
	for _, c in rec.conns do
		c:Disconnect()
	end
	self.records[player] = nil
	if self.running then
		self:checkEnd()
	elseif not self.destroyed then
		self:countVotes()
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
-- Кнопку показує клієнт (Aim): лише тієї речі, на яку дивишся. small — дрібна річ, у яку треба влучити поглядом
function Match:onPrompt(prompt, handler, allowHidden, small)
	CollectionService:AddTag(prompt.Parent, "Aim")
	if small then
		prompt.Parent:SetAttribute("Small", true)
	end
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
		if small then
			rec.handsUntil = self.clock + 5 -- поки шукає в меблях, манекени його не чіпають
		end
		handler(player, rec, root)
	end)
end

-- кнопка більше не потрібна
local function off(prompt)
	prompt.Enabled = false
	prompt.Parent:SetAttribute("Off", true)
end
local function on(prompt)
	prompt.Enabled = true
	prompt.Parent:SetAttribute("Off", nil)
end

function Match:noise(pos, radius)
	if self.monster then
		self.monster:hear(pos, radius)
	end
end

-- ===== предмети =====
function Match:pickup(m, handle, name, hint, fn)
	local prompt = Props.prompt(handle, "Взяти", name, 0)
	self:onPrompt(prompt, function(player, rec)
		if m.Parent == nil or fn(player, rec) == false then
			return
		end
		self.taken[m] = true
		m:Destroy()
		if hint then
			self:broadcast("Msg", `{player.DisplayName} знаходить: {name}`, "good")
		end
		self:pushState()
	end, false, true)
	return prompt
end

-- меблі, які можна відчинити, зазирнути й зачинити назад
function Match:searchable(spot)
	if spot.open then
		-- відкрита полиця або вже відчинена шухляда: річ видно одразу
		self:reveal(spot)
		return
	end
	if spot.prompt or not spot.front then
		return
	end
	spot.handle = spot.front
	spot.prompt = Props.prompt(spot.front, "Відкрити", "", Config.SearchTime)
	spot.prompt.MaxActivationDistance = 7
	self:onPrompt(spot.prompt, function()
		spot.open = not spot.open
		spot.move(spot.open)
		spot.prompt.ActionText = if spot.open then "Закрити" else "Відкрити"
		spot.front:SetAttribute("Opened", spot.open)
		if spot.open then
			spot.searched = true
		end
		self:broadcast("Event", if spot.entry then "Found" else "Empty", spot.cf.Position)
		-- речі з'являються, коли шухляда вже виїхала, і ховаються разом із нею
		task.delay(0.28, function()
			if not self.running or not self.items.Parent then
				return
			end
			if spot.open then
				self:reveal(spot)
			else
				for _, m in { spot.item or false, spot.junk or false } do
					if m and not self.taken[m] then
						m.Parent = nil
					end
				end
			end
		end)
	end, false, true)
end

-- показує, що лежить у відкритому місці: важлива річ, припаси або якийсь мотлох
function Match:reveal(spot)
	local entry = spot.entry
	if entry then
		spot.entry = nil
		for _, m in { spot.item or false, spot.junk or false } do
			if m and not self.taken[m] then
				self.taken[m] = true
				m:Destroy()
			end
		end
		spot.junk, spot.loot = nil, nil
		entry.model, entry.handle, entry.prompt = entry.make(spot.cf, entry)
		spot.item, spot.owner = entry.model, entry
		return
	end
	if spot.loot then
		spot.item, spot.owner = spot.loot(spot.cf), nil
		spot.loot = nil
	elseif spot.item and not self.taken[spot.item] then
		spot.item.Parent = self.items
	elseif spot.junk then
		spot.junk.Parent = self.items
	elseif not spot.item then
		spot.junk = Props.junk(self.items, spot.cf)
	end
end

-- ховає важливий предмет у меблях зони. make(cf, entry) -> модель, ручка, prompt
function Match:hide(kind, zone, make)
	local best, bestScore = nil, math.huge
	for _, s in self.map.spots[zone] do
		local mine = s.item and not self.taken[s.item]
		if not s.entry and not (mine and s.owner) then
			-- краще: ще не обшукане місце в кімнаті, де нічого важливого немає
			local score = (self.usedRooms[s.room] or 0) * 2 + (if s.searched then 5 else 0) + (if mine then 8 else 0) + math.random() * 1.5
			if score < bestScore then
				best, bestScore = s, score
			end
		end
	end
	assert(best, "Немає місця для предмета")
	self.usedRooms[best.room] = (self.usedRooms[best.room] or 0) + 1
	local entry = { kind = kind, room = best.room, zone = zone, spot = best, make = make }
	best.entry = entry
	best.searched = false
	table.insert(self.lost, entry)
	self:searchable(best)
end

-- предмет узяли: прибираємо з мапи
function Match:found(entry)
	local i = table.find(self.lost, entry)
	if i then
		table.remove(self.lost, i)
		self.steps += 1
	end
end

function Match:hideFuse()
	self:hide("fuse", 1, function(cf, entry)
		local m, h = Props.fuse(self.items, cf)
		return m, h, self:pickup(m, h, "Запобіжник", true, function()
			self:found(entry)
			self.team.fuses += 1
			self:broadcast("Event", "Pickup", h.Position)
		end)
	end)
end

function Match:hideKey(kind, zone, name, color)
	self:hide(kind, zone, function(cf, entry)
		local m, h = Props.key(self.items, cf, color)
		return m, h, self:pickup(m, h, name, true, function()
			self:found(entry)
			self.team[kind] = true
			self:broadcast("Event", "Keys", h.Position)
		end)
	end)
end

function Match:hideNote(order, zone)
	local digit = string.sub(self.code, order, order)
	self:hide("note", zone, function(cf, entry)
		local m, h = Props.note(self.items, cf, digit, order)
		return m, h, self:pickup(m, h, "Записка", nil, function(player)
			self:found(entry)
			self.team.digits[order] = digit
			Net.send(player, "Page", Story.Notes[order].title, Story.Notes[order].text, `Цифра коду №{order}: {digit}`)
			self:broadcast("Event", "Paper", h.Position)
			self:broadcast("Msg", `Записка №{order}. Цифра: {digit}`, "note")
		end)
	end)
end

function Match:hideTag(zone)
	self:hide("tag", zone, function(cf, entry)
		local m, h = Props.tag(self.items, cf)
		return m, h, self:pickup(m, h, "Бирка пацієнта", true, function()
			self:found(entry)
			self.team.tags += 1
			self:broadcast("Event", "Paper", h.Position)
		end)
	end)
end

-- те, що лежить на видноті: батарейки, касети, аптечки. Решта меблів — для пошуку
function Match:placeItems()
	local items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = self.folder
	self.items = items
	self.usedRooms = {}

	local function take(zone)
		local spot = table.remove(self.map.tops[zone])
		return spot and spot.top
	end

	-- МАПА: на початку її ні в кого немає. Лежить на видноті в одній з кімнат старого крила
	local old = self.map.tops[1]
	for i, spot in old do
		if spot.room ~= "Приймальня" and spot.top.Position.Z < MapData.FLOOR_ROWS * MapData.CELL then
			table.remove(old, i)
			local m, h = Props.map(items, spot.top)
			self.mapRoom = spot.room
			self:pickup(m, h, "Мапа", true, function()
				self.mapFound = true
				self.steps += 1
				workspace:SetAttribute("MapFound", true)
				self:broadcast("Event", "Paper", h.Position)
			end)
			break
		end
	end

	-- касети з історією: по одній на зону
	for zone, tape in Story.Tapes do
		local m, h = Props.tape(items, (assert(take(zone), "Немає місця для касети")))
		self:pickup(m, h, "Касета", nil, function()
			self.tapes += 1
			self:broadcast("Event", "Tape", h.Position)
			-- запис чують усі
			self:broadcast("Page", tape.title, tape.text, `Касети: {self.tapes}/{#Story.Tapes}`)
		end)
	end
	-- дещо лежить просто на столах
	for zone = 1, 3 do
		for _ = 1, self.plan.Batteries // 2 do
			local cf = take(zone)
			if cf then
				self:battery(cf)
			end
		end
	end
	-- ПРИПАСИ: щогри в інших шухлядах, але в КОЖНІЙ кімнаті щось та є
	for zone = 1, 3 do
		local rooms = {}
		for _, spot in self.map.spots[zone] do
			rooms[spot.room] = rooms[spot.room] or {}
			table.insert(rooms[spot.room], spot)
		end
		local medkits = (if self.level == 1 then 5 elseif self.level == 2 then 3 else 2) + self.party // 2
		local names = {}
		for name in rooms do
			table.insert(names, name)
		end
		table.sort(names) -- порядок від словника не залежить, його задає лише випадок
		for _, name in MapBuilder.shuffle(names) do
			local list = MapBuilder.shuffle(rooms[name])
			for i = 1, math.max(1, math.floor(#list * Config.Loot[self.level] + math.random())) do
				if not list[i] then
					break
				end
				local dice = math.random()
				if dice < 0.22 and medkits > 0 then
					medkits -= 1
					list[i].loot = function(cf)
						return self:medkit(cf)
					end
				elseif dice < 0.5 then
					list[i].loot = function(cf)
						return self:pills(cf)
					end
				else
					list[i].loot = function(cf)
						return self:battery(cf)
					end
				end
			end
		end
		for _, spot in self.map.spots[zone] do
			self:searchable(spot)
		end
	end
end

-- ===== припаси =====
function Match:battery(cf)
	local m, h = Props.battery(self.items, cf)
	self:pickup(m, h, "Батарейка", nil, function(player, rec)
		if rec.battery > 92 then
			Net.send(player, "Msg", "Ліхтарик і так заряджений", "info")
			return false
		end
		rec.battery = math.min(100, rec.battery + Config.BatteryPickup)
		Net.send(player, "Event", "Pickup", h.Position)
		Net.send(player, "Msg", `+{Config.BatteryPickup}%`, "good")
		return true
	end)
	return m
end
function Match:medkit(cf)
	local m, h = Props.medkit(self.items, cf)
	self:pickup(m, h, "Аптечка", nil, function(player, rec)
		if rec.lives >= self.diff.Lives then
			Net.send(player, "Msg", "Ти цілий. Залиш її на потім або для друга", "info")
			return false
		end
		rec.lives += 1
		player:SetAttribute("Lives", rec.lives)
		Net.send(player, "Event", "Pickup", h.Position)
		Net.send(player, "Msg", "+1 життя", "good")
		return true
	end)
	return m
end
-- пігулки: одразу повні сили, а втома настає повільніше
function Match:pills(cf)
	local m, h = Props.pills(self.items, cf)
	self:pickup(m, h, "Пігулки", nil, function(player, rec)
		rec.stamina = 100
		rec.pillsUntil = self.clock + Config.PillsTime
		Net.send(player, "Event", "Pickup", h.Position)
		Net.send(player, "Msg", `Пігулки: сил вистачить надовше ({Config.PillsTime} с)`, "good")
		return true
	end)
	return m
end

-- ===== сходи й ліфт =====
function Match:wirePortals()
	for _, p in self.map.portals do
		local other
		for _, q in self.map.portals do
			if q.kind == p.kind and q.floor ~= p.floor then
				other = q
			end
		end
		local prompt = Props.prompt(p.handle, `{other.floor} поверх`, if p.kind == "lift" then "Ліфт" else "Сходи", 0.3)
		prompt.MaxActivationDistance = 12
		p.prompt = prompt
		self:onPrompt(prompt, function(player, rec)
			if p.kind == "lift" and not self.power then
				Net.send(player, "Event", "Locked", p.handle.Position)
				Net.send(player, "Msg", "Ліфт без струму. Спершу увімкни генератор", "info")
				return
			end
			-- інколи ліфт застрягає між поверхами
			local stuck = p.kind == "lift" and math.random() < Config.LiftStuckChance
			local wait = if stuck then 6 elseif p.kind == "lift" then 2.4 else 1
			rec.busy = true
			local root = rootOf(player)
			root.Anchored = true
			Net.send(player, "Travel", p.kind, other.floor, wait, stuck)
			self:broadcast("Event", "Stairs", p.handle.Position)
			task.delay(wait, function()
				if self.records[player] ~= rec or not self.running then
					return
				end
				rec.busy = false
				local now = rootOf(player)
				if now and rec.alive then
					rec.safeUntil = math.max(rec.safeUntil, self.clock + 1.5)
					player.Character:PivotTo(other.exit + Vector3.new(math.random(-20, 20) / 10, 0, 0))
					now.Anchored = false
				end
			end)
		end)
	end
end

-- ===== розділи: наступний відкривається лише після попереднього =====
function Match:startChapter(n)
	self.chapter = n
	self.steps += 1
	if n == 1 then
		for _ = 1, self.plan.Fuses do
			self:hideFuse()
		end
	elseif n == 2 then
		self:hideKey("red", 1, "Червоний ключ", Color3.fromRGB(220, 40, 34))
		self:hideNote(1, 1)
	elseif n == 3 then
		self:hideNote(2, 2)
		for _ = 1, self.plan.Tags // 3 do
			self:hideTag(2)
		end
		self:nextValve()
	elseif n == 4 then
		self:hideNote(3, 3)
		-- частина бирок лишилась у старому крилі: доведеться повернутись
		local old = self.plan.Tags // 4
		for i = 1, self.plan.Tags - self.plan.Tags // 3 do
			self:hideTag(if i <= old then 1 else 3)
		end
	elseif n == 5 then
		self:openDoor("Bolt") -- короткий шлях із палати 13 назад до сходів і виходу
	end
	if table.find(self.diff.Break, n) then
		self:breakPower()
	end
	if n > 2 then
		self:broadcast("Event", "Scene" .. n, START) -- після кожного завдання в лікарні щось міняється
	end
	if n > 1 then
		self:broadcast("Msg", `РОЗДІЛ {n} · {Story.Chapters[n]}`, "good")
		self:revive()
	end
	self:pushState()
end

-- новий розділ повертає загиблих друзів, а живим додає життя (крім «Кошмару»)
function Match:revive()
	for player, rec in self.records do
		if rec.alive and rec.lives < self.diff.Lives and self.level < 3 then
			rec.lives += 1
			player:SetAttribute("Lives", rec.lives)
			Net.send(player, "Msg", "+1 життя", "good")
		end
		if not rec.alive and not rec.escaped and rec.lives <= 0 then
			rec.alive, rec.busy, rec.lives = true, false, 1
			player:SetAttribute("Lives", 1)
			player:SetAttribute("Alive", true)
			self:toStart(rec)
			self:broadcast("Msg", `{player.DisplayName} знову з вами!`, "good")
		end
	end
end

-- вентилі крутять у будь-якому порядку, але по одному: між ними має спасти тиск. self.valve — той, куди веде підказка
function Match:nextValve()
	self.pressure = nil
	local v
	for i, x in self.map.valves do
		if not x.done then
			x.prompt.HoldDuration = 5
			x.lamp.Color, x.light.Color = Color3.fromRGB(255, 40, 30), Color3.fromRGB(255, 40, 30)
			x.light.Enabled = true
			if not v then
				v, self.valve = x, i
			end
		end
	end
	self:broadcast("Event", "ValveReady", v.wheel.Position)
	self:broadcast("Msg", `Вентиль {self.team.valves + 1}/{self.plan.Valves} можна крутити: {v.room}`, "info")
	self:pushState()
end

function Match:powerOn()
	self.warm = nil
	self:setPower(true)
	self:broadcast("Event", "Power", self.map.generator.panel.Position)
	if self.dark then -- полагодили після Віри
		self.diff.Near, self.diff.Avoid, self.dark = self.dark.Near, self.dark.Avoid, nil
		self:pushState()
		return
	end
	self:radio("Power") -- струм відмикає замки підвалу
	self.freeAt = self.clock + self.diff.Release
	self:startChapter(2)
end

function Match:setPower(on_)
	self.power = on_
	workspace:SetAttribute("Power", on_)
	self:setLamps(if on_ then 0.5 else 0)
	for _, p in self.map.portals do
		if p.power then
			p.power(on_)
		end
	end
end

-- Віра ламає генератор: темно, ліфт і сейф мертві. Команда шукає нові запобіжники в старому крилі й запускає його знову
function Match:breakPower()
	local team, gen = self.team, self.map.generator
	if not self.power or self.exitOpening or team.exit then
		return
	end
	local burnt = math.min(Config.BreakFuses[self.party], team.inserted)
	team.inserted -= burnt
	gen.fill(team.inserted)
	self:setPower(false)
	for _ = 1, burnt do
		self:hideFuse()
	end
	on(self.genPrompt)
	-- у темряві вона сміливіша: частіше йде до гравців і рідше обходить їхні кімнати
	self.dark = { Near = self.diff.Near, Avoid = self.diff.Avoid }
	self.diff.Near, self.diff.Avoid = self.diff.Near + 0.2, self.diff.Avoid * 0.4
	self:broadcast("Event", "PowerOff", gen.panel.Position)
	self:broadcast("Msg", "ГЕНЕРАТОР ЗЛАМАНО! Знайдіть нові запобіжники", "bad")
	self:radio("Break")
end

-- чи пора підказувати, де лежить схована річ: на «СТРАШНО» — лише коли команда довго нічого не знаходить
function Match:helps()
	return not self.diff.Stuck or (self.steps == self.stepsSeen and self.clock - self.stepAt > self.diff.Stuck)
end

-- таймери розділів
function Match:stepTimers(dt)
	if self.steps ~= self.stepsSeen then
		self.stepsSeen, self.stepAt = self.steps, self.clock
	end
	if self:helps() ~= self.helped then
		self.helped = not self.helped
		self:pushState()
	end
	if self.exitLeft then
		local was = math.ceil(self.exitLeft)
		self.exitLeft -= dt
		if self.exitLeft <= 0 then
			self.exitLeft = nil
			self.exitOpen = true
			self:openDoor("Exit", "ВОРОТА ВІДЧИНЕНО! БІЖИ!")
		elseif math.ceil(self.exitLeft) ~= was then
			self:pushState()
		end
	end
	local before = math.ceil(self.warm or self.pressure or 0)
	if self.warm then
		local gen = self.map.generator.panel.Position
		local near = false
		for player, rec in self.records do
			local root = rootOf(player)
			if rec.alive and not rec.busy and root and (root.Position - gen).Magnitude < Config.GeneratorRadius then
				near = true
			end
		end
		if near ~= self.warmNear then
			self.warmNear = near
			self:pushState()
		end
		if near then
			self.warm -= dt
			self.warmNoise = (self.warmNoise or 6) - dt
			if self.warmNoise <= 0 then
				self.warmNoise = 14
				self:broadcast("Event", "Spark", gen)
				self:noise(gen, 90) -- гуркіт її приваблює
			end
			if self.warm <= 0 then
				self:powerOn()
				return
			end
		end
	elseif self.pressure then
		self.pressure -= dt
		if self.pressure <= 0 then
			self:nextValve()
			return
		end
	end
	if math.ceil(self.warm or self.pressure or 0) ~= before then
		self:pushState()
	end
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
	self:radio(id)
	self:pushState()
end

-- голос з історії (Story.Radio)
function Match:radio(key)
	local line = Story.Radio[key]
	if line then
		self:broadcast("Radio", line[1], line[2])
	end
end

function Match:progress()
	local n = 0
	for _, done in { self.power, self.doors.Red, self.team.valves >= self.plan.Valves, self.doors.Blue, self.team.exit } do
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
	self.genPrompt = genPrompt
	self:onPrompt(genPrompt, function(player)
		if self.calm or self.power or self.warm then
			return
		end
		if team.fuses == 0 then
			Net.send(player, "Msg", `Запобіжники в генератор: {team.inserted}/{self.plan.Fuses}`, "info")
			return
		end
		team.inserted += team.fuses
		team.fuses = 0
		gen.fill(team.inserted)
		self:broadcast("Event", "Spark", gen.panel.Position)
		self:noise(gen.panel.Position, 90)
		self.steps += 1
		if team.inserted >= self.plan.Fuses then
			off(genPrompt)
			self.warm = self.plan.WarmUp * (if self.dark then 0.6 else 1)
			self:broadcast("Msg", "Генератор розганяється. Тримайтеся поруч! Вона теж це чує...", "bad")
			self:radio("WarmUp")
		end
		self:pushState()
	end)

	-- 2. кольорові двері
	for _, d in { { "Red", "red", "Червоний ключ" }, { "Blue", "blue", "Синій ключ" } } do
		local id, key = d[1], d[2]
		local prompt = Props.prompt(map.doors[id].lock, "Відімкнути", d[3], 1)
		self:onPrompt(prompt, function(player)
			if not team[key] then
				Net.send(player, "Event", "Locked", map.doors[id].lock.Position)
				Net.send(player, "Msg", `Замкнено. Потрібно: {d[3]}`, "info")
				return
			end
			if self.doors[id] then
				return
			end
			self:openDoor(id, "Відчинено")
			self:startChapter(if id == "Red" then 3 else 4)
		end)
	end

	-- короткий шлях: засув лише з боку палати 13
	local bolt = map.doors.Bolt
	self:onPrompt(Props.prompt(bolt.lock, "Відсунути засув", "Каплиця", 2), function(player, _, root)
		if root.Position.X < bolt.slab.Position.X then
			Net.send(player, "Event", "Locked", bolt.lock.Position)
			Net.send(player, "Msg", "Засув з іншого боку", "info")
			return
		end
		self:openDoor("Bolt", "Відчинено")
	end)

	-- 3. вентилі
	for _, v in map.valves do
		local prompt = Props.prompt(v.wheel, "Перекрити газ", "Вентиль", 5)
		v.prompt = prompt
		v.light.Enabled = false
		v.lamp.Color = Color3.fromRGB(60, 20, 16)
		self:onPrompt(prompt, function(player)
			if v.done or self.valve == 0 then
				return
			end
			if self.pressure then
				Net.send(player, "Event", "Locked", v.wheel.Position)
				Net.send(player, "Msg", `Тиск спадає: {math.ceil(self.pressure)} с`, "info")
				return
			end
			v.done = true
			self.steps += 1
			off(prompt)
			v.lamp.Color = Color3.fromRGB(40, 220, 80)
			v.light.Color = Color3.fromRGB(40, 220, 80)
			team.valves += 1
			self:broadcast("Event", "Valve", v.wheel.Position)
			self:broadcast("Msg", `Газ перекрито: {team.valves}/{self.plan.Valves}`, "good")
			self:noise(v.wheel.Position, 100)
			if team.valves >= self.plan.Valves then
				self:radio("Valves")
				self:hideKey("blue", 2, "Синій ключ", Color3.fromRGB(50, 100, 255))
				self:broadcast("Msg", "Газ зник. Десь тут є синій ключ", "good")
			else
				self.pressure = self.plan.Pressure
				for _, x in map.valves do
					if not x.done then -- жовтий: зачекай. Кнопка одразу каже, скільки ще
						x.prompt.HoldDuration = 0
						x.lamp.Color, x.light.Color = Color3.fromRGB(255, 170, 40), Color3.fromRGB(255, 170, 40)
					end
				end
			end
			self:pushState()
		end)
	end

	-- 4. бирки: решта з дванадцяти вже висить на дошці
	local board = map.board
	local spare = 12 - self.plan.Tags
	for i = 1, spare do
		board.hang(i, Story.Patients[i])
	end
	local boardPrompt = Props.prompt(board.wood, "Повісити бирки", "Палата 13", 1.5)
	self:onPrompt(boardPrompt, function(player)
		if team.hung >= self.plan.Tags then
			return
		end
		if team.tags == 0 then
			Net.send(player, "Msg", `Бракує бирок: {self.plan.Tags - team.hung}`, "info")
			return
		end
		for _ = 1, team.tags do
			team.hung += 1
			board.hang(spare + team.hung, Story.Patients[spare + team.hung])
		end
		team.tags = 0
		self.steps += 1
		self:broadcast("Event", "Keys", board.wood.Position)
		self:noise(board.wood.Position, 60)
		if team.hung >= self.plan.Tags then
			off(boardPrompt)
			local digit = string.sub(self.code, 4, 4)
			team.digits[4] = digit
			self:radio("Tags")
			self:broadcast("Page", Story.Notes[4].title, Story.Notes[4].text, `Цифра коду №4: {digit}`)
			self:startChapter(5)
		else
			self:pushState()
		end
	end)

	-- 5. сейф
	local safe = map.safe
	self.safePrompt = Props.prompt(safe.pad, "Ввести код", "Сейф", 0)
	self:onPrompt(self.safePrompt, function(player)
		Net.send(player, "OpenSafe", (self:codeText()))
	end)

	-- 6. вихід
	local exit = map.doors.Exit
	local exitPrompt = Props.prompt(exit.lock, "Відімкнути", "Вихід", 3)
	self:onPrompt(exitPrompt, function(player)
		if self.calm or self.exitOpening then
			return
		end
		local missing = {}
		if not self.power then
			table.insert(missing, "електрика")
		end
		if team.valves < self.plan.Valves then
			table.insert(missing, "перекритий газ")
		end
		if not team.exit then
			table.insert(missing, "головний ключ із сейфа")
		end
		if #missing > 0 then
			Net.send(player, "Event", "Locked", exit.lock.Position)
			Net.send(player, "Msg", "Замкнено. Потрібно: " .. table.concat(missing, " · "), "info")
			return
		end
		self.exitOpening = true
		off(exitPrompt)
		workspace:SetAttribute("Final", true)
		self:spawnMonster()
		self.monster.enraged = true
		self:broadcast("Event", "Final", exit.lock.Position)
		self:broadcast("Msg", `Ворота відчиняються {self.plan.ExitOpen} с. ТІКАЙТЕ ВІД НЕЇ!`, "bad")
		self:radio("Final")
		-- ворота повільно повзуть угору: видно, що вони справді відчиняються
		self.exitLeft = self.plan.ExitOpen
		for _, p in exit.model:GetChildren() do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(self.plan.ExitOpen, Enum.EasingStyle.Linear), { CFrame = p.CFrame + Vector3.new(0, 4, 0) }):Play()
			end
		end
		self:pushState()
	end)
end

function Match:tryCode(player, code)
	local rec = self:active(player)
	local root = rootOf(player)
	if not rec or not root or rec.closet or type(code) ~= "string" or not string.match(code, "^%d%d%d%d$") then
		return
	end
	local safe = self.map.safe
	if self.safeOpen or (safe.pad.Position - root.Position).Magnitude > 16 then
		return
	end
	if not self.power then
		Net.send(player, "Event", "Locked", safe.pad.Position)
		Net.send(player, "Msg", "Сейф без струму. Спершу увімкни генератор", "info")
		return
	end
	if code ~= self.code then
		self:broadcast("Event", "WrongCode", safe.pad.Position)
		Net.send(player, "Msg", "Неправильний код! Вона почула сигнал...", "bad")
		self:noise(safe.pad.Position, 200)
		return
	end
	self.safeOpen = true
	self.steps += 1
	off(self.safePrompt)
	safe.open()
	self:broadcast("Event", "SafeOpen", safe.spot.Position)
	self:broadcast("Msg", "Візьми головний ключ із сейфа", "good")
	self:pickup(safe.key, safe.ring, "Головний ключ", true, function()
		self.team.exit = true
		self.steps += 1
		self:broadcast("Event", "Keys", safe.spot.Position)
		self:radio("Safe")
	end)
	self:pushState()
end

-- "3 _ 7 _" і скільки цифр уже знайдено
function Match:codeText()
	local list, found = {}, 0
	for i = 1, 4 do
		list[i] = self.team.digits[i] or "_"
		if self.team.digits[i] then
			found += 1
		end
	end
	return table.concat(list, " "), found
end

function Match:pushState()
	local t = self.team
	local digits, found = self:codeText()
	local map = self.map
	local list = {}
	local function add(text, done)
		table.insert(list, { text = text, done = done and true or false })
	end
	if self.arriving then
		add("Вийдіть із фургона", self.trip.isOut)
		add("Дійдіть до лікарні")
		self:broadcast("State", { objectives = list, final = false, steps = self.steps, items = {}, goals = self:goals(), places = {} })
		return
	end
	if self.calm then
		add(`Зніміть сюжет: {Show.done(self)}/{#self.shots}`)
		for _, s in self.shots do
			if s.done or Show.open(self, s) then
				add(`Зняти → {s.label}`, s.done)
			end
		end
		self:broadcast("State", { objectives = list, final = false, steps = self.steps, items = {}, goals = self:goals(), places = if self.mapFound then self:places() else {} })
		return
	end
	add(`РОЗДІЛ {self.chapter}/5 · {Story.Chapters[self.chapter]}`, false)
	if not self.mapFound then
		add("Знайди мапу: вона в одній із кімнат поблизу")
	end
	if self.warm then
		add(if self.warmNear == false then "ГЕНЕРАТОР ГЛУХНЕ! Поверніться до нього" else `Тримайтеся біля генератора: {math.ceil(self.warm)} с`)
	elseif not self.power then
		add(`Запобіжники в генератор: {t.inserted}/{self.plan.Fuses}` .. (if t.fuses > 0 then ` (+{t.fuses})` else ""))
	end
	if self.chapter == 1 then
		-- інші завдання відкриє струм
	elseif not self.doors.Red then
		add(if t.red then "Відімкни червоні двері" else "Знайди червоний ключ")
	elseif t.valves < self.plan.Valves then
		add(`Перекрий газ: {t.valves}/{self.plan.Valves}` .. (if self.pressure then ` · Тиск спадає: {math.ceil(self.pressure)} с` else ` · {map.valves[math.max(self.valve, 1)].room}`))
	elseif not self.doors.Blue then
		add(if t.blue then "Відімкни сині двері" else "Знайди синій ключ")
	end
	if self.doors.Red and t.hung < self.plan.Tags then
		add(`Бирки на дошку в палаті 13: {t.hung}/{self.plan.Tags}` .. (if t.tags > 0 then ` (+{t.tags})` else ""))
	end
	if not t.exit then
		-- поряд із кодом — кімната, де лежить наступна записка (крім «Кошмару»)
		local where = ""
		for _, item in self.lost do
			if item.kind == "note" and self.diff.Goals > 0 and self:helps() and where == "" then
				where = ` · {item.room}`
			end
		end
		add(if self.safeOpen then "Візьми головний ключ із сейфа" elseif found == 4 then `Відкрий сейф: {digits}` .. ` · {map.safe.room}` else `Код сейфа із записок: {digits}` .. where)
	else
		add(if self.exitOpen then "ВОРОТА ВІДЧИНЕНО! БІЖИ!" elseif self.exitLeft then `Ворота відчиняться за {math.ceil(self.exitLeft)} с` else "Відчини головний вихід")
	end
	self:broadcast("State", { objectives = list, final = self.exitOpening, steps = self.steps, items = { fuses = t.fuses, red = if t.red then 1 else 0, blue = if t.blue then 1 else 0, exit = if t.exit then 1 else 0, tags = t.tags }, goals = if self.diff.Goals > 0 then self:goals() else {}, places = if self.mapFound then self:places() else {} })
end

-- куди йти: точки для мапи. Для предметів — лише кімната, шукати все одно треба самому
local ROOMS = {}
for _, r in MapData.Rooms do
	ROOMS[r.id] = r
end
-- постійні позначки на знайденій мапі: генератор, газ, дошка, сейф
function Match:places()
	local map, out = self.map, {}
	local function put(kind, name, pos, done)
		table.insert(out, { kind = kind, name = name, x = pos.X, z = pos.Z, done = done and true or false })
	end
	put("power", "Генератор", map.generator.panel.Position, self.power)
	-- те, що за зачиненими дверима, не показуємо: туди ще рано
	if self.doors.Red then
		for _, v in map.valves do
			put("valve", "Газ", v.wheel.Position, v.done)
		end
	end
	if self.doors.Blue then
		put("board", "Бирки", map.board.wood.Position, self.team.hung >= self.plan.Tags)
	end
	put("safe", "Сейф", map.safe.pad.Position, self.team.exit)
	return out
end

function Match:goals()
	local t, map, out = self.team, self.map, {}
	-- main: точно відомо, куди йти, тож позначку видно просто в кімнаті. Для схованих речей — лише кімната
	local function mark(kind, pos, where, main)
		table.insert(out, { kind = kind, x = pos.X, z = pos.Z, where = where, main = main })
	end
	if self.arriving then
		mark("door", self.trip.entry.Position, "Дійдіть до лікарні", true)
		return out
	end
	if self.calm then
		for _, s in self.shots do
			if Show.open(self, s) then
				mark("shot", s.pos, s.label, true)
			end
		end
		return out
	end
	if not self.mapFound then
		mark("map", MapBuilder.center(ROOMS[self.mapRoom]), self.mapRoom)
		return out
	end
	if t.exit then
		mark("exit", map.doors.Exit.slab.Position, "Приймальня", true)
		return out
	end
	local shown = 0
	for _, item in self.lost do
		if shown >= self.diff.Goals or not self:helps() then
			break
		end
		if item.zone == 1 or (item.zone == 2 and self.doors.Red) or (item.zone == 3 and self.doors.Blue) then
			mark(item.kind, MapBuilder.center(ROOMS[item.room]), item.room)
			shown += 1
		end
	end
	if self.warm or (not self.power and t.fuses > 0) then
		mark("power", map.generator.panel.Position, "Генераторна", true)
	end
	if t.red and not self.doors.Red then
		mark("redDoor", map.doors.Red.lock.Position, "Відімкни червоні двері", true)
	end
	if self.doors.Red then
		local v = map.valves[self.valve]
		if v and not v.done and not self.pressure then
			mark("valve", v.wheel.Position, v.room, true)
		end
		if t.blue and not self.doors.Blue then
			mark("blueDoor", map.doors.Blue.lock.Position, "Відімкни сині двері", true)
		end
	end
	if self.doors.Blue and t.tags > 0 then
		mark("board", map.board.wood.Position, "Палата 13", true)
	end
	local _, digits = self:codeText()
	mark("safe", map.safe.pad.Position, map.safe.room, digits == 4) -- на мапі завжди, але останнім у списку
	-- перша в списку — те, що робити зараз: спершу точні місця
	local sorted = {}
	for _, main in { true, false } do
		for _, g in out do
			if (g.main == true) == main then
				table.insert(sorted, g)
			end
		end
	end
	return sorted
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
		local prompt = Props.prompt(c.handle, "Сховатися", c.label or "Шафа", 0)
		if c.low then
			c.handle:SetAttribute("Hideout", true)
		end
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
			c.handle:SetAttribute("Occupant", player.UserId) -- сховався: працює лише кнопка «Вийти» цієї схованки
			player:SetAttribute("UnderBed", c.low == true)
			player:SetAttribute("ClosetView", c.view or c.inside) -- куди дивитися: крізь щілини на вихід
			player:SetAttribute("Hidden", true)
			prompt.ActionText = "Вийти"
			root.Anchored = true
			player.Character:PivotTo(c.inside)
			self:broadcast("Event", if c.low then "Empty" else "Locker", c.handle.Position)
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
	c.handle:SetAttribute("Occupant", nil)
	rec.player:SetAttribute("Hidden", false)
	local root = rootOf(rec.player)
	if root then
		rec.player.Character:PivotTo(c.outside)
		root.Anchored = false
	end
	self:broadcast("Event", if c.low then "Empty" else "Locker", c.handle.Position)
end

-- ===== ліхтарик і рух =====
function Match:setLight(rec, on)
	on = on and rec.battery > 0
	rec.light = on and rec.hand == "light"
	rec.film = on and rec.hand == "camera"
	rec.player:SetAttribute("Light", rec.light)
	rec.player:SetAttribute("Film", rec.film)
	if rec.torch then
		rec.torch.Enabled = rec.light
	end
end

function Match:toggleLight(player)
	local rec = self:active(player)
	if rec and not rec.closet then
		local on = rec.light or rec.film
		if rec.battery <= 0 and not on then
			Net.send(player, "Msg", "Батарейка сіла! Шукай нову", "bad")
			return
		end
		if rec.hand == "none" then
			rec.hand = "light"
			player:SetAttribute("Hand", rec.hand)
		end
		self:setLight(rec, not on)
	end
end

-- рюкзак: що в руках. Нова річ спершу вимкнена
local HANDS = { light = true, camera = true, none = true }
function Match:setHand(player, item)
	local rec = self:active(player)
	if rec and not rec.closet and type(item) == "string" and HANDS[item] and rec.hand ~= item then
		self:setLight(rec, false)
		rec.hand = item
		player:SetAttribute("Hand", item)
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
				hands = self.clock < (rec.handsUntil or 0),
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

-- невидима точка, яку рухає сервер: тіло навколо неї малює кожен клієнт
function Match:marker(tag)
	local root = Props.part(self.folder, tag .. "Root", Vector3.new(1, 1, 1), CFrame.new(Nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y)), Color3.new(), nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	CollectionService:AddTag(root, tag)
	return root
end

function Match:spawnMonster()
	if self.monster then
		return
	end
	local root = self:marker("Monster")
	root:SetAttribute("State", "patrol")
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
	}, self.diff)
	self.openHatch()
	self:radio("Awake")
	self:broadcast("Event", "Awake", root.Position)
	self:broadcast("Msg", "Підвал відчинено...", "bad")
end

-- Тринадцятий: ходить лише там, де газ уже не йде
function Match:stepThirteen(dt)
	if not self.thirteen then
		self.thirteen = Thirteen.new(self.nav, self:marker("Thirteen"), {
			targets = function()
				return self:targets()
			end,
			vira = function()
				return self.monster
			end,
			awake = function()
				return self.power and not self.exitOpening
			end,
			first = function()
				self:radio("Thirteen")
			end,
			touch = function(t)
				local rec = t.rec
				local warned = rec.touched
				rec.touched = true
				self:caught(rec, "thirteen", self.diff.Thirteen.Warn and not warned)
			end,
		}, self.diff.Thirteen, self.party)
	end
	self.thirteen:step(dt)
end

-- kind: monster — Віра, mannequin — манекен, thirteen — Тринадцятий; spare — цього разу лише налякав
function Match:caught(rec, kind, spare)
	if rec.busy or not rec.alive then
		return
	end
	local asleep = kind == "thirteen"
	rec.busy = true
	self:leaveCloset(rec)
	self:setLight(rec, false)
	if not spare then
		rec.lives -= 1
	end
	rec.player:SetAttribute("Lives", rec.lives)
	local root = rootOf(rec.player)
	if root then
		root.Anchored = true
	end
	Net.send(rec.player, "Caught", rec.lives, kind, spare)
	if kind == "monster" then
		self:broadcast("Event", "Attack", root and root.Position or START)
	end
	if asleep then
		rec.battery = math.min(rec.battery, 20) -- поки йшов уві сні, батарейка майже сіла
	else
		self:broadcast("Event", "Scream", root and root.Position or START)
	end
	task.delay(if asleep then 5.5 else 2.8, function()
		rec.busy = false
		if not self.running or not self.records[rec.player] then
			return
		end
		if rec.lives <= 0 then
			self:kill(rec)
		else
			self:toStart(rec, asleep)
		end
	end)
end

-- ===== головний цикл =====
function Match:step(dt)
	self.clock += dt
	if self.calm then
		Show.step(self, dt)
	else
		self:stepTimers(dt)
		-- вона виходить, коли струм відімкне підвал. А якщо довго не лагодити — виб'є люк сама
		if not self.monster and self.clock > (self.freeAt or self.nightAt + self.diff.Delay) then
			self:spawnMonster()
		end
	end
	for player, rec in self.records do
		local root = rootOf(player)
		-- Roblox ставить нового персонажа на спавн у лобі із запізненням, уже після нас: повертаємо в лікарню
		if root and root.Position.Z < LOBBY_EDGE then
			if rec.alive and not rec.escaped then
				self:toStart(rec)
			else
				self:toLimbo(rec)
			end
		end
		if rec.alive and not rec.escaped and root then
			-- витривалість
			local v = root.AssemblyLinearVelocity
			local moving = Vector3.new(v.X, 0, v.Z).Magnitude > 2
			if rec.mode == "sprint" and moving and not rec.closet then
				rec.stamina = math.max(0, rec.stamina - Config.StaminaDrain * (if self.clock < (rec.pillsUntil or 0) then 0.35 else 1) * dt)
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
			if (rec.light or rec.film) and not self.calm then
				rec.battery = math.max(0, rec.battery - (if rec.film then Config.CameraDrain else Config.BatteryDrain) * dt)
				if rec.battery <= 0 then
					self:setLight(rec, false)
					Net.send(player, "Msg", "Батарейка сіла! Шукай нову", "bad")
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
				if cy >= MapData.Porch.y and Nav.floorAt(cy) == 1 then
					rec.escaped = true
					if Match.onWin then
						Match.onWin(player, self.level)
					end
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
			}, self.plan.Mannequins, self.diff.Doll)
		end
		if not (self.thirteen and self.thirteen.prey) then -- поки ходить він, манекени завмирають: дивитися на обох одразу не можна
			self.mannequins:step(dt)
		end
	end
	if self.diff.Thirteen and self.team.valves >= self.plan.Valves then
		self:stepThirteen(dt)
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
	self.votes = {}
	self:broadcast("Ending", #escaped > 0, escaped, math.floor(self.clock), Config.EndTime)
	task.delay(if next(self.records) then Config.EndTime else 0, function()
		self:destroy()
	end)
end

-- вибір після фіналу: "again" — ще раз тією ж командою, "lobby" — одразу в лобі
function Match:endChoice(player, choice)
	if self.running or self.destroyed or not self.records[player] then
		return
	end
	if choice == "lobby" then
		self:release(player)
		self.onDone({ player }, {}, self.level)
		self:remove(player) -- сам перерахує голоси решти
		return
	elseif choice == "again" then
		self.votes[player] = true
	else
		return
	end
	self:countVotes()
end

function Match:countVotes()
	local yes, all = 0, 0
	for player in self.records do
		all += 1
		if self.votes[player] then
			yes += 1
		end
	end
	if yes == all then
		self:destroy()
	else
		self:broadcast("Votes", yes, all)
	end
end

function Match:release(player)
	player:SetAttribute("InMatch", false)
	player:SetAttribute("Hidden", false)
	player:SetAttribute("Light", false)
	player:SetAttribute("Film", false)
	player:SetAttribute("Shot", nil)
end

function Match:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	local players, again = {}, {}
	for player, rec in self.records do
		table.insert(if self.votes and self.votes[player] then again else players, player)
		for _, c in rec.conns do
			c:Disconnect()
		end
	end
	for _, c in self.conns do
		c:Disconnect()
	end
	table.clear(self.records)
	Arrive.clear(self)
	self.folder:Destroy()
	for _, name in { "MapFound", "Difficulty", "Power", "Final", "DoorRed", "DoorBlue", "DoorBolt", "DoorExit", "Calm", "Shots" } do
		workspace:SetAttribute(name, nil)
	end
	Match.current = nil
	for _, list in { players, again } do
		for _, player in list do
			if player.Parent then
				self:release(player)
			end
		end
	end
	self.onDone(players, again, self.level)
end

return Match
