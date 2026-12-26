--!nonstrict
-- ЕФІР: спокійний початок матчу. Світло горить, Віри немає, команда знімає кілька кадрів для телешоу.
-- Після кожного кадру стається щось дивне. Останній кадр — люк підвалу. Потім світло гасне і починається гра.
-- Замки підвалу відмикає струм: коли команда полагодить генератор, вона сама випустить Віру.
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local MapData = require(Shared.MapData)
local Nav = require(Shared.Nav)
local MapBuilder = require(script.Parent.MapBuilder)
local Props = require(script.Parent.Props)
local Arrive = require(script.Parent.Arrive)

local Show = {}
local M = Enum.Material
local C = Color3.fromRGB
local part = Props.part
local SOFT = { CanCollide = false, CanQuery = false }
local GATE_UP = 8.4 -- на скільки стадів піднята брама, поки все спокійно

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
local function spot(x, y)
	return CFrame.new(MapBuilder.center({ x = x, y = y, w = 1, h = 1 }, 0))
end

-- ===== що знімаємо. Кожна річ повертає: куди дивитися і що з нею стане після кадру =====
local function photo(parent)
	local m, at = model(parent, "ShotPhoto"), spot(15, 28) * CFrame.Angles(0, -0.5, 0)
	for _, x in { -1, 1 } do
		part(m, "Leg", Vector3.new(0.2, 6, 0.2), at * CFrame.new(x, 2.9, 0) * CFrame.Angles(0.1, 0, x * 0.12), C(70, 50, 34), M.WoodPlanks, SOFT)
	end
	local frame = part(m, "Frame", Vector3.new(4, 2.8, 0.2), at * CFrame.new(0, 4.6, 0.3), C(60, 42, 28), M.WoodPlanks, SOFT)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		Props.text(frame, face, "ТИХА ГАВАНЬ\n1980", C(210, 196, 160))
	end
	return at.Position + Vector3.new(0, 4.6, 0), function()
		frame.CFrame *= CFrame.Angles(0, 0, 0.45) -- рамка перекосилась
	end
end

local function candles(parent)
	local m, at = model(parent, "ShotCandles"), spot(21, 28)
	local flames = {}
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		local h = 0.8 + i % 3 * 0.35
		local p = at * CFrame.new(math.cos(a) * 2, h / 2, math.sin(a) * 2)
		part(m, "Candle", Vector3.new(0.4, h, 0.4), p, C(206, 196, 170), M.SmoothPlastic, SOFT)
		flames[i] = part(m, "Flame", Vector3.new(0.18, 0.4, 0.18), p * CFrame.new(0, h / 2 + 0.2, 0), C(255, 170, 70), M.Neon, SOFT)
	end
	local glow = Props.light(flames[1], C(255, 150, 70), 16, 1.2)
	return at.Position + Vector3.new(0, 2, 0), function()
		glow.Enabled = false
		for _, f in flames do
			f.Transparency = 1 -- усі свічки згасли разом
		end
	end
end

local function doll(parent)
	local m = model(parent, "ShotDoll")
	local cloth, skin, dark = C(120, 40, 44), C(206, 190, 174), C(8, 6, 6)
	local root = part(m, "Body", Vector3.new(1.1, 1.5, 0.8), CFrame.new(0, 1.3, 0), cloth, M.Fabric, SOFT)
	part(m, "Skirt", Vector3.new(1.6, 0.6, 1.4), CFrame.new(0, 0.5, -0.1), cloth, M.Fabric, SOFT)
	part(m, "Head", Vector3.new(1.3, 1.3, 1.3), CFrame.new(0, 2.7, 0), skin, M.SmoothPlastic, { CanCollide = false, CanQuery = false, Shape = Enum.PartType.Ball })
	part(m, "Hair", Vector3.new(1.4, 0.9, 1.1), CFrame.new(0, 3.05, 0.22), C(24, 18, 16), M.Fabric, SOFT)
	for _, x in { -1, 1 } do
		part(m, "Eye", Vector3.new(0.28, 0.28, 0.2), CFrame.new(x * 0.28, 2.8, -0.58), dark, M.SmoothPlastic, SOFT)
		part(m, "Arm", Vector3.new(0.3, 1.2, 0.3), CFrame.new(x * 0.75, 1.3, -0.2) * CFrame.Angles(0.5, 0, x * 0.3), skin, M.SmoothPlastic, SOFT)
		part(m, "Leg", Vector3.new(0.35, 0.35, 1.4), CFrame.new(x * 0.35, 0.25, -1), skin, M.SmoothPlastic, SOFT)
	end
	m.PrimaryPart = root
	m:PivotTo(spot(18, 4) * CFrame.new(0, 1.3, 0))
	return spot(18, 4).Position + Vector3.new(0, 2, 0), function()
		-- поки ніхто не дивиться, лялька опиняється біля люка
		m:PivotTo(spot(8, 3) * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	end
end

-- люк у підвал на підлозі складу: дві стулки, ланцюг і темрява під ними
local function hatch(parent)
	local s = MapData.MonsterStart
	local m, at = model(parent, "Hatch"), spot(s.x, s.y)
	part(m, "Pit", Vector3.new(6, 0.06, 6), at * CFrame.new(0, 0.05, 0), C(0, 0, 0), M.SmoothPlastic, SOFT)
	local leaves = {}
	for _, x in { -1, 1 } do
		local leaf = part(m, "Leaf", Vector3.new(3.1, 0.3, 6.2), at * CFrame.new(x * 1.56, 0.25, 0), C(74, 70, 66), M.DiamondPlate, SOFT)
		leaves[x] = leaf
		part(m, "Edge", Vector3.new(0.3, 0.35, 6.6), at * CFrame.new(x * 3.2, 0.2, 0), C(40, 38, 36), M.Metal, SOFT)
	end
	local sign = part(m, "Sign", Vector3.new(1.2, 0.08, 3.4), at * CFrame.new(0, 0.46, 1.7) * CFrame.Angles(0, -math.pi / 2, 0), C(120, 16, 14), M.Metal, SOFT)
	Props.text(sign, Enum.NormalId.Top, "Підвал", C(230, 220, 200))
	local chain = {}
	for i = 1, 9 do
		chain[i] = part(m, "Chain", Vector3.new(0.7, 0.16, 0.32), at * CFrame.new(i * 0.6 - 3, 0.5, -0.6) * CFrame.Angles(i % 2 * math.pi / 2, 0.1, 0), C(110, 108, 104), M.Metal, SOFT)
	end
	-- лампочка замка: червона, доки є ланцюг струму; згасла — підвал відімкнено
	local lamp = part(m, "LockLamp", Vector3.new(0.5, 0.3, 0.5), at * CFrame.new(0, 0.55, -2.2), C(255, 50, 36), M.Neon, SOFT)
	Props.light(lamp, C(255, 60, 40), 10, 1)
	return at.Position + Vector3.new(0, 1, 0), nil, function()
		sign.CFrame *= CFrame.new(2, -0.3, -5) * CFrame.Angles(0, 0.7, 0)
		lamp:Destroy()
		for i, c in chain do
			c.CFrame *= CFrame.new(math.random(-20, 20) / 10, 0, (i - 5) * 0.6)
		end
		for x, leaf in leaves do
			local open = at * CFrame.new(x * 3.2, 0.3, 0) * CFrame.Angles(0, 0, x * -1.9) * CFrame.new(-x * 1.5, 0, 0)
			TweenService:Create(leaf, TweenInfo.new(0.35, Enum.EasingStyle.Back), { CFrame = open }):Play()
		end
	end
end

local function writings(match, on)
	for _, p in match.map.folder:GetDescendants() do
		if p.Name == "Writing" then
			local gui = p:FindFirstChildOfClass("SurfaceGui")
			if gui then
				gui.Enabled = on
			end
		end
	end
end

-- ===== початок =====
function Show.build(match)
	local folder = model(match.folder, "Show")
	match.shots = {}
	local list = { { "Приймальня", photo }, { "Каплиця", candles }, { "Дитяча", doll } }
	for _, s in list do
		local pos, after = s[2](folder)
		table.insert(match.shots, { room = s[1], label = s[1], pos = pos, after = after, time = 0, done = match.quick })
	end
	local pos, _, open = hatch(folder)
	match.openHatch = open
	table.insert(match.shots, { room = "Склад", label = "Підвал", pos = pos, time = 0, done = false, last = true })
	Arrive.build(match)
end

function Show.start(match)
	match.calm = true
	match.showLeft = Config.ShowTime
	workspace:SetAttribute("Calm", true)
	workspace:SetAttribute("Shots", 0)
	for _, l in match.map.lamps do
		l:SetAttribute("On", true)
		l:SetAttribute("Broken", false)
	end
	writings(match, false)
	match.map.generator.panel:SetAttribute("Off", true) -- ще працює: чіпати нема чого
	match.map.doors.Exit.lock:SetAttribute("Off", true)
	-- брама ще відчинена. Є подвір'я — крізь неї й заходять, а немає — без сюжету режисер не чекає
	local exit = match.map.doors.Exit
	if match.trip then
		Arrive.start(match)
	else
		match.fence = part(match.folder, "Fence", exit.slab.Size, exit.slab.CFrame, C(0, 0, 0), nil, { Transparency = 1, CanQuery = false })
	end
	for _, p in exit.model:GetChildren() do
		if p:IsA("BasePart") then
			p.CFrame += Vector3.new(0, GATE_UP, 0)
		end
	end
	match:pushState()
end

function Show.done(match)
	local n = 0
	for _, s in match.shots do
		n += if s.done then 1 else 0
	end
	return n
end

-- чи можна вже знімати: люк — лише останнім
function Show.open(match, s)
	return not s.done and (not s.last or Show.done(match) == #match.shots - 1)
end

local function films(rec, root, s)
	if not rec.film or rec.busy or rec.closet then
		return false
	end
	local room = Nav.roomAt(Nav.toCell(root.Position))
	local to = (s.pos - root.Position) * Vector3.new(1, 0, 1)
	if not room or room.id ~= s.room or to.Magnitude > 24 then
		return false
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return to.Magnitude < 3 or (look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) > 0.75)
end

local function finish(match, s)
	s.done = true
	match.steps += 1
	local n = Show.done(match)
	workspace:SetAttribute("Shots", n)
	match:broadcast("Event", "Shot" .. n, s.pos)
	match:radio("Shot" .. n)
	if s.after then
		task.delay(3, function()
			if not match.destroyed then
				s.after()
			end
		end)
	end
	-- світло з кожним кадром гірше
	for _, l in match.map.lamps do
		if math.random() < 0.08 * n then
			l:SetAttribute("Broken", true)
		end
	end
	if n >= #match.shots then
		match.nightIn = 7 -- стукіт з-під люка, режисер кричить... і темрява
	end
	match:pushState()
end

function Show.step(match, dt)
	if match.arriving then
		Arrive.step(match, dt)
		return
	end
	match.showLeft -= dt
	if match.nightIn then
		match.nightIn -= dt
	end
	if (match.nightIn and match.nightIn <= 0) or match.showLeft <= 0 then
		Show.night(match)
		return
	end
	local seen = {}
	for _, s in match.shots do
		if Show.open(match, s) then
			local any = false
			for player, rec in match.records do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if rec.alive and root and films(rec, root, s) then
					any = true
					seen[player] = s
				end
			end
			s.time = if any then s.time + dt else math.max(0, s.time - dt)
			if s.time >= Config.ShotTime then
				finish(match, s)
				break
			end
		end
	end
	-- скільки вже знято: смужка у видошукачі
	for player in match.records do
		local s = seen[player]
		local value = if s and not s.done then math.ceil(s.time / Config.ShotTime * 20) / 20 else nil
		if player:GetAttribute("Shot") ~= value then
			player:SetAttribute("Shot", value)
		end
	end
end

-- ===== темрява: брама падає, починається перший розділ =====
function Show.night(match)
	if not match.calm then
		return
	end
	match.calm = false
	match.nightAt = match.clock
	workspace:SetAttribute("Calm", nil)
	for player in match.records do
		player:SetAttribute("Shot", nil)
	end
	match:setLamps(0.16)
	writings(match, true)
	match.map.generator.panel:SetAttribute("Off", nil)
	match.map.doors.Exit.lock:SetAttribute("Off", nil)
	if match.fence then
		match.fence:Destroy()
	end
	Arrive.leave(match)
	local exit = match.map.doors.Exit
	for _, p in exit.model:GetChildren() do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = p.CFrame - Vector3.new(0, GATE_UP, 0) }):Play()
		end
	end
	match:broadcast("Event", "Night", exit.lock.Position - Vector3.new(0, GATE_UP, 0))
	match:broadcast("Msg", "СВІТЛО ЗГАСЛО! ДВЕРІ ЗАЧИНЕНО!", "bad")
	match:radio("Night")
	match:startChapter(1)
end

return Show
