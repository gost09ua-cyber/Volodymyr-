--!nocheck
-- Окремі сценарії: tests/extra scares | teleport | reserved | leave | closet | floors | dolls | buttons | bag | turns | show | stats | retry | guide | work | steps | lobby | host | arrive | thirteen | film
local process = require("@lune/process")
local Mock = require("./mock")
local V3 = require("@lune/roblox").Vector3
local what = process.args[1]
math.randomseed(7)
Mock.studio = what ~= "teleport" and what ~= "reserved" and what ~= "retry"
if what == "reserved" then
	Mock.privateId = "abc"
	Mock.lateSpawn = true
	Mock.teleportData = { party = 3 }
end
Mock.setup()
local rs = Mock.service("ReplicatedStorage")
local server = Mock.context(true)
local contexts = { server }
Mock.task.spawn(function()
	server.load(Mock.serverTree)
end)
local function run(sec, fn)
	local stop = Mock.now + sec
	while Mock.now < stop do
		if fn and fn() then
			return true
		end
		Mock.tick(1 / 30, contexts)
		if #Mock.errors > 0 then
			print("ПОМИЛКА:", Mock.errors[1])
			process.exit(1)
		end
	end
	return false
end
local Match = server.require(Mock.serverTree:FindFirstChild("Match"))
local Config = server.require(rs.Shared.Config)
if table.find({ "dolls", "bag", "turns", "buttons", "closet", "floors", "scares", "stats" }, what) then
	Config.Show = false -- одразу темрява: ефір перевіряє сценарій show
end
local MapData = server.require(rs.Shared.MapData)
local function MapBuilderCenter(r)
	return server.require(Mock.serverTree:FindFirstChild("MapBuilder")).center(r, 4)
end
-- пройти приїзд одразу: відчинити лікарню й зайти всередину
local function arrived(m)
	if m.arriving then
		local Arrive = server.require(Mock.serverTree:FindFirstChild("Arrive"))
		Arrive.open(m)
		Arrive.inside(m)
		run(9)
	end
end
local function onPad(p, dz)
	local lift = MapData.LOBBY + MapData.LIFTS[2]
	p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(lift.X, lift.Y + 3, lift.Z + dz)
end

if what == "teleport" then
	local a, b = Mock.addPlayer("A"), Mock.addPlayer("B")
	onPad(a, 0)
	onPad(b, 1)
	run(15)
	assert(#Mock.teleports == 0, "зарано")
	run(10)
	assert(#Mock.teleports == 1 and #Mock.teleports[1].players == 2, "команда не телепортувалась разом")
	local o = Mock.teleports[1].options
	assert(o.ShouldReserveServer == true and o._p.Data.party == 2)
	-- телепорт зламався -> граємо на місці
	Mock.failTeleport = true
	run(45, function()
		return Match.current ~= nil
	end)
	assert(Match.current, "немає запасного варіанту")
elseif what == "reserved" then
	local a = Mock.addPlayer("A")
	-- разом із клієнтом: код двору не сміє нічого робити на сервері матчу
	Mock.localPlayer = a
	Mock.service("Players").LocalPlayer = a
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(2)
	assert(not Match.current, "не дочекався команди")
	local b = Mock.addPlayer("B")
	run(27)
	assert(Match.current, "матч не почався без третього")
	assert(a:GetAttribute("InMatch") and b:GetAttribute("InMatch"))
	local late = Mock.addPlayer("C")
	run(1)
	assert(late:GetAttribute("InMatch"), "запізнілого не пустило")
	run(2)
	for _, p in { a, b, late } do
		assert(p.Character.HumanoidRootPart.Position.Z > 100, "гравець лишився в лобі замість лікарні")
	end
	Mock.spawnCharacter(b) -- Reset посеред гри
	run(2)
	assert(b.Character.HumanoidRootPart.Position.Z > 100, "після Reset лишився в лобі")
	for _, p in { a, b, late } do
		Match.current.records[p].lives = 1
		Match.current:caught(Match.current.records[p], "monster")
	end
	run(5)
	local m = Match.current
	m:endChoice(a, "lobby")
	run(1)
	assert(#Mock.teleports == 1 and #Mock.teleports[1].players == 1, "не повернуло в лобі того, хто вибрав")
	Mock.removePlayer(a)
	m:endChoice(b, "again")
	m:endChoice(late, "again")
	run(3)
	assert(Match.current ~= m and Match.current.running and Match.current.records[b] and Match.current.records[late], "решта не грає ще раз")
elseif what == "dolls" then
	-- манекени: дають час обернутись, не чіпають того, хто шукає в шухляді, на «ЛЕГКО» лише лякають
	local p = Mock.addPlayer("A")
	local hall = server.require(Mock.serverTree:FindFirstChild("MapBuilder")).center({ x = 38, y = 26, w = 1, h = 2 }, 3)
	for level = 1, 3 do
		p:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, level)
		m:add(p)
		m:openDoor("Blue")
		m.spawnMonster = function() end -- лише манекени
		run(6)
		local rec = m.records[p]
		local by, at
		local caught = m.caught
		function m:caught(r, kind)
			by, at = kind, at or m.clock
			return caught(m, r, kind)
		end
		p.Character.HumanoidRootPart.CFrame = Mock.CFrame.lookAt(hall, hall + V3.new(0, 0, 10))
		local from = m.clock
		run(12, function()
			rec.handsUntil = m.clock + 1
			return by ~= nil
		end)
		assert(not by, "манекен напав на того, хто шукає в шухляді")
		rec.handsUntil = 0
		from = m.clock
		run(60, function()
			return by ~= nil
		end)
		if level == 1 then
			assert(not by, "на «ЛЕГКО» манекен забрав життя")
		else
			assert(by == "mannequin" and at - from > (if level == 2 then 5 else 2), `манекен напав зашвидко або ніколи: {at and at - from}`)
			by = nil
			run(5)
			p.Character.HumanoidRootPart.CFrame = Mock.CFrame.lookAt(hall, hall + V3.new(0, 0, 10))
			run(40, function()
				return by ~= nil
			end)
			assert(not by, "після нападу манекени не відпочивають")
		end
		m:destroy()
		run(1)
	end
elseif what == "bag" then
	-- рюкзак: камера бачить у темряві, але вона її світла не помічає; налаштування пересувають кнопки
	local p = Mock.addPlayer("A")
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	Mock.service("UserInputService").PreferredInput = require("@lune/roblox").Enum.PreferredInput.Touch
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	local m = Match.new(function() end, 2)
	m:add(p)
	m.spawnMonster = function() end
	run(20)
	local rec = m.records[p]
	local hud = p.PlayerGui.Hud
	assert(rec.hand == "camera", "камера має бути в руках")
	m:setHand(p, "light")
	m:toggleLight(p)
	assert(rec.light and not rec.film and m:targets()[1].light, "ліхтарик не світить")
	m:setHand(p, "camera")
	assert(not rec.light and not rec.film, "нова річ має бути вимкнена")
	m:toggleLight(p)
	assert(rec.film and not rec.light and not m:targets()[1].light, "камеру видно як ліхтарик")
	local before = rec.battery
	run(2)
	assert(rec.battery < before and Mock.service("Lighting").NightVision.Enabled, "камера не працює")
	assert(hud.Match.Touch.Light.Text == "CAMERA", "кнопка не змінилась") -- переклад англійською
	m:setHand(p, "сокира")
	m:setHand(p, nil)
	assert(rec.hand == "camera", "чужа річ у руках")
	m:setHand(p, "none")
	assert(not rec.film, "схована камера знімає")
	assert(hud.Match.Touch.Crouch.Position.X.Scale < 0.5)
	hud.Settings.Row5.Crouch.Activated:Fire()
	assert(hud.Match.Touch.Crouch.Position.X.Scale > 0.5, "кнопка не перейшла праворуч")
	hud.Settings.Row1.Less.Activated:Fire()
	assert(Mock.service("SoundService").Sound.Volume == 0.9, "гучність")
	hud.Tools.Bag.Activated:Fire()
	assert(hud.Bag.Visible)
	hud.Tools.Settings.Activated:Fire()
	assert(hud.Settings.Visible and not hud.Bag.Visible, "два вікна одразу")
elseif what == "guide" then
	-- значок у кімнатах: «ЛЕГКО» — одразу, «СТРАШНО» — лише коли команда застрягла, «КОШМАР» — ніколи
	local p = Mock.addPlayer("Anna")
	run(1)
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(1)
	local ws = Mock.service("Workspace")
	local gui
	for _, d in p.PlayerGui:GetDescendants() do
		if d.Name == "Marker" and d:FindFirstChild("Far") then
			gui = d
		end
	end
	assert(gui, "немає значка")
	local now = gui.Parent:FindFirstChild("Now")
	for level, expect in { "одразу", "застрягли", "ніколи" } do
		local m = Match.new(function() end, level)
		m:add(p)
		if m.calm then
			run(2)
			assert(gui.Visible, "значок має вести від фургона до лікарні")
			-- на телефоні значок не лягає на кнопки «БІГ» і «ПРИСІСТИ»: вони на висоті 0.6, заввишки 0.15
			local hud, cam = client.require(Mock.clientTree:FindFirstChild("Hud")), ws.CurrentCamera
			local old = cam.WorldToViewportPoint
			rawset(cam, "WorldToViewportPoint", function()
				return V3.new(20, 5000, 10), true
			end)
			hud.phone = true
			run(0.3)
			assert(gui.Position.Y.Scale + 0.07 < 0.525, `значок на кнопках телефона: {gui.Position.Y.Scale}`)
			hud.phone = false
			rawset(cam, "WorldToViewportPoint", old)
			arrived(m)
			assert(gui.Visible or level == 3, "під час зйомки значок має вести до кадру")
		end
		run(520, function()
			return not m.calm
		end)
		assert(not m.calm, "ніч не настала")
		m.records[p].safeUntil = math.huge
		m.records[p].lives = 999
		m.mapFound = true
		ws:SetAttribute("MapFound", true)
		m.team.fuses = 1 -- точна мета: до генератора
		local function step()
			m.steps += 1
			m:pushState()
		end
		step()
		ws.CurrentCamera.CFrame = Mock.CFrame.new(m.nav.toWorld(2, 2) + Mock.CFrame.new(0, 5, 0).Position)
		run(3)
		assert(now.Visible == (level < 3), "рядок «куди зараз»")
		assert(gui.Visible == (level == 1), expect .. ": одразу після кроку")
		run(80)
		assert(gui.Visible == (level == 1), expect .. ": ще рано")
		run(12)
		assert(gui.Visible == (level < 3), expect .. ": застрягли")
		step()
		run(1)
		assert(gui.Visible == (level == 1), expect .. ": знову просунулись")
		m:destroy()
		p:SetAttribute("InMatch", nil)
		run(2)
	end
elseif what == "work" then
	-- на важчому рівні роботи більше за будь-якої команди
	for party = 1, Config.MaxParty do
		local was
		for level = 1, 3 do
			local plan = Config.work(level, party)
			assert(plan.Valves <= 5 and plan.Tags <= 12, "роботи більше, ніж місця в лікарні")
			local sum = plan.Fuses + plan.Valves + plan.Tags + #Config.Difficulty[level].Break * Config.BreakFuses[party]
			assert(not was or sum > was, `рівень {level}, гравців {party}: роботи не більше, ніж на легшому`)
			was = sum
		end
	end
	Config.Show = false
	local p = Mock.addPlayer("A")
	for level = 1, 2 do
		p:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, level, 1)
		m.spawnMonster = function() end
		m:add(p)
		run(1)
		local rec, map = m.records[p], m.map
		local gen = map.generator.panel
		local function press(handle)
			p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(handle.Position + V3.new(0, 0, 3))
			handle:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(p)
		end
		local function hidden()
			local n = 0
			for _, g in m:goals() do
				if g.kind ~= "safe" and not g.main then
					n += 1
				end
			end
			return n
		end
		-- мапа: на «ЛЕГКО» кімнати видно одразу, на «СТРАШНО» — лише коли команда застрягла
		m.mapFound = true
		assert((hidden() > 0) == (level == 1), "кімнати на мапі: не ті правила")
		run(m.diff.Stuck and m.diff.Stuck + 2 or 1)
		assert(hidden() > 0, "команда застрягла, а мапа мовчить")
		local function light()
			m.team.fuses = m.plan.Fuses - m.team.inserted
			table.clear(m.lost)
			press(gen)
			assert(m.warm, "генератор не розганяється")
			m.warm = 0.1
			run(0.5)
			assert(m.power, "струму немає")
		end
		light()
		assert(m.chapter == 2)
		m.team.red, m.team.blue, m.team.valves = true, true, m.plan.Valves
		m:openDoor("Red")
		m:openDoor("Blue")
		m:startChapter(4)
		table.clear(m.lost)
		m.team.digits = { string.sub(m.code, 1, 1), string.sub(m.code, 2, 2), string.sub(m.code, 3, 3) }
		m.team.tags = m.plan.Tags
		press(map.board.wood)
		assert(m.chapter == 5)
		if level == 2 then
			-- останній розділ на «СТРАШНО»: генератор зламано, сейф без струму
			assert(not m.power and Mock.service("Workspace"):GetAttribute("Power") == false, "генератор не зламався")
			assert(#m.lost > 0 and m.lost[1].kind == "fuse", "нових запобіжників ніде немає")
			p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(map.safe.pad.Position)
			m:tryCode(p, m.code)
			assert(not m.safeOpen, "сейф відкрився без струму")
			light()
			assert(m.chapter == 5, "після ремонту розділ змінився")
		end
		assert(m.power)
		p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(map.safe.pad.Position)
		m:tryCode(p, m.code)
		assert(m.safeOpen, "сейф не відкрився")
		assert(rec.alive)
		m.running = false
		m:destroy()
	end
elseif what == "steps" then
	-- власні кроки: стандартний «пластиковий» звук мовчить, свій — у ритмі швидкості й лише коли людина справді йде
	local a, b = Mock.addPlayer("Anna"), Mock.addPlayer("Bob")
	local running = {}
	for _, p in { a, b } do
		local s = Mock.new("Sound")
		s.Name, s.Volume = "Running", 0.65
		s.Parent = p.Character.HumanoidRootPart
		running[p] = s
	end
	Mock.localPlayer = a
	Mock.service("Players").LocalPlayer = a
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(18) -- вступний проліт камери
	Mock.service("Workspace").CurrentCamera.CFrame = a.Character.HumanoidRootPart.CFrame
	run(0.1)
	assert(running[a].Volume == 0 and running[b].Volume == 0, "стандартні кроки ще звучать")
	local played = {}
	Mock.onPlay = function(s)
		if string.match(s.Name, "^Foot") then
			table.insert(played, { volume = s.Volume, name = s.Name, who = s })
		end
	end
	local loud = {}
	for name, case in { crouch = { 5.5, 4, 7 }, walk = { 10, 9, 13 }, run = { 17.5, 13, 18 }, still = { 0, 0, 0 } } do
		table.clear(played)
		local root = a.Character.HumanoidRootPart
		run(5, function()
			root.AssemblyLinearVelocity = V3.new(case[1], 0, 0)
		end)
		assert(#played >= case[2] and #played <= case[3], `{name}: кроків за 5 с {#played}`)
		loud[name] = 0 -- записи різної гучності, тож порівнюємо середню
		for i, q in played do
			loud[name] += q.volume / #played
		end
		for i = 2, #played do
			assert(played[i].name ~= played[i - 1].name, "дві однакові стопи поспіль: звучить як машина")
		end
		root.AssemblyLinearVelocity = V3.zero
		run(0.5)
	end
	assert(loud.crouch < loud.walk * 0.6 and loud.walk < loud.run, "гучність не залежить від того, як ідеш")
	-- друга людина теж чутна, а той, хто сидить на гойдалці, — ні
	table.clear(played)
	run(3, function()
		b.Character.HumanoidRootPart.AssemblyLinearVelocity = V3.new(10, 0, 0)
	end)
	assert(#played >= 4, "кроків товариша не чути")
	table.clear(played)
	run(3, function()
		b.Character.Humanoid.Sit = true
	end)
	assert(#played == 0, "кроки, коли сидиш")
elseif what == "lobby" then
	-- лобі: вхід відкритий, ліс не кінчається, ліфт зачиняє двері й везе, а якщо гра не почалась — відчиняє їх знову
	local a = Mock.addPlayer("Anna")
	Mock.localPlayer = a
	Mock.service("Players").LocalPlayer = a
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(20) -- і вступний проліт
	local ws = Mock.service("Workspace")
	local lobby = ws.Lobby
	local O, root = MapData.LOBBY, a.Character.HumanoidRootPart
	-- на шляху від спавна до кожного ліфта немає стін
	local function solidAt(p)
		for _, q in lobby:GetDescendants() do
			if q.Size and q.CFrame and q.CanCollide ~= false and not q:IsA("GuiObject") then
				local rel = q.CFrame:PointToObjectSpace(p)
				if math.abs(rel.X) < q.Size.X / 2 and math.abs(rel.Y) < q.Size.Y / 2 and math.abs(rel.Z) < q.Size.Z / 2 then
					return q
				end
			end
		end
		return nil
	end
	for i, lift in MapData.LIFTS do
		local way = { V3.new(0, 5, 58), V3.new(0, 5, -46), V3.new(0, 7.5, -62), V3.new(0, 7.5, -76), V3.new(lift.X, 7.5, -108), V3.new(lift.X, 7.5, lift.Z) }
		for k = 1, #way - 1 do
			for s = 0, 40 do
				local p = O + way[k]:Lerp(way[k + 1], s / 40)
				local hit = solidAt(p)
				assert(not hit, `дорогу до ліфта {i} перегородив {hit and hit.Name} біля {p - O}`)
			end
		end
	end
	for s = 0, 60 do -- і крізь ворота в ліс
		local hit = solidAt(O + V3.new(0, 5, 58 + s * 3))
		assert(not hit, `дорогу в ліс перегородив {hit and hit.Name}`)
	end
	-- ліс: хто дійшов до кінця, непомітно повертається на одну плитку
	root.CFrame = Mock.CFrame.new(O + V3.new(3, 3, MapData.WRAP + 1))
	run(0.2)
	assert(math.abs(root.Position.Z - (O.Z + MapData.WRAP + 1 - MapData.TILE)) < 0.1 and root.Position.X - O.X == 3, "ліс скінчився")
	-- гравця вже перенесло в лікарню, а позначка InMatch ще летить (у Studio так і буває): дорога не сміє його чіпати
	local START = server.require(Mock.serverTree:FindFirstChild("MapBuilder")).center(MapData.Start, 3)
	root.CFrame = Mock.CFrame.new(START)
	run(0.3)
	assert((root.Position - START).Magnitude < 1, `дорога витягла гравця з лікарні на {root.Position}`)
	-- ліфт: гра не почалась, бо хтось уже грає
	Mock.failTeleport = true
	Match.current = { stub = true }
	onPad(a, 0)
	run(1)
	local shutLeaf = lobby.Lift2.LiftDoor
	local open = shutLeaf.CFrame.X
	run(20.5)
	assert(a:GetAttribute("Ride") == 2, "ліфт не поїхав")
	run(1.5)
	assert(math.abs(shutLeaf.CFrame.X - open) > 4, "двері ліфта не зачинились")
	run(4)
	assert(a:GetAttribute("Ride") == nil and math.abs(shutLeaf.CFrame.X - open) < 0.1, "двері не відчинились після невдачі")
	Match.current = nil
	-- а тепер вдалося
	run(26, function()
		return Match.current ~= nil
	end)
	assert(Match.current, "матч не почався")
	run(1)
	assert(a:GetAttribute("InMatch") and a:GetAttribute("Ride") == nil)
	-- хто під час гри опинився в лісі лобі, той повертається в лікарню
	root.CFrame = Mock.CFrame.new(O + V3.new(0, 3, MapData.WRAP + 90))
	run(0.5)
	assert(root.Position.Z > 0, `лишився в лісі: {root.Position}`)
elseif what == "host" then
	-- складність вибирає і гру починає лише той, хто зайшов у ліфт першим; вийшов — ведучим стає наступний
	local a, b, c = Mock.addPlayer("Anna"), Mock.addPlayer("Bob"), Mock.addPlayer("Cara")
	local remotes = Mock.service("ReplicatedStorage"):FindFirstChild("Remotes")
	local function fire(p, name, ...)
		Mock.localPlayer = p
		remotes:FindFirstChild(name):FireServer(...)
		run(0.6)
	end
	run(1)
	onPad(b, 0) -- Боб заходить першим, хоч у списку гравців він другий
	run(1)
	onPad(a, 2)
	onPad(c, -2)
	run(1)
	for _, p in { a, b, c } do
		assert(p:GetAttribute("PadHost") == b.UserId, "ведучий не той, хто зайшов першим")
	end
	fire(a, "SetDifficulty", 3)
	assert(a:GetAttribute("PadDiff") == Config.DefaultDifficulty, "складність змінив не перший")
	fire(b, "SetDifficulty", 3)
	for _, p in { a, b, c } do
		assert(p:GetAttribute("PadDiff") == 3, "вибір першого не діє для всіх")
	end
	run(1.5)
	fire(c, "StartNow")
	run(5)
	assert(not Match.current and not a:GetAttribute("Ride"), "гру почав не перший")
	-- перший вийшов: вибирає наступний, хто стояв довше
	b.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(MapData.LOBBY + V3.new(0, 6, -90))
	run(1)
	assert(b:GetAttribute("Pad") == nil and b:GetAttribute("PadHost") == nil, "Боб вийшов, а гра думає, що він у ліфті")
	local host = a:GetAttribute("PadHost")
	assert(host == a.UserId and c:GetAttribute("PadHost") == host, "ніхто не став ведучим замість першого")
	onPad(b, 0) -- повернувся, але тепер він останній
	run(1)
	assert(b:GetAttribute("PadHost") == a.UserId, "хто вийшов і повернувся, знову став першим")
	run(1.5)
	fire(a, "SetDifficulty", 1)
	fire(a, "StartNow")
	run(8, function()
		return Match.current ~= nil
	end)
	assert(Match.current, "гра не почалась")
	assert(Match.current.level == 1, `гра почалась не з тією складністю: {Match.current.level}`)
elseif what == "retry" then
	-- справжній сервер: сховище мовчить саме під час втечі, а перемога однаково зберігається, коли гравець виходить
	local Stats = server.require(Mock.serverTree:FindFirstChild("Stats"))
	local a = Mock.addPlayer("Anna")
	run(1)
	Mock.failStore = true
	Stats.win(a, 2)
	run(20)
	assert(a:GetAttribute("Points") == 3 and not Mock.stores.Players.u1, "немає чого перевіряти")
	Mock.removePlayer(a)
	run(1)
	Mock.failStore = false -- запрацювало, поки повторюємо
	run(20)
	assert(Mock.stores.Players.u1.wins[2] == 1 and Mock.stores.Points["1"] == 3, "перемога згоріла")
	-- дві перемоги поспіль не губляться й не подвоюються
	local b = Mock.addPlayer("Bob")
	run(1)
	Stats.win(b, 1)
	Stats.win(b, 3)
	Mock.removePlayer(b)
	run(5)
	local w = Mock.stores.Players["u" .. b.UserId].wins
	assert(w[1] == 1 and w[3] == 1, `рахунок: {w[1]} {w[2]} {w[3]}`)
	Mock.warnings = {}
elseif what == "stats" then
	-- статуси, бали, таблиця й налаштування зберігаються; збій сховища нічого не псує
	local rows = Mock.service("Workspace").Lobby.TopBoard.Top
	local function saved(p)
		return Mock.stores.Players_Studio["u" .. p.UserId]
	end
	local function escape(p, level)
		p:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, level)
		m:add(p)
		run(1)
		assert(not p.Character.Head:FindFirstChild("StatusTag"), "напис над головою в лікарні")
		m.exitOpen = true
		p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(m.nav.toWorld(12, 34))
		run(1)
		assert(not m.running, "не втік")
		m:destroy()
		p:SetAttribute("InMatch", nil)
		run(1)
	end
	local a = Mock.addPlayer("Anna")
	run(1)
	assert(a:GetAttribute("Status") == 1 and a:GetAttribute("Points") == 0)
	assert(a.Character.Head.StatusTag.Status.Text == "Новачок" and rows.Empty.Visible, "новачок")
	escape(a, 1)
	assert(a:GetAttribute("Status") == 2 and a:GetAttribute("Points") == 1 and a:GetAttribute("NewStatus") == 2, "ЛЕГКО")
	escape(a, 3)
	assert(a:GetAttribute("Status") == 4 and a:GetAttribute("Points") == 11)
	escape(a, 2)
	assert(a:GetAttribute("Status") == 4 and a:GetAttribute("NewStatus") == nil and a:GetAttribute("Points") == 14, "статус зменшився")
	assert(a.Character.Head.StatusTag.Status.Text == "Легенда палати 13")
	local s = saved(a)
	assert(s.wins[1] == 1 and s.wins[2] == 1 and s.wins[3] == 1 and Mock.stores.Points_Studio["1"] == 14, "не збереглося")
	-- налаштування: лише перевірені поля
	local remote = rs:FindFirstChild("Remotes"):FindFirstChild("SaveSettings")
	remote.OnServerEvent:Fire(a, "сміття")
	remote.OnServerEvent:Fire(a, { sound = 0 / 0, music = 99, soft = 1, right = { Run = true, Hack = true }, wins = { 99 } })
	Mock.removePlayer(a)
	run(1)
	s = saved(a)
	assert(s.settings.sound == 10 and s.settings.music == 10 and s.settings.soft == false and s.settings.right.Run and s.settings.right.Hack == nil and s.wins[1] == 1, "налаштування")
	-- повернувся: усе на місці, налаштування приїхали на екран
	Mock.service("UserInputService").PreferredInput = require("@lune/roblox").Enum.PreferredInput.Touch
	local got
	Mock.clientLog = function(_, name, data)
		got = if name == "Saved" then data else got
	end
	local back = Mock.addPlayer("Anna")
	run(1)
	assert(back.UserId == a.UserId and back:GetAttribute("Status") == 4 and back:GetAttribute("Points") == 14, "після повернення загубилось")
	assert(got and got.right.Run, "налаштування не повернулись")
	run(62)
	assert(not rows.Empty.Visible and rows.Row1.Visible and rows.Row1.Points.Text == "14" and not rows.Row2.Visible, "таблиця порожня")
	assert(#Mock.closers == 1, "немає збереження перед вимкненням сервера")
	local lost = Mock.addPlayer("Bob")
	run(1)
	remote.OnServerEvent:Fire(lost, { sound = 3, music = 4 })
	Mock.task.spawn(Mock.closers[1])
	run(1)
	assert(saved(lost).settings.sound == 3, "сервер вимкнувся без збереження")
	-- сховище не відповідає: гра йде, старе не затерте
	Mock.failStore = true
	local c = Mock.addPlayer("Carl")
	run(1)
	escape(c, 2)
	assert(c:GetAttribute("Status") == 3 and saved(back).wins[3] == 1, "збій сховища зламав гру")
elseif what == "arrive" then
	-- приїзд: фургон, дорога, двері лікарні; потім темрява, і двору більше немає
	local a, b = Mock.addPlayer("Anna"), Mock.addPlayer("Bohdan")
	Mock.localPlayer = a
	Mock.service("Players").LocalPlayer = a
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(1)
	local ws = Mock.service("Workspace")
	local Arrive = server.require(Mock.serverTree:FindFirstChild("Arrive"))
	local function rootOf(p)
		return p.Character.HumanoidRootPart
	end
	local function begin(quick)
		a:SetAttribute("InMatch", nil)
		b:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, 2, 2, quick)
		m:add(a)
		m:add(b)
		run(1)
		return m
	end
	-- що заважає пройти від точки до точки (на рівні грудей): відрізок проти кожної твердої коробки
	local function blocked(m, from, to)
		for _, q in m.folder:GetDescendants() do
			if q.Size and q.CFrame and q.CanCollide ~= false and not q:IsA("GuiObject") then
				local p0, p1 = q.CFrame:PointToObjectSpace(from), q.CFrame:PointToObjectSpace(to)
				local t0, t1 = 0, 1
				for _, axis in { "X", "Y", "Z" } do
					local a0, d, half = p0[axis], p1[axis] - p0[axis], q.Size[axis] / 2
					if math.abs(d) < 1e-6 then
						if math.abs(a0) > half then
							t0, t1 = 1, 0
						end
					else
						local u, v = (-half - a0) / d, (half - a0) / d
						t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
					end
				end
				if t0 <= t1 then
					return q, from:Lerp(to, t0)
				end
			end
		end
		return nil
	end
	-- дерева й земля подвір'я не мають залазити в кімнати: під час зйомки можна ходити обома поверхами
	local Forest = server.require(Mock.serverTree:FindFirstChild("Forest"))
	local place, soil, plants, earth = Forest.place, Forest.soil, {}, {}
	Forest.place = function(folder, name, cf, ...)
		table.insert(plants, { name, cf.Position })
		return place(folder, name, cf, ...)
	end
	Forest.soil = function(x0, z0, nx, nz, look)
		for i = 1, nx do
			for k = 1, nz do
				local x, z = x0 + i * 4 - 2, z0 + k * 4 - 2
				if look(x, z) then
					table.insert(earth, { "Земля", V3.new(x, 0, z) })
				end
			end
		end
		return soil(x0, z0, nx, nz, look)
	end
	local function indoors(p)
		return p.X > 0 and p.X < MapData.W * 6 and (p.Z > 0 and p.Z < MapData.FLOOR_H * 6 or p.Z > MapData.FLOOR_ROWS * 6 + 2 and p.Z < MapData.H * 6)
	end
	local function free(m, name, from, to)
		local q, p = blocked(m, from, to)
		assert(not q, `{name}: дорогу перегородив {q and q.Name} біля {p}`)
	end

	local m = begin()
	local trip = m.trip
	assert(trip and m.arriving and m.calm and ws:GetAttribute("Arrive") and ws:GetAttribute("Outside"), "приїзд не почався")
	assert(#plants > 80 and #earth > 2000, "ліс не виріс")
	for _, list in { plants, earth } do
		for _, p in list do
			assert(not indoors(p[2]), `{p[1]} стоїть у кімнаті лікарні: {p[2]}`)
		end
	end
	Forest.place, Forest.soil = place, soil
	local van = trip.van.base
	for _, p in { a, b } do
		local rel = van:PointToObjectSpace(rootOf(p).Position)
		assert(math.abs(rel.X) < 3.4 and math.abs(rel.Z) < 5.6, `{p.Name} не у фургоні: {rel}`)
		assert(not blocked(m, rootOf(p).Position, rootOf(p).Position + V3.new(0, 1, 0)), "гравець застряг у фургоні")
	end
	assert((rootOf(a).Position - rootOf(b).Position).Magnitude > 2, "гравці стоять один в одному")
	for _, l in m.map.lamps do
		assert(not l:GetAttribute("On"), "у лікарні світиться ще до приїзду")
	end
	assert(m.map.moon.CanCollide == false, "місяць загороджує вхід")
	-- на телефоні гравець одразу дивиться на ручку: кнопка «Вийти» посеред екрана, а не під «ПРИСІСТИ»
	local phone, eyes = client.require(Mock.clientTree:FindFirstChild("Hud")), ws.CurrentCamera
	eyes.CFrame = Mock.CFrame.new(rootOf(a).Position + V3.new(0, 1.5, 0))
	phone.phone = true
	client.require(Mock.clientTree:FindFirstChild("Arrive")).face()
	phone.phone = false
	local to = (trip.van.handle.Position - eyes.CFrame.Position) * V3.new(1, 0, 1)
	assert((eyes.CFrame.LookVector * V3.new(1, 0, 1)).Unit:Dot(to.Unit) > 0.998, "на телефоні ручка не посередині")
	local seat, step = (van * Mock.CFrame.new(1.9, 5, 1)).Position, (van * Mock.CFrame.new(9, 4, 1)).Position
	assert(blocked(m, seat, step), "двері фургона відчинені одразу")
	local ROAD = V3.new(-60, 4, 243)
	local porch, hall = V3.new(73, 4, 210), MapBuilderCenter(MapData.Start) + V3.new(1, 0, 0) -- трохи збоку від щілини між стулками
	assert(blocked(m, porch, hall), "лікарня відчинена одразу")
	-- виходимо
	trip.out.Triggered:Fire(a)
	run(2)
	assert(trip.isOut and m.arriving)
	free(m, "вихід із фургона", seat, step)
	free(m, "дорога", step, ROAD)
	free(m, "ворота", ROAD, V3.new(-10, 4, 243))
	free(m, "подвір'я", V3.new(-10, 4, 243), V3.new(72, 4, 240))
	free(m, "ґанок", V3.new(72, 4, 240), porch)
	assert(blocked(m, porch, hall), "лікарня відчинилась сама")
	-- здалеку двері не відчинити
	rootOf(a).CFrame = Mock.CFrame.new(ROAD)
	trip.enter.Triggered:Fire(a)
	run(1)
	assert(m.arriving, "двері відчинились здалеку")
	rootOf(a).CFrame = Mock.CFrame.new(porch)
	trip.enter.Triggered:Fire(a)
	run(1)
	assert(not m.arriving and m.calm and ws:GetAttribute("Arrive"), "світло ввімкнулось раніше за двері")
	free(m, "вхід", porch, hall)
	-- поки темно, у кінці коридору хтось стоїть; ввімкнулось світло — нікого
	local FAR = client.require(Mock.clientTree:FindFirstChild("Arrive")).FAR
	local function figure()
		for _, c in ws:GetChildren() do
			local p = c.Name == "Creature" and c:FindFirstChildOfClass("Part")
			if p and (p.Position - FAR).Magnitude < 9 then
				return true
			end
		end
		return false
	end
	assert(figure(), "у темряві нікого")
	free(m, "до постаті", V3.new(FAR.X, 5, 203), FAR + V3.new(0, 5, 0))
	run(9)
	assert(not figure(), "постать лишилась при світлі")
	assert(not ws:GetAttribute("Arrive"), "режисер не подав струм")
	for _, l in m.map.lamps do
		assert(l:GetAttribute("On"), "лампа не горить")
	end
	-- друг лишився в лісі, а настала ніч: він теж у лікарні, а двору немає
	rootOf(a).CFrame = Mock.CFrame.new(hall)
	rootOf(b).CFrame = Mock.CFrame.new(ROAD)
	run(1)
	assert(rootOf(b).Position.X < 0, "друга затягло в лікарню зарано")
	m.nightIn = 0
	run(2)
	assert(not m.calm and not m.trip and not ws:GetAttribute("Outside") and not m.folder:FindFirstChild("Outside"), "двір лишився після темряви")
	assert(rootOf(b).Position.X > 0 and rootOf(b).Position.Z < 204, `друг лишився надворі: {rootOf(b).Position}`)
	assert(m.map.moon.CanCollide and m.map.moon.Transparency == 0 and m.map.doors.Exit.slab.Position.Y < 5, "вихід не зачинився")
	m:destroy()
	run(1)
	-- ніхто не виходить із фургона: двері відчиняються самі, і всі вже всередині
	Config.ArriveTime = 10
	m = begin()
	run(12)
	assert(not m.arriving and m.calm, "чекаємо вічно")
	for _, p in { a, b } do
		assert(rootOf(p).Position.X > 0 and rootOf(p).Position.Z < 204, `{p.Name} досі у фургоні`)
	end
	m:destroy()
	run(1)
	-- гра урвалась посеред дороги: слідів немає
	m = begin()
	m:destroy()
	run(1)
	for _, name in { "Arrive", "Outside", "Calm" } do
		assert(ws:GetAttribute(name) == nil, name .. " лишився")
	end
	-- «ще раз»: без приїзду, одразу в приймальні
	m = begin(true)
	assert(not m.trip and not m.arriving and m.map.moon.CanCollide ~= false and rootOf(a).Position.X > 0 and rootOf(a).Position.Z < 204, "«ще раз» не мало починатися в лісі")
elseif what == "show" then
	-- ефір: світло й тиша, кадри, люк останнім, темрява; Віра виходить лише після генератора
	local p = Mock.addPlayer("A")
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	local ws, cam = Mock.service("Workspace"), Mock.service("Workspace").CurrentCamera
	for _, quick in { false, true } do
		p:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, 2, 1, quick)
		m:add(p)
		run(30)
		arrived(m)
		local rec, root = m.records[p], p.Character.HumanoidRootPart
		assert(m.calm and ws:GetAttribute("Calm") and #m.lost == 0, "ефір не почався")
		for _, l in m.map.lamps do
			assert(l:GetAttribute("On"), "лампа не горить")
		end
		local gate = m.map.doors.Exit.slab.Position.Y
		assert(gate > 12, "брама зачинена під час ефіру")
		local last = m.shots[#m.shots]
		local function film(s, sec)
			root.CFrame = Mock.CFrame.lookAt(s.pos + V3.new(0, 0, 8), s.pos)
			cam.CFrame = root.CFrame
			run(sec)
		end
		m:toggleLight(p)
		assert(rec.film and not Mock.service("Lighting").NightVision.Enabled, "при світлі нічна зйомка зайва")
		if not quick then
			film(last, 6)
			assert(not last.done, "люк знято раніше за інші кадри")
			root.CFrame = Mock.CFrame.lookAt(m.shots[1].pos + V3.new(0, 0, 8), m.shots[1].pos + V3.new(0, 0, 20))
			run(6)
			assert(not m.shots[1].done, "знято спиною")
			film(m.shots[1], 2)
			assert(p:GetAttribute("Shot") and p.PlayerGui.Hud.Match.Film.Bar.Visible, "немає смужки зйомки")
			for i = 1, 3 do
				film(m.shots[i], 10)
				assert(m.shots[i].done, `кадр {i} не знято`)
			end
		end
		assert(m.calm and not m.monster and rec.battery == 100)
		film(last, 5)
		assert(last.done, "люк не знято")
		run(9)
		assert(not m.calm and not ws:GetAttribute("Calm") and #m.lost == m.plan.Fuses, "темрява не настала")
		assert(m.map.doors.Exit.slab.Position.Y < 5, "брама не впала")
		assert(Mock.service("Lighting").NightVision.Enabled, "камера не перейшла на нічну зйомку")
		run(60)
		assert(not m.monster, "вона вийшла до генератора")
		m:powerOn()
		run(m.diff.Release - 2)
		assert(not m.monster, "вона вийшла зарано")
		run(4)
		assert(m.monster and not m.folder:FindFirstChild("LockLamp", true), "підвал не відчинився")
		m:destroy()
		run(1)
		assert(ws:GetAttribute("Shots") == nil)
	end
	-- нічого не робимо: світло гасне саме, а згодом вона виб'є люк
	Config.ShowTime = 20
	local m = Match.new(function() end, 3)
	p:SetAttribute("InMatch", nil)
	m:add(p)
	arrived(m)
	run(22)
	assert(not m.calm)
	m.records[p].safeUntil = math.huge
	run(m.diff.Delay + 2)
	assert(m.monster, "без генератора вона не виходить ніколи")
elseif what == "thirteen" then
	-- ТРИНАДЦЯТИЙ: лише «СТРАШНО» й «КОШМАР», коли газ перекрито і є струм. Проганяє його камера, а не шафа
	Config.Show = false
	local lookAt, new = Mock.CFrame.lookAt, Mock.CFrame.new
	local a, b = Mock.addPlayer("Anna"), Mock.addPlayer("Bob")
	local heard = {}
	Mock.clientLog = function(_, name, ...)
		table.insert(heard, { name, ... })
	end
	local function count(name, first)
		local n = 0
		for _, h in heard do
			n += if h[1] == name and (first == nil or h[2] == first) then 1 else 0
		end
		return n
	end
	local function game(level, ...)
		for _, p in { a, b } do
			p:SetAttribute("InMatch", nil)
		end
		table.clear(heard)
		local m = Match.new(function() end, level, select("#", ...))
		m.spawnMonster = function() end -- Віри немає, доки сценарій її не покличе
		for _, p in { ... } do
			m:add(p)
		end
		run(6)
		return m
	end
	local function wake(m) -- газ перекрито, струм є
		m:openDoor("Red")
		m.team.valves = m.plan.Valves
		m:setPower(true)
	end
	local function stand(p, x, y, floor)
		p.Character.HumanoidRootPart.CFrame = new(MapBuilderCenter({ x = x, y = y, w = 1, h = 1 }) - V3.new(0, 1, 0))
	end
	local function him(m)
		return m.thirteen and m.thirteen.prey and m.thirteen
	end
	local function gap(m, p)
		return ((p.Character.HumanoidRootPart.Position - m.thirteen.pos) * V3.new(1, 0, 1)).Magnitude
	end
	local function face(m, p) -- обернутися до нього
		local pos = p.Character.HumanoidRootPart.Position
		local to = (m.thirteen.pos - pos) * V3.new(1, 0, 1)
		if to.Magnitude > 0.1 then
			p.Character.HumanoidRootPart.CFrame = lookAt(pos, pos + to)
		end
	end
	local function camera(m, p, item)
		m:setLight(m.records[p], false)
		m.records[p].hand = item or "camera"
		m:setLight(m.records[p], true)
	end
	local function tags()
		return Mock.service("CollectionService"):GetTagged("Thirteen")
	end
	local function close(m)
		m:destroy()
		run(1)
		assert(#tags() == 0, "після матчу лишився Тринадцятий")
		assert(a:GetAttribute("Shot") == nil, "смужка зйомки лишилась")
	end

	-- 1. на «ЛЕГКО» його немає
	local m = game(1, a)
	wake(m)
	m.records[a].safeUntil = 0
	run(160)
	assert(m.thirteen == nil, "прийшов на «ЛЕГКО»")
	close(m)

	-- 2. спить, доки йде газ або немає струму; потім приходить здалеку, тим самим поверхом
	m = game(2, a)
	local T = m.diff.Thirteen
	local rec = m.records[a]
	stand(a, 9, 8)
	m:setPower(true)
	run(T.First + 10)
	assert(not him(m), "прокинувся, поки йде газ")
	m:setPower(false)
	m.team.valves = m.plan.Valves
	run(T.First + 10)
	assert(not him(m), "прокинувся без струму")
	wake(m)
	run(T.First - 3)
	assert(not him(m), "прийшов зарано")
	assert(run(12, function()
		return him(m)
	end), "так і не прийшов")
	assert(gap(m, a) > 30 and gap(m, a) < 75, `з'явився не там: {gap(m, a)}`)
	assert(count("Radio", "РАЦІЯ") >= 1, "ніхто не попередив про нього")
	assert(#tags() == 1 and tags()[1]:GetAttribute("State") == "come")
	-- 3. ліхтарик його не бере. Доходить і торкається: перший раз лише лякає, але батарейка майже сіла
	camera(m, a, "light")
	assert(run(40, function()
		if him(m) then
			face(m, a)
		end
		return rec.busy
	end), "не дійшов до того, хто стоїть на місці")
	assert(count("Caught") == 1 and heard[#heard] ~= nil and rec.lives == m.diff.Lives, "перший дотик забрав життя")
	assert(not him(m), "стоїть поруч після дотику")
	run(6)
	assert(not rec.busy and rec.battery <= 20 and rec.battery > 0, "батарейка після дотику")
	local cx, cy = m.nav.toCell(a.Character.HumanoidRootPart.Position)
	assert(m.nav.roomAt(cx, cy).id == "Склад", "прокинувся не біля підвалу")
	-- 4. камера проганяє: смужка росте, він зникає, і нікого не торкнувся
	rec.battery = 100
	stand(a, 9, 8)
	assert(run(T.Every[2] + 20, function()
		return him(m)
	end), "не прийшов удруге")
	assert(count("Radio", "РАЦІЯ") == 1, "попередження по рації має бути одне на всю гру")
	camera(m, a)
	local bar, from = 0, nil
	assert(run(45, function()
		if him(m) then
			face(m, a)
		end
		local shot = a:GetAttribute("Shot")
		if shot and not from then
			from = m.clock
		end
		bar = math.max(bar, shot or 0)
		return not him(m)
	end), "камера його не прогнала")
	assert(not rec.busy and rec.lives == m.diff.Lives, "торкнувся попри зйомку")
	assert(bar > 0.5 and a:GetAttribute("Shot") == nil, "смужка у видошукачі")
	assert(m.clock - from > T.Film * 0.8 and m.clock - from < T.Film * 2 + 1, `знімати довелося {m.clock - from} с`)
	assert(tags()[1]:GetAttribute("State") == "gone", "клієнт не дізнається, що його прогнали")
	-- 5. другий дотик забирає життя; шафа не рятує
	run(3)
	local c = m.map.closets[1]
	a.Character.HumanoidRootPart.CFrame = c.outside
	c.prompt.Triggered:Fire(a)
	assert(rec.closet, "не заліз у шафу")
	assert(run(T.Every[2] + 80, function()
		return rec.busy
	end), "шафа від нього врятувала")
	assert(rec.lives == m.diff.Lives - 1 and not rec.closet, "другий дотик не забрав життя")
	run(7)
	-- 6. просто піти теж можна: він повільніший і довго не ходить
	stand(a, 4, 8)
	local lives = rec.lives
	assert(run(T.Every[2] + 20, function()
		return him(m)
	end))
	local came = m.clock
	-- коридори старого крила замикаються в коло: ідемо в той бік, де його немає
	local ring, i = { { 4, 9 }, { 21, 9 }, { 22, 22 }, { 3, 22 } }, 2
	local function corner(k)
		return m.nav.toWorld(ring[k][1], ring[k][2])
	end
	local turn = 1
	if (corner(2) - m.thirteen.pos).Magnitude < (corner(4) - m.thirteen.pos).Magnitude then
		i, turn = 4, 3
	end
	assert(run(T.Stay + 12, function()
		if not him(m) then
			return true
		end
		local root = a.Character.HumanoidRootPart
		local to = (corner(i) - root.Position) * V3.new(1, 0, 1)
		if to.Magnitude < 2 then
			i = (i + turn - 1) % 4 + 1
		elseif gap(m, a) < 26 then
			root.CFrame += to.Unit * Config.WalkSpeed / 30
		end
		return rec.busy
	end), "не відстав")
	assert(not rec.busy and rec.lives == lives and m.clock - came <= T.Stay + 1, `догнав того, хто пішов геть: {rec.busy} {m.clock - came}`)
	-- 7. поруч із Вірою не ходить; вона підійшла — він зник
	local vira = { pos = V3.zero, state = "patrol", step = function() end }
	m.monster = vira
	stand(a, 9, 8)
	vira.pos = m.nav.toWorld(12, 8)
	assert(not run(T.Every[2] + 40, function()
		return him(m)
	end), "прийшов, хоча поруч Віра")
	vira.pos = m.nav.toWorld(44, 31)
	assert(run(20, function()
		return him(m)
	end), "Віра далеко, а він не йде")
	vira.pos = m.thirteen.pos + V3.new(8, 0, 0)
	run(0.5)
	assert(not him(m) and not rec.busy, "не злякався Віри")
	vira.pos = m.nav.toWorld(44, 31)
	-- 8. Віра зламала генератор — заснув посеред дороги; у фіналі теж не заважає
	assert(run(T.Every[2] + 20, function()
		return him(m)
	end))
	m:setPower(false)
	run(0.5)
	assert(not him(m), "не заснув у темряві")
	m:setPower(true)
	m.exitOpening = true
	assert(not run(T.Every[2] + 40, function()
		return him(m)
	end), "прийшов у фіналі")
	close(m)

	-- 9. двоє: іде до того, хто сам; друг може прогнати його своєю камерою. Манекени тим часом завмирають
	m = game(2, a, b)
	wake(m)
	m:openDoor("Blue")
	stand(a, 9, 8)
	stand(b, 9, 9)
	assert(run(T.First + 15, function()
		return him(m)
	end))
	assert(m.mannequins, "немає манекенів")
	local moved = false
	m.mannequins.step = function()
		moved = true
	end
	camera(m, b)
	assert(run(45, function()
		if him(m) then
			stand(b, 9, 9)
			face(m, b)
			assert(not moved, "манекени ходять разом із ним")
		end
		return not him(m)
	end), "друг не прогнав")
	assert(not m.records[a].busy and not m.records[b].busy)
	run(1)
	assert(moved, "манекени так і завмерли")
	close(m)

	-- 10. «КОШМАР»: перший же дотик забирає життя, а останній дотик — останнє
	m = game(3, a)
	wake(m)
	rec = m.records[a]
	for left = m.diff.Lives - 1, 0, -1 do
		stand(a, 9, 8)
		assert(run(m.diff.Thirteen.Every[2] + 60, function()
			return rec.busy
		end), "не дійшов на «КОШМАРІ»")
		assert(rec.lives == left, "дотик на «КОШМАРІ» не забрав життя")
		run(8)
	end
	assert(not rec.alive and not m.running, "гра не закінчилась")
	close(m)
elseif what == "film" then
	-- Тринадцятий на екрані: очима не видно, камера показує; стрілка веде до нього; кнопка світла сама дістає камеру
	Config.Show = false
	local ws, lookAt = Mock.service("Workspace"), Mock.CFrame.lookAt
	local cam = ws.CurrentCamera
	local p = Mock.addPlayer("A")
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	run(20) -- камера спершу пролітає над двором лобі
	local function mod(name)
		return client.require(Mock.clientTree:FindFirstChild(name))
	end
	local World, Controls, Hud = mod("World"), mod("Controls"), mod("Hud")
	local film = Hud.matchFrame():FindFirstChild("Film")
	local screen = p.PlayerGui
	local function says(label, str) -- екран уже мовою гравця
		return string.find(label.Text, client.require(rs.Shared.Lang).t(str), 1, true) ~= nil
	end
	local m = Match.new(function() end, 2, 1)
	m.spawnMonster = function() end
	m:add(p)
	local rec, root = m.records[p], p.Character.HumanoidRootPart
	local turned = 0 -- на скільки гравець відвернувся від нього
	local function stay() -- камера першої особи: дивиться туди ж, куди й гравець
		if m.thirteen and m.thirteen.prey and not rec.busy then
			local to = (m.thirteen.pos - root.Position) * V3.new(1, 0, 1)
			if to.Magnitude > 0.1 then
				root.CFrame = lookAt(root.Position, root.Position + to) * Mock.CFrame.Angles(0, turned, 0)
			end
		end
		if tostring(cam.CameraType):find("Custom") then
			cam.CFrame = root.CFrame * Mock.CFrame.new(0, 2, 0)
		end
		return false
	end
	local function body()
		return ws:FindFirstChild("Thirteen")
	end
	local function arrow()
		for _, l in film:GetChildren() do
			if l.Name == "Turn" and l.Visible then
				return l.Text
			end
		end
		return nil
	end
	run(32, stay) -- вступ історії
	local spot = MapBuilderCenter({ x = 9, y = 8, w = 1, h = 1 })
	root.CFrame = Mock.CFrame.new(spot - V3.new(0, 1, 0))
	m:setHand(p, "light")
	m:toggleLight(p)
	run(3, stay)
	assert(p:GetAttribute("Light") and World.visit == 0 and not body() and not Controls.hunted, "його ще немає, а екран уже інший")
	m:openDoor("Red")
	m.team.valves = m.plan.Valves
	m:setPower(true)
	assert(run(60, function()
		stay()
		return World.visit > 0.15
	end), "не чути, що він іде")
	run(0.8, stay)
	assert(not body(), "видно без камери")
	assert(screen.Snow.Enabled, "немає перешкод на екрані")
	assert(says(screen.Hud.Match.Hint, "Він поруч! Увімкни камеру й знімай його, поки не зникне") and screen.Hud.Match.Hint.Visible, "гра не каже, що робити")
	assert(ws:FindFirstChild("FilmSound").Film.Volume > 0.1, "не чути плівки")
	local wet, floors = 0, {}
	for _, d in ws:GetDescendants() do
		if d.Name == "RoomFloor" then
			table.insert(floors, d)
		end
	end
	for _, d in ws:GetDescendants() do
		if d.Name == "WetPrint" and d.Transparency < 1 then
			wet += 1
			for _, f in floors do
				local off = d.Position - f.Position
				if math.abs(off.X) < f.Size.X / 2 and math.abs(off.Z) < f.Size.Z / 2 then
					assert(d.Position.Y > f.Position.Y + f.Size.Y / 2, "слід сховався під підлогою")
				end
			end
		end
	end
	assert(wet > 0 and #floors > 10, "немає мокрих слідів")
	-- на телефоні кнопка світла стає камерою й блимає
	local lamp = screen.Hud.Match.Touch.Light
	local ink = lamp.BackgroundColor3
	assert(says(lamp, "КАМЕРА"), "кнопка не кличе взяти камеру")
	run(0.2, stay)
	assert(lamp.BackgroundColor3 ~= ink, "кнопка не блимає")
	-- кнопка світла: у руках одразу камера, і ось він
	turned = math.pi / 2 -- відвернулись ліворуч: він праворуч
	Controls.light()
	run(0.4, stay)
	assert(p:GetAttribute("Hand") == "camera" and p:GetAttribute("Film"), "кнопка не дістала камеру")
	assert(body() and film.Visible, "камера його не показує")
	assert(not screen.Hud.Match.Hint.Visible, "підказка лишилась, хоча камеру вже ввімкнено")
	assert(arrow() == "»", `стрілка: {arrow()}`)
	turned = -math.pi / 2
	run(0.3, stay)
	assert(arrow() == "«", `стрілка: {arrow()}`)
	turned = 0
	assert(run(12, function()
		stay()
		return film.Bar.Visible
	end), "він вийшов з-за рогу просто в кадр, а смужки немає")
	assert(arrow() == nil, "він у кадрі, а стрілка кудись веде")
	assert(run(10, function()
		stay()
		return not m.thirteen.prey
	end), "не прогнали")
	run(0.4, stay)
	assert(body(), "зник, не затуливши обличчя")
	run(3, stay)
	assert(not body() and World.visit == 0 and not Controls.hunted and not film.Bar.Visible, "після нього щось лишилось")
	assert(p:GetAttribute("Hand") == "light" and p:GetAttribute("Light"), "ліхтарик не повернувся")
	assert(says(lamp, "СВІТЛО"), "кнопка лишилась камерою")
	-- торкнувся: без крику, далі прокидаємось на краю люка
	local loud = false
	local Sfx = mod("Sfx")
	local scream = Sfx.scream
	Sfx.scream = function(...)
		loud = true
		return scream(...)
	end
	assert(run(200, function()
		stay()
		return rec.busy
	end), "не прийшов удруге")
	loud = false -- поки чекали, міг бути звичайний скрімер; тепер тиша
	local rested = 0
	run(3, function()
		rested += if body() then 1 else 0
		return stay()
	end)
	assert(rested > 20 and tostring(cam.CameraType):find("Scriptable"), "дотику не видно")
	run(3.2)
	assert(tostring(cam.CameraType):find("Custom") and screen.Hud.Enabled and not body(), "після дотику екран застряг")
	local hatch = m.nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y)
	local away = (hatch - cam.CFrame.Position) * V3.new(1, 0, 1)
	assert((root.Position - hatch).Magnitude < 14 and cam.CFrame.LookVector:Dot(away.Unit) > 0.5, "прокинувся не біля люка")
	assert(not loud, "крик: другий страх мав бути тихим")
	assert(says(screen.Hud.Message, "Цього разу він лише торкнувся. Наступного забере життя"), "не попередив, що далі забере життя")
	-- у шафі: камера стояла в щілині, а дотик однаково видно. І це вже коштує життя
	run(3)
	local lives, c = rec.lives, m.map.closets[1]
	root.CFrame = c.outside
	run(0.3)
	c.prompt.Triggered:Fire(p)
	run(0.5)
	assert(rec.closet and p:GetAttribute("Hidden"), "не заліз у шафу")
	m.thirteen.nextAt = m.thirteen.now
	assert(run(60, function()
		rec.battery = 100
		return rec.busy
	end), "не прийшов до шафи")
	run(1.4)
	local him = body()
	local head = him and him:GetChildren()[1]
	local seen = head and cam.CFrame:PointToObjectSpace(head.Position)
	assert(tostring(cam.CameraType):find("Scriptable") and seen and seen.Z < -0.5 and seen.Z > -6 and math.abs(seen.X) < 2, `у шафі дотику не видно: {seen}`)
	run(6)
	assert(rec.lives == lives - 1 and not rec.closet and tostring(cam.CameraType):find("Custom"), "другий дотик не забрав життя")
	-- прийшов до друга на іншому кінці лікарні: у нас усе по-старому
	local far = MapBuilderCenter({ x = 38, y = 26, w = 1, h = 1 }) - V3.new(0, 1, 0)
	local q = Mock.addPlayer("B")
	m:add(q)
	local function apart()
		root.CFrame = Mock.CFrame.new(spot - V3.new(0, 1, 0))
		q.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(far)
	end
	run(3, apart)
	m:setHand(p, "light")
	m.thirteen.nextAt = m.thirteen.now
	assert((far - spot).Magnitude > 100 and run(20, function()
		apart()
		return m.thirteen.prey == q
	end), "не пішов до друга")
	run(1, apart)
	assert(World.visit == 0 and not Controls.hunted and says(lamp, "СВІТЛО"), "друг далеко, а кнопка змінилась у нас")
	rec.battery = 100
	m:setHand(p, "camera")
	m:toggleLight(p)
	run(0.5, apart)
	assert(p:GetAttribute("Film") and arrow() == nil, "стрілка кличе до того, хто на іншому кінці")
	m.thirteen:leave("gone")
	run(0.2, apart)
	assert(not screen.Snow.Enabled, "його прогнали далеко, а сніг пішов у нас")
	m:destroy()
	run(2)
	assert(World.visit == 0 and ws:FindFirstChild("FilmSound").Film.Volume < 0.05 and not screen.Snow.Enabled)
elseif what == "turns" then
	-- вона ганяється за всіма по черзі, а на легших рівнях втомлюється й іде
	local a, b = Mock.addPlayer("A"), Mock.addPlayer("B")
	local hall = server.require(Mock.serverTree:FindFirstChild("MapBuilder")).center({ x = 38, y = 26, w = 1, h = 2 }, 3)
	for level = 1, 3 do
		local m = Match.new(function() end, level)
		m:add(a)
		m:add(b)
		m:spawnMonster()
		run(7)
		local mon = m.monster
		m.caught = function() end
		local left = 0
		local event = mon.hooks.event
		mon.hooks.event = function(name, pos)
			left += if name == "Leave" then 1 else 0
			event(name, pos)
		end
		-- обидва тікають однаково швидко: вона не дістає нікого
		local function chase(both, sec)
			local who = {}
			run(sec, function()
				mon.restUntil = 0
				mon.pos = hall
				mon.dir = V3.new(0, 0, 1)
				a.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(hall + V3.new(0, 0, 5.6))
				b.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(hall + (if both then V3.new(0, 0, 5.5) else V3.new(0, 0, 600)))
				if mon.state == "chase" then
					who[mon.target.Name] = (who[mon.target.Name] or 0) + 1
				end
			end)
			return who
		end
		local who = chase(true, 60)
		local x, y = who.A or 0, who.B or 0
		assert(x > 0 and y > 0 and math.max(x, y) < math.min(x, y) * 3, `рівень {level}: не по черзі {x} / {y}`)
		left = 0
		chase(false, 40)
		assert((left > 0) == (level < 3), `рівень {level}: пішла {left} разів`)
		m:destroy()
		run(1)
	end
elseif what == "buttons" then
	-- у шафі працює лише кнопка «Вийти»; вентиль видно, коли на нього дивишся, навіть якщо шафа ближче
	local p = Mock.addPlayer("A")
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	local cam = Mock.service("Workspace").CurrentCamera
	-- список завдань завжди нижче смуги Roblox (лого, меню, чат), інакше на телефоні не видно першого рядка
	local hud, bar = p.PlayerGui:FindFirstChild("Hud"), Mock.service("GuiService")
	local tasks = hud:FindFirstChild("Objectives", true)
	for _, screen in { { 381, 58 }, { 720, 58 }, { 1080, 58 }, { 340, 36 } } do
		bar.TopbarInset = { Min = V3.new(164, 0), Max = V3.new(750, screen[2]) }
		hud.AbsoluteSize = V3.new(screen[1] * 1.9, screen[1])
		run(0.2)
		local top = tasks.Position.Y.Scale * screen[1] + tasks.Position.Y.Offset
		assert(top >= screen[2] and top > 0.09 * screen[1] - 1 and top < 0.2 * screen[1], `екран {screen[1]}: завдання починаються на {top}, а смуга Roblox до {screen[2]}`)
	end
	local m = Match.new(function() end, 2)
	m:add(p)
	m.spawnMonster = function() end
	run(3)
	local tagged = Mock.service("CollectionService")
	local root = p.Character.HumanoidRootPart
	local function enabled()
		local list = {}
		for _, h in tagged:GetTagged("Aim") do
			local q = h:FindFirstChildOfClass("ProximityPrompt")
			if q and q.Enabled and (h.Position - root.Position).Magnitude < q.MaxActivationDistance then
				table.insert(list, q)
			end
		end
		return list
	end
	for _, c in m.map.closets do
		root.CFrame = c.outside
		c.prompt.Triggered:Fire(p)
		run(0.4)
		assert(m.records[p].closet == c, "не сховався")
		local list = enabled()
		assert(#list == 1 and list[1] == c.prompt, `у схованці видно чужі кнопки: {#list}`)
		c.prompt.Triggered:Fire(p)
		run(0.1)
		assert(not m.records[p].closet, "не вийшов")
	end
	m:startChapter(3)
	for i, v in m.map.valves do
		local w = v.wheel.Position
		-- стаємо перед вентилем і дивимось на нього
		local front = (v.model:FindFirstChild("Pipe").Position - w) * V3.new(1, 0, 1)
		root.CFrame = Mock.CFrame.new(w - front.Unit * 5 - V3.new(0, 1, 0))
		cam.CFrame = Mock.CFrame.lookAt(root.Position + V3.new(0, 2, 0), w)
		run(0.4)
		local list = enabled()
		assert(#list == 1 and list[1] == v.prompt, `вентиль {i} без кнопки`)
		v.prompt.Triggered:Fire(p)
		run(0.2)
		assert(v.done, "вентиль не крутиться")
		for _, o in m.map.valves do
			if not o.done then
				root.CFrame = Mock.CFrame.new(o.wheel.Position)
				o.prompt.Triggered:Fire(p)
				assert(not o.done, "крутиться попри тиск")
			end
		end
		run(m.plan.Pressure + 1)
	end
elseif what == "leave" then
	local a, b = Mock.addPlayer("A"), Mock.addPlayer("B")
	onPad(a, 0)
	onPad(b, 1)
	run(26)
	local m = Match.current
	assert(m)
	local c = m.map.closets[1]
	a.Character.HumanoidRootPart.CFrame = c.outside
	c.prompt.Triggered:Fire(a)
	run(0.1)
	assert(c.occupant == a and a:GetAttribute("Hidden"))
	Mock.removePlayer(a)
	run(0.5)
	assert(c.occupant == nil and m.running, "шафа зайнята після виходу гравця")
	-- перезапуск персонажа (Reset) коштує життя, але не ламає гру
	b.Character.Humanoid.Died:Fire()
	Mock.spawnCharacter(b)
	run(1)
	assert(b:GetAttribute("Lives") == 2)
	assert(b.Character.HumanoidRootPart.Position.Z > 100, "після Reset не повернувся в лікарню")
	Mock.removePlayer(b)
	run(2)
	assert(Match.current == nil, "порожній матч не закрився")
elseif what == "closet" then
	-- залізли в шафу просто в неї на очах: на «СТРАШНО» не витягує й іде геть, на «КОШМАР» витягує
	local p = Mock.addPlayer("A")
	for level = 2, 3 do
		p:SetAttribute("InMatch", nil)
		local m = Match.new(function() end, level)
		m:add(p)
		run(6)
		local rec = m.records[p]
		m:spawnMonster()
		local c = m.map.closets[1]
		if process.args[2] == "bed" then
			for _, x in m.map.closets do
				c = if x.low then x else c
			end
			assert(c.low, "немає ліжка, під яке можна залізти")
		end
		local out = Mock.CFrame.new(c.outside.Position).Position
		p.Character.HumanoidRootPart.CFrame = c.outside
		local lives = rec.lives
		m.monster.pos = m.nav:randomNear(out, 1, 2) or out
		m.monster.state, m.monster.target, m.monster.alert = "chase", p, 1
		m.monster.lastSeen, m.monster.lastPos = m.monster.now, out
		c.prompt.Triggered:Fire(p)
		assert(rec.closet, "не заліз у шафу")
		run(16)
		if level == 2 then
			assert(rec.lives == lives and rec.closet, "витягла з шафи на «СТРАШНО»")
			run(12)
			local far = (m.monster.pos - out).Magnitude
			print("відійшла на", math.floor(far), m.monster.state)
			assert(rec.lives == lives and far > 25, "стовбичить біля шафи")
		else
			assert(rec.lives == lives - 1, "на «КОШМАР» мала витягти")
		end
		m:remove(p)
		run(1)
		assert(Match.current == nil)
	end
elseif what == "floors" then
	-- шухляди зачиняються назад разом із речами; у кожній кімнаті є припаси; сходи й ліфт возять між поверхами
	local p = Mock.addPlayer("A")
	local m = Match.new(function() end, 2, 1)
	m:add(p)
	run(6)
	local rec = m.records[p]
	rec.safeUntil = math.huge
	local root = p.Character.HumanoidRootPart
	local spot, rooms, stocked = nil, {}, {}
	for z = 1, 3 do
		for _, s in m.map.spots[z] do
			rooms[s.room] = true
			if s.loot or s.item then
				stocked[s.room] = true
			end
			if s.front and s.loot and not s.entry then
				spot = s
			end
		end
	end
	for name in rooms do
		assert(stocked[name], "порожня кімната: " .. name)
	end
	root.CFrame = Mock.CFrame.new(spot.cf.Position)
	local shut = spot.front.CFrame
	for _ = 1, 3 do
		spot.prompt.Triggered:Fire(p)
		run(0.6)
		assert(spot.open and spot.item.Parent == m.items and spot.prompt.ActionText == "Закрити", "не відчинилась")
		spot.prompt.Triggered:Fire(p)
		run(0.6)
		assert(not spot.open and spot.item.Parent == nil and spot.prompt.ActionText == "Відкрити", "не зачинилась")
		assert((spot.front.CFrame.Position - shut.Position).Magnitude < 0.01, "шухляда не стала на місце")
	end
	local function ride(kind, from)
		for _, q in m.map.portals do
			if q.kind == kind and q.floor == from then
				root.CFrame = q.exit
				q.prompt.Triggered:Fire(p)
			end
		end
		run(7)
		local _, cy = m.nav.toCell(root.Position)
		return m.nav.floorAt(cy)
	end
	assert(ride("stairs", 1) == 2 and ride("stairs", 2) == 1, "сходи не працюють")
	assert(ride("lift", 1) == 1, "ліфт поїхав без струму")
	m:powerOn()
	assert(ride("lift", 1) == 2 and ride("lift", 2) == 1, "ліфт не працює")
	assert(not root.Anchored and not rec.busy)
	assert(m.nav.floorAt(select(2, m.nav.toCell(m.map.safe.pad.Position))) == 2, "сейф не на другому поверсі")
	-- вона теж уміє ходити сходами (гравець далеко, у палаті 13)
	rec.safeUntil = 0
	root.CFrame = Mock.CFrame.new(m.nav.toWorld(43, 31))
	m:spawnMonster()
	m.monster.pos, m.monster.state = m.nav.toWorld(9, 22), "investigate"
	m.monster.goal = m.nav.toWorld(9, 47 + 22)
	assert(run(20, function()
		return m.nav.floorAt(select(2, m.nav.toCell(m.monster.pos))) == 2
	end), "вона не піднялася сходами")
elseif what == "scares" then
	local p = Mock.addPlayer("A")
	Mock.localPlayer = p
	Mock.service("Players").LocalPlayer = p
	local client = Mock.context(false)
	client.client = true
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
	onPad(p, 0)
	run(60) -- і вступ історії
	local m = Match.current
	assert(m)
	m.records[p].safeUntil = math.huge -- монстр не заважає
	local cam = Mock.service("Workspace").CurrentCamera
	-- довгий коридор B, дивимось на схід
	local eye = m.nav.toWorld(4, 8)
	cam.CFrame = Mock.CFrame.lookAt(eye + Mock.CFrame.new(0, 5, 3).Position, eye + Mock.CFrame.new(50, 5, 3).Position)
	local Scares = client.require(Mock.clientTree:FindFirstChild("Scares"))
	for _, pool in { Scares.strong, Scares.soft } do
		for name, fn in pool do
			local result = "?"
			local before = Mock.now
			Mock.task.spawn(function()
				result = fn()
			end)
			if name == "behind" then
				run(1)
				local c = cam.CFrame
				cam.CFrame = Mock.CFrame.lookAt(c.Position, c.Position - c.LookVector) -- обертаємось
			end
			run(14, function()
				return result ~= "?"
			end)
			print(name, result, string.format("%.1fс", Mock.now - before))
			assert(result == true, "скрімер не спрацював: " .. name)
			if name == "behind" then
				local c = cam.CFrame
				cam.CFrame = Mock.CFrame.lookAt(c.Position, c.Position - c.LookVector)
			end
		end
	end
	p:SetAttribute("Hidden", true)
	local peeked
	Mock.task.spawn(function()
		peeked = Scares.peek()
	end)
	run(4)
	assert(peeked)
	p:SetAttribute("Hidden", false)
	m.records[p].busy = false
	m:caught(m.records[p], "monster")
	run(5)
	assert(tostring(cam.CameraType):find("Custom"), "камера застрягла")
	run(120)
	for _, d in Mock.service("Workspace"):GetChildren() do
		assert(d.Name ~= "Creature" or m.monster, "істоту не прибрано")
	end
end
assert(what == "teleport" or #Mock.warnings == 0, Mock.warnings[1])
print("OK " .. what)
