--!nocheck
-- Боти проходять гру від лобі до втечі. Запуск: lune run tests/play <зерно> <гравців> [passive|god]
local process = require("@lune/process")
local rbx = require("@lune/roblox")
local Mock = require("./mock")
local V3, CF = rbx.Vector3, Mock.CFrame

local seed, count, passive = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 1, process.args[3] == "passive"
local withClient = process.args[4] ~= "server" -- клієнт повільний, тому його можна вимкнути
math.randomseed(seed)
Mock.studio = true
Mock.setup()
local server = Mock.context(true)
local contexts = { server }

local ending
local byKind = {}
local seenMsgs, caught = {}, 0
function Mock.clientLog(player, name, ...)
	local a = { ... }
	if name == "Ending" then
		ending = { won = a[1], names = a[2], time = a[3] }
	elseif name == "Caught" then
		caught += 1
		byKind[a[2]] = (byKind[a[2]] or 0) + 1
	elseif name == "Radio" and a[1] == "РАЦІЯ" then
		byKind.radio = (byKind.radio or 0) + 1
	elseif name == "Msg" and player.Name == "Bot1" then
		table.insert(seenMsgs, a[1])
	end
end

Mock.task.spawn(function()
	server.load(Mock.serverTree)
end)
local bots = {}
for i = 1, count do
	bots[i] = Mock.addPlayer("Bot" .. i)
end
Mock.localPlayer = bots[1]
Mock.service("Players").LocalPlayer = bots[1]
local client = Mock.context(false)
client.client = true
if withClient then
	Mock.task.spawn(function()
		client.load(Mock.clientTree)
	end)
	table.insert(contexts, client)
end

local ws = Mock.service("Workspace")
local cam = ws.CurrentCamera
local MatchMod = server.require(Mock.serverTree:FindFirstChild("Match"))
local Nav = server.require(Mock.service("ReplicatedStorage").Shared.Nav)
local MapData = server.require(Mock.service("ReplicatedStorage").Shared.MapData)

-- прийшов Тринадцятий: усі, хто його бачить, повертаються й знімають, доки він не зникне
local filming = {}
local function fend()
	local m = MatchMod.current
	local him = m and m.thirteen
	for _, b in bots do
		local rec, root = m and m.records[b], b.Character and b.Character:FindFirstChild("HumanoidRootPart")
		local to = him and him.prey and root and (him.pos - root.Position) * V3.new(1, 0, 1)
		if rec and rec.alive and not rec.busy and not rec.closet and to and to.Magnitude < 38 and to.Magnitude > 0.1 and rec.battery > 3 and m.nav:los(him.pos, root.Position) then
			if not rec.film then
				m:setHand(b, "camera")
				m:toggleLight(b)
			end
			filming[b] = true
			root.CFrame = CF.lookAt(root.Position, root.Position + to)
			root.AssemblyLinearVelocity = V3.zero
		elseif filming[b] and not (him and him.prey) then
			filming[b] = nil
			if rec then
				m:setHand(b, "light")
				m:toggleLight(b)
			end
		elseif filming[b] and rec and rec.busy then
			filming[b] = nil
		end
	end
end

local DT = if withClient then 1 / 30 else 1 / 15
local function run(seconds, fn)
	local stop = Mock.now + seconds
	while Mock.now < stop do
		if fn and fn() then
			return true
		end
		fend()
		Mock.tick(DT, contexts)
		if #Mock.errors > 0 then
			print("ПОМИЛКА:", Mock.errors[1])
			process.exit(1)
		end
		local root = bots[1].Character and bots[1].Character:FindFirstChild("HumanoidRootPart")
		if root and cam.CameraType ~= rbx.Enum.CameraType.Scriptable then
			cam.CFrame = root.CFrame * CF.new(0, 2, 0)
		end
	end
	return false
end

-- 1. заходимо в ліфт у лобі
run(1)
for i, b in bots do
	b.Character.HumanoidRootPart.CFrame = CF.new(MapData.LOBBY + MapData.LIFTS[2] + V3.new(0, 3, i - 3))
end
run(1)
assert(bots[1]:GetAttribute("Pad") == 2, "бот не зайшов у ліфт")
Mock.service("ReplicatedStorage"):FindFirstChild("Remotes"):FindFirstChild("StartNow"):FireServer()
assert(run(8, function()
	return MatchMod.current ~= nil
end), "матч не почався")
local match = MatchMod.current
if process.args[3] == "god" then
	for _, rec in match.records do
		rec.lives = 999 -- перевіряємо, що карту взагалі можна пройти
	end
end
run(1)
for _, b in bots do
	assert(b:GetAttribute("InMatch"), "гравець не в матчі")
	local rel = match.trip.van.base:PointToObjectSpace(b.Character.HumanoidRootPart.Position)
	assert(math.abs(rel.X) < 4 and math.abs(rel.Z) < 6, "старт не у фургоні")
end

local function alive(b)
	return b:GetAttribute("Alive") and b.Parent and b.Character
end
-- бот іде до точки пішки, оминаючи стіни. false = загинув / спіймали
local function walk(b, goal, reach)
	local path, i, goalCheck
	return run(150, function()
		if not alive(b) or not match.running then
			return true
		end
		local rec = match.records[b]
		local root = b.Character.HumanoidRootPart
		if rec.busy or root.Anchored or filming[b] then
			path = nil
			return false
		end
		local p = V3.new(root.Position.X, 0, root.Position.Z)
		local flat = V3.new(goal.X, 0, goal.Z)
		if (p - flat).Magnitude < (reach or 7) then
			root.AssemblyLinearVelocity = V3.zero
			return true
		end
		if not path then
			path = match.nav:path(p, flat)
			assert(path, `немає шляху для бота до {goal}`)
			i = 1
		end
		-- якщо женуться — біжимо
		local speed = b.Character.Humanoid.WalkSpeed
		if match.monster and match.monster.state == "chase" and rec.mode ~= "sprint" and rec.stamina > 30 then
			match:setMode(b, "sprint")
		elseif rec.mode == "sprint" and match.monster and match.monster.state ~= "chase" then
			match:setMode(b, "walk")
		end
		local t = path[i] or flat
		local d = t - p
		if d.Magnitude > 14 and path[i] and i > 1 then
			-- наступна точка на іншому поверсі: тиснемо E на сходах
			for _, q in match.map.portals do
				if q.kind == "stairs" and q.floor == Nav.floorAt(select(2, Nav.toCell(p))) then
					root.AssemblyLinearVelocity = V3.zero
					q.prompt.Triggered:Fire(b)
				end
			end
			path = nil
			return false
		end
		if d.Magnitude < 1 then
			i += 1
			if i > #path + 1 then
				path = nil
			end
			return false
		end
		local np = p + d.Unit * math.min(d.Magnitude, speed * DT)
		root.CFrame = CF.lookAt(V3.new(np.X, 3, np.Z), V3.new(np.X, 3, np.Z) + d.Unit)
		root.AssemblyLinearVelocity = d.Unit * speed
		return false
	end)
end
local function any()
	for _, b in bots do
		if alive(b) then
			return b
		end
	end
	return nil
end
local function use(promptParent, prompt, done, goal)
	-- повторюємо, доки дія справді не відбудеться (бота могли спіймати на півдорозі)
	for _ = 1, 60 do
		local b = any()
		if not b or not match.running then
			return
		end
		walk(b, goal or promptParent.Position)
		local rec = match.records[b]
		if alive(b) and match.running and not rec.busy then
			local deaths = rec.lives
			run(prompt.HoldDuration or 0)
			if rec.lives == deaths and not rec.busy and promptParent.Parent then
				prompt.Triggered:Fire(b)
			end
			run(0.45)
			if not done or done() then
				return
			end
		end
	end
	if match.running then
		error(`бот 60 разів не зміг: {promptParent.Name} {promptParent.Position}, спіймано {caught}, час {match.clock}, стан {match.monster and match.monster.state}, бот {bots[1].Character.HumanoidRootPart.Position}, останнє: {seenMsgs[#seenMsgs]}`)
	end
end
local function collect(name, zone)
	for _, m in match.items:GetChildren() do
		if m.Name == name then
			local handle, prompt
			for _, d in m:GetDescendants() do
				if d.ClassName == "ProximityPrompt" then
					prompt, handle = d, d.Parent
				end
			end
			local cx, cy = Nav.toCell(handle.Position)
			local r = Nav.roomAt(cx, cy)
			assert(r, `предмет не в кімнаті {name} {handle.Position} {cx} {cy}`)
			if not zone or r.zone == zone then
				use(handle, prompt, function()
					return m.Parent == nil or name == "Battery" or name == "Medkit"
				end)
			end
		end
	end
end
-- важливі речі спершу треба знайти: обшукати меблі, потім узяти
local function seek(kind)
	while match.running do
		local e
		for _, x in match.lost do
			if x.kind == kind then
				e = x
			end
		end
		if not e then
			return
		end
		if not e.prompt then
			local s = e.spot
			local cx, cy = Nav.toCell(s.cf.Position)
			assert(Nav.roomAt(cx, cy), "схованка не в кімнаті")
			use(s.handle, s.prompt, function()
				return e.prompt ~= nil
			end)
		else
			use(e.handle, e.prompt, function()
				return not table.find(match.lost, e)
			end)
		end
	end
end
local function promptOf(p)
	return p:FindFirstChildOfClass("ProximityPrompt")
end

if passive then
	-- бот стоїть зі світлом: монстр мусить його знайти
	match:setHand(bots[1], "light")
	match:toggleLight(bots[1])
	-- бот проспав приїзд: через ArriveTime лікарня відчинилась сама, а його перенесло всередину
	assert(run(server.require(Mock.service("ReplicatedStorage").Shared.Config).ArriveTime + 5, function()
		return not match.arriving
	end), "двері лікарні не відчинились самі")
	assert(match.calm and bots[1].Character.HumanoidRootPart.Position.X > 0, "бот лишився у фургоні")
	assert(run(900, function()
		return match.monster ~= nil
	end), "вона так і не вийшла з підвалу")
	run(1700, function() -- час на пошуки рахуємо від її появи
		return ending ~= nil
	end)
	-- на «СТРАШНО» вона часто обходить кімнати стороною (Avoid), тож до кінця доходить не завжди. Але знайти мусить
	assert(caught >= 1 and not (ending and ending.won), "монстр не знайшов нерухомого гравця")
	print(`OK пасивний: зерно {seed}, спіймано {caught}, {if ending then "загинув" else "ще живий"}, час {math.floor(match.clock)}с`)
	process.exit(0)
end

-- приїзд: виходимо з фургона, ідемо дорогою, відчиняємо лікарню
assert(match.arriving and match.trip, "гра почалась не у фургоні")
match.trip.out.Triggered:Fire(bots[1])
run(2)
for _, bot in bots do
	for _, p in { V3.new(-60, 3, 243), V3.new(-10, 3, 243), V3.new(72, 3, 240), V3.new(72, 3, 210) } do
		bot.Character.HumanoidRootPart.CFrame = CF.new(p)
		run(if bot == bots[1] then 6 else 0.1)
	end
end
match.trip.enter.Triggered:Fire(bots[1])
run(4)
assert(not match.arriving, "лікарня не відчинилась")
for i, bot in bots do
	bot.Character.HumanoidRootPart.CFrame = CF.new(server.require(Mock.serverTree:FindFirstChild("MapBuilder")).center(MapData.Start, 3) + V3.new(i % 3 - 1, 0, i // 3))
end
-- ефір: знімаємо кадри, поки горить світло
assert(match.calm and not match.monster, "ефір не почався")
match:toggleLight(bots[1])
while match.calm and match.running do
	local s
	for _, x in match.shots do
		s = s or (not x.done and x)
	end
	if s then
		walk(bots[1], s.pos, 9)
		local root = bots[1].Character.HumanoidRootPart
		local p = root.Position
		root.CFrame = CF.lookAt(p, V3.new(s.pos.X, p.Y, s.pos.Z))
	end
	run(6, function()
		return not match.calm
	end)
end
assert(match.running and match.records[bots[1]].battery > 95, "батарейка сідала під час ефіру")
match:setHand(bots[1], "light")
match:toggleLight(bots[1])
-- схованка: зайти й вийти
local closet = match.map.closets[1]
use(closet.handle, closet.prompt)
if match.records[bots[1]].closet then
	run(4)
	closet.prompt.Triggered:Fire(bots[1])
	run(0.2)
	assert(not match.records[bots[1]].closet, "не вийшов із шафи")
end

-- двері без ключа не мають відчинятися
use(match.map.doors.Red.lock, promptOf(match.map.doors.Red.lock))
assert(match.team.red or not match.doors.Red, "двері відчинились без ключа")

assert(not match.mapFound and not ws:GetAttribute("MapFound"))
collect("HospitalMap")
assert(match.mapFound or not match.running, "мапу не знайдено")
-- звичайне обшукування порожніх меблів
for _, spot in match.map.spots[1] do
	if not spot.entry and spot.prompt then
		use(spot.handle, spot.prompt, function()
			return spot.open
		end)
		break
	end
end
-- знайти запобіжники, вставити й дочекатися, поки генератор розженеться
local gen = match.map.generator
local function startPower()
	seek("fuse")
	use(gen.panel, promptOf(gen.panel), function()
		return match.warm or match.power
	end)
	assert(not match.power, "генератор увімкнувся без розгону")
	for _ = 1, 40 do
		local b = any()
		if not b or match.power or not match.running then
			break
		end
		walk(b, gen.panel.Position, 12)
		run(8, function()
			return match.power
		end)
	end
end
startPower()
collect("Battery", 1)
if match.running then
	assert(match.power, "генератор не запустився")
	seek("red")
	seek("note")
	use(match.map.doors.Red.lock, promptOf(match.map.doors.Red.lock), function()
		return match.doors.Red
	end)
	assert(match.doors.Red or not match.running, "червоні двері")
	seek("tag")
	seek("note")
	for i, v in match.map.valves do
		run(60, function()
			return match.valve >= i or not match.running
		end)
		assert(match.valve == i or not match.running, "вентиль не по черзі")
		use(v.wheel, v.prompt, function()
			return v.done
		end)
	end
	seek("blue")
	if match.running then
		use(match.map.doors.Blue.lock, promptOf(match.map.doors.Blue.lock), function()
			return match.doors.Blue
		end)
	end
	seek("note")
	seek("tag")
	local board = match.map.board.wood
	use(board, promptOf(board), function()
		return match.team.hung == match.plan.Tags
	end)
end
if match.running then
	-- останній розділ: Віра зламала генератор, без струму сейф не відкрити
	assert(not match.power and match.chapter == 5, "генератор мав заглохнути")
	startPower()
end
if match.running then
	local safe = match.map.safe
	use(safe.pad, match.safePrompt)
	local b = any()
	if b then
		local real = match.code
		match:tryCode(b, "abcd")
		match:tryCode(b, 1234)
		match:tryCode(b, if real == "0000" then "1111" else "0000")
		assert(not match.team.exit, "сейф відкрився неправильним кодом")
		walk(b, safe.spot.Position)
		b = any()
		for _ = 1, 10 do
			if b and not match.safeOpen then
				walk(b, safe.spot.Position)
				local digits = table.concat(match.team.digits)
				assert(digits == real, "зібрані цифри не збігаються з кодом")
				match:tryCode(b, digits)
				b = any()
			end
		end
	end
	if match.running then
		assert(match.safeOpen, "сейф не відкрився")
		assert(not match.team.exit, "ключ видано, хоча його ще не взяли")
		use(match.map.safe.ring, promptOf(match.map.safe.ring), function()
			return match.team.exit
		end)
	end
	if match.running then
		assert(match.team.exit, "ключ із сейфа не взято")
		assert(match.doors.Bolt, "короткий шлях не відчинився в останньому розділі")
		use(match.map.doors.Exit.lock, promptOf(match.map.doors.Exit.lock), function()
			return match.exitOpening
		end)
		assert(match.exitOpening or not match.running, "вихід не почав відчинятися")
		-- бігаємо, доки не відчиниться
		local spots = { V3.new(75, 0, 130), V3.new(20, 0, 130), V3.new(20, 0, 52), V3.new(75, 0, 52) }
		for i = 1, 40 do
			if match.exitOpen or not match.running then
				break
			end
			for _, bb in bots do
				if alive(bb) then
					walk(bb, spots[i % 4 + 1])
				end
			end
		end
		for _, bb in bots do
			if alive(bb) then
				walk(bb, Nav.toWorld(12, 34), 2)
			end
		end
	end
end
run(5, function()
	return ending ~= nil
end)
assert(ending, "немає фіналу")
if ending.won then
	assert(#ending.names >= 1)
end
-- фінал: «ще раз» починає нову гру тут-таки, «у лобі» — повертає
run(3)
assert(MatchMod.current == match, "не дало вибрати у фіналі")
local first = ending
local visits = 0
for _, n in match.thirteen and match.thirteen.visits or {} do
	visits += n
end
if ending.won then
	for _, b in bots do
		match:endChoice(b, "again")
	end
	run(3)
	local second = MatchMod.current
	assert(second and second ~= match and second.running, "друга гра не почалась")
	for _, b in bots do
		assert(b:GetAttribute("InMatch") and b.Character.HumanoidRootPart.Position.Z > 100, "гравець не в другій грі")
	end
	for _, b in bots do
		second.records[b].lives = 1
		second:caught(second.records[b], "monster")
	end
	run(4)
	assert(not second.running, "друга гра не закінчилась")
	match = second
end
if seed % 2 == 0 then
	run(80) -- ніхто нічого не натиснув
else
	for _, b in bots do
		match:endChoice(b, "lobby")
	end
	run(1)
end
assert(MatchMod.current == nil, "матч не прибрано")
assert(not bots[1]:GetAttribute("InMatch"), "гравець застряг у матчі")
assert(ws:FindFirstChild("Match") == nil, "карта лишилась")
assert(ws:GetAttribute("Power") == nil)
for _, w in Mock.warnings do
	print("ПОПЕРЕДЖЕННЯ:", w)
end
assert(#Mock.warnings == 0, "є попередження")
print(`OK: зерно {seed}, гравців {count}, {if first.won then "ВТЕКЛИ" else "загинули"}, час {first.time}с, спіймано: монстр {byKind.monster or 0}, манекени {byKind.mannequin or 0}, Тринадцятий {byKind.thirteen or 0} (візитів {visits})`)
