--!nocheck
-- Окремі сценарії: tests/extra scares | teleport | reserved | leave | closet | floors
local process = require("@lune/process")
local Mock = require("./mock")
local what = process.args[1]
math.randomseed(7)
Mock.studio = what ~= "teleport" and what ~= "reserved"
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
local function onPad(p, dz)
	p.Character.HumanoidRootPart.CFrame = Mock.CFrame.new(118, 3, -457 + dz)
end

if what == "teleport" then
	local a, b = Mock.addPlayer("A"), Mock.addPlayer("B")
	onPad(a, 0)
	onPad(b, 1)
	run(15)
	assert(#Mock.teleports == 0, "зарано")
	run(8)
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
	run(25)
	assert(#Mock.teleports >= 1 and Mock.teleports[1].options == nil, "не повернуло в лобі")
elseif what == "leave" then
	local a, b = Mock.addPlayer("A"), Mock.addPlayer("B")
	onPad(a, 0)
	onPad(b, 1)
	run(23)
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
