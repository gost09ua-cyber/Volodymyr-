--!nocheck
-- Скільки триває гра, коли ВСЯ команда шукає одночасно. Запуск: lune run tests/team <зерно> <гравців> <складність 1–3> [quiet | blind]
-- quiet: ніхто не полює. Це найшвидша можлива гра — скільки часу забирає сама робота; blind: Віра сліпа, але Тринадцятий приходить
-- Боти грають як добрі гравці: знають правила, діляться кімнатами, але не знають, у яких саме меблях лежить річ.
local process = require("@lune/process")
local rbx = require("@lune/roblox")
local Mock = require("./mock")
local V3, CF = rbx.Vector3, Mock.CFrame
local seed, count, level = tonumber(process.args[1]) or 1, tonumber(process.args[2]) or 6, tonumber(process.args[3]) or 2
math.randomseed(seed)
Mock.studio = true
Mock.setup()
local server = Mock.context(true)
Mock.task.spawn(function()
	server.load(Mock.serverTree)
end)
local contexts = { server }
local bots = {}
for i = 1, count do
	bots[i] = Mock.addPlayer("Bot" .. i)
end
local DT = 1 / 15
local function tick()
	Mock.tick(DT, contexts)
	if #Mock.errors > 0 then
		print("ПОМИЛКА:", Mock.errors[1])
		process.exit(1)
	end
end
for _ = 1, 15 do
	tick()
end
local Match = server.require(Mock.serverTree:FindFirstChild("Match"))
local Nav = server.require(Mock.service("ReplicatedStorage").Shared.Nav)
server.require(Mock.service("ReplicatedStorage").Shared.Config).Show = false
local match = Match.new(function() end, level, count)
for _, b in bots do
	match:add(b)
	match.records[b].lives = 999
	if process.args[4] == "quiet" then
		match.records[b].safeUntil = math.huge
	end
end
if process.args[4] == "blind" then
	match.diff.Sight = 0
end
local claimed = {} -- меблі, до яких уже хтось іде
local me -- чий зараз хід
-- Тринадцятий поруч: повертаємось і знімаємо, доки не зникне
local function fend()
	local filmed = false
	while true do
		local him, rec, root = match.thirteen, match.records[me], me.Character.HumanoidRootPart
		local to = him and him.prey and (him.pos - root.Position) * V3.new(1, 0, 1)
		if not to or rec.busy or rec.closet or to.Magnitude > 38 or to.Magnitude < 0.1 or not match.nav:los(him.pos, root.Position) then
			break
		end
		rec.battery = math.max(rec.battery, 10) -- батарейки боти не рахують
		if not rec.film then
			match:setHand(me, "camera")
			match:toggleLight(me)
		end
		filmed = true
		root.AssemblyLinearVelocity = V3.zero
		root.CFrame = CF.lookAt(root.Position, root.Position + to)
		coroutine.yield()
	end
	if filmed and match.records[me].film then
		match:toggleLight(me)
	end
end
local function pause(s)
	local stop = Mock.now + s
	while Mock.now < stop do
		fend()
		coroutine.yield()
	end
end
local function walk(b, goal, reach)
	local path, i
	local limit = Mock.now + 90
	while match.running and Mock.now < limit do
		fend()
		local rec, root = match.records[b], b.Character.HumanoidRootPart
		if rec.busy or root.Anchored then
			pause(0.3)
			return false
		end
		local p, flat = V3.new(root.Position.X, 0, root.Position.Z), V3.new(goal.X, 0, goal.Z)
		if (p - flat).Magnitude < (reach or 6) then
			return true
		end
		if not path then
			path, i = match.nav:path(p, flat), 1
			if not path then
				return false
			end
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
			pause(1.2)
			continue
		end
		if d.Magnitude < 1 then
			i += 1
			if i > #path + 1 then
				path = nil
			end
		else
			-- пів дороги біжить, пів іде
			match:setMode(b, if rec.stamina > 40 then "sprint" else rec.mode)
			local speed = b.Character.Humanoid.WalkSpeed
			local np = p + d.Unit * math.min(d.Magnitude, speed * DT)
			root.CFrame = CF.lookAt(V3.new(np.X, 3, np.Z), V3.new(np.X, 3, np.Z) + d.Unit)
			root.AssemblyLinearVelocity = d.Unit * speed
		end
		coroutine.yield()
	end
	return false
end
local function press(b, handle, prompt, key)
	claimed[key] = b
	if walk(b, handle.Position) then
		pause(0.8 + (prompt.HoldDuration or 0)) -- подивитись, навестись, потримати E
		if prompt.Enabled ~= false and handle.Parent and not match.records[b].busy then
			prompt.Triggered:Fire(b)
		end
	end
	claimed[key] = nil
end
local function promptOf(p)
	return p:FindFirstChildOfClass("ProximityPrompt")
end
local function free(key)
	return not claimed[key]
end
local function act(b)
	local t, map = match.team, match.map
	local d = map.doors
	if match.exitOpen then
		walk(b, Nav.toWorld(12, 34), 2)
		return
	end
	if t.exit then
		if not match.exitOpening and free("exit") then
			press(b, d.Exit.lock, promptOf(d.Exit.lock), "exit")
		else
			local r = map.closets[math.random(#map.closets)]
			walk(b, r.outside.Position)
		end
		return
	end
	if match.safeOpen and free("key") then
		return press(b, map.safe.ring, promptOf(map.safe.ring), "key")
	end
	if not match.safeOpen and match.power and t.digits[1] and t.digits[2] and t.digits[3] and t.digits[4] and free("safe") then
		claimed.safe = b
		if walk(b, map.safe.pad.Position) then
			pause(4)
			match:tryCode(b, table.concat(t.digits))
		end
		claimed.safe = nil
		return
	end
	if match.warm and free("gen") then
		claimed.gen = b
		if walk(b, map.generator.panel.Position, 12) then
			while match.warm and not match.records[b].busy do
				coroutine.yield()
			end
		end
		claimed.gen = nil
		return
	end
	if not match.power and not match.warm and t.fuses > 0 and (t.fuses + t.inserted >= match.plan.Fuses) and free("gen") then
		return press(b, map.generator.panel, promptOf(map.generator.panel), "gen")
	end
	if t.red and not match.doors.Red and free("red") then
		return press(b, d.Red.lock, promptOf(d.Red.lock), "red")
	end
	if t.blue and not match.doors.Blue and free("blue") then
		return press(b, d.Blue.lock, promptOf(d.Blue.lock), "blue")
	end
	local v = map.valves[match.valve]
	if v and not v.done and free("valve") then
		return press(b, v.wheel, v.prompt, "valve")
	end
	if match.doors.Blue and t.tags > 0 and (t.tags + t.hung >= match.plan.Tags) and free("board") then
		return press(b, map.board.wood, promptOf(map.board.wood), "board")
	end
	-- шукаємо: перші кілька кімнат показує мапа (Goals), решта — навмання у відкритій частині
	local pos = b.Character.HumanoidRootPart.Position
	local rooms, n, any = {}, 0, false
	for _, e in match.lost do
		local open = e.zone == 1 or (e.zone == 2 and match.doors.Red) or (e.zone == 3 and match.doors.Blue)
		if open and e.prompt and free(e) then
			return press(b, e.handle, e.prompt, e) -- уже видно
		end
		any = any or open
		if open and n < match.diff.Goals and (not match.helps or match:helps()) then
			rooms[e.room] = true
			n += 1
		end
	end
	local best, bestScore
	if any then
		for zone, list in map.spots do
			if zone == 1 or (zone == 2 and match.doors.Red) or (zone == 3 and match.doors.Blue) then
				for _, s in list do
					if s.prompt and not s.searched and free(s) then
						local score = (s.cf.Position - pos).Magnitude + (if rooms[s.room] then 0 else 90)
						if not best or score < bestScore then
							best, bestScore = s, score
						end
					end
				end
			end
		end
	end
	if best then
		return press(b, best.handle, best.prompt, best)
	end
	pause(1)
end
local routines = {}
for i, b in bots do
	routines[i] = coroutine.create(function()
		pause(6) -- вступ
		while match.running and not match.records[b].escaped do
			act(b)
			pause(0.4)
		end
	end)
end
local chapter, marks = 1, {}
while match.running and match.clock < 3600 do
	tick()
	for i, co in routines do
		if coroutine.status(co) == "suspended" then
			me = bots[i]
			local ok, err = coroutine.resume(co)
			if not ok then
				print("БОТ:", err)
				process.exit(1)
			end
		end
	end
	if match.chapter ~= chapter then
		chapter = match.chapter
		table.insert(marks, `{chapter}: {math.floor(match.clock)}`)
	end
end
local lost = 0
for _, rec in match.records do
	lost += 999 - rec.lives
end
local visits, touched = 0, 0
for _, n in match.thirteen and match.thirteen.visits or {} do
	visits += n
end
for _, rec in match.records do
	touched += if rec.touched then 1 else 0
end
print(`складність {level}, гравців {count}: {math.floor(match.clock / 60)} хв {math.floor(match.clock % 60)} с, розділи [{table.concat(marks, ", ")}], спіймано {lost}, Тринадцятий приходив {visits}, торкнувся {touched}`)
