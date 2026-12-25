--!nocheck
-- Окремі сценарії: tests/extra scares | teleport | reserved | leave | closet
local process = require("@lune/process")
local Mock = require("./mock")
local what = process.args[1]
math.randomseed(7)
Mock.studio = what ~= "teleport" and what ~= "reserved"
if what == "reserved" then
	Mock.privateId = "abc"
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
