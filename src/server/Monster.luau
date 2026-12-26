--!nonstrict
-- «Вона». Патрулює, чує біг, бачить ліхтарик, женеться, шукає, витягує зі схованки.
-- Сервер рухає лише невидиму точку; страшне тіло малює кожен клієнт (Client/Creature).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Nav = require(ReplicatedStorage.Shared.Nav)

local CELL_REPATH = MapData.CELL * 0.8
local START_POS = Nav.toWorld(MapData.Start.x, MapData.Start.y)

local Monster = {}
Monster.__index = Monster

-- hooks.targets() -> { {id, pos, hidden, mode, light, closetOut} }
-- hooks.catch(target), hooks.event(name, pos)
function Monster.new(nav, root, hooks, diff)
	return setmetatable({
		nav = nav,
		root = root,
		hooks = hooks,
		diff = diff,
		alert = 0, -- 0..1: наскільки впевнена, що бачить гравця
		pos = Nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y),
		dir = Vector3.new(0, 0, 1),
		state = "patrol",
		goal = nil,
		path = nil,
		pathGoal = nil,
		repathAt = 0,
		now = 0,
		lastSeen = 0,
		lastPos = nil,
		target = nil,
		pullFrom = nil, -- схованка, в яку на її очах залізли
		restUntil = 0,
		searchUntil = 0,
		speedBonus = 0,
		calmUntil = 0,
		enraged = false,
		heat = {}, -- гравець -> скільки секунд вона вже за ним ганялася: черга, щоб діставалося всім
		hunt = 0, -- скільки триває погоня за тим, хто зараз у неї на оці
		blindUntil = 0, -- втомилася: іде геть і ні на кого не зважає
		sendAt = 0,
	}, Monster)
end

function Monster:setState(s)
	if self.state ~= s then
		self.state = s
		self.root:SetAttribute("State", s)
		if s == "chase" then
			self.hooks.event("Spotted", self.pos)
		end
	end
end

-- кого з гравців вона вполювала найменше: до нього й черга
function Monster:turn(targets)
	local best, low = nil, math.huge
	for _, t in targets do
		local h = (self.heat[t.id] or 0) + math.random() * 4
		if h < low then
			best, low = t, h
		end
	end
	return best
end

-- на кого кинутися з тих, кого видно. Тримається своєї жертви, але не довше за Hunt секунд
function Monster:choose(targets)
	local best, bestD, bestScore = nil, math.huge, math.huge
	local own, ownD
	for _, t in targets do
		local seen = if self.enraged then not t.hidden else self:canSee(t)
		if seen then
			local d = (t.pos - self.pos).Magnitude
			if self.state == "chase" and t.id == self.target then
				own, ownD = t, d
			else
				local score = d + (self.heat[t.id] or 0) * 2
				if score < bestScore then
					best, bestD, bestScore = t, d, score
				end
			end
		end
	end
	if own and not (best and (self.hunt >= self.diff.Hunt or bestD < ownD * 0.35)) then
		return own, ownD
	end
	return best, bestD
end

-- набридло: плаче й іде в інший кінець лікарні
function Monster:leave()
	self.hooks.event("Leave", self.pos)
	self.goal, self.path, self.target, self.pullFrom = nil, nil, nil, nil
	self.alert, self.hunt = 0, 0
	self.blindUntil = self.now + 9
	self.calmUntil = self.now + Config.RestAfterLost * self.diff.Rest
	self:setState("patrol")
end

function Monster:canSee(t)
	if t.hidden or self.now < self.blindUntil then
		return false
	end
	local to = Vector3.new(t.pos.X - self.pos.X, 0, t.pos.Z - self.pos.Z)
	local dist = to.Magnitude
	local range = if t.light then Config.SightLight elseif t.mode == "crouch" then Config.SightCrouch else Config.SightDark
	if dist > range * self.diff.Sight then
		return false
	end
	if dist > 9 and self.state ~= "chase" and to.Unit:Dot(self.dir) < 0.15 then
		return false -- за спиною не бачить
	end
	return self.nav:los(self.pos, t.pos)
end

-- шум: біг, вентилі, помилковий код...
function Monster:hear(pos, radius)
	if self.state == "chase" or self.state == "alert" or self.now < self.restUntil or self.now < self.blindUntil then
		return
	end
	if (pos - self.pos).Magnitude <= radius * self.diff.Sight then
		self.goal = pos
		self.path = nil
		self:setState("investigate")
	end
end

-- рух до точки; повертає true, коли дійшла (або шляху немає)
function Monster:moveTo(goal, speed, dt)
	local flat = Vector3.new(goal.X, 0, goal.Z)
	local gap = flat - self.pos
	if gap.Magnitude < 0.6 then
		return true
	end
	local waypoint
	if gap.Magnitude < 16 and self.nav:los(self.pos, flat) and self.nav:clear(self.pos, flat, 0.6) then
		waypoint = flat
	else
		if not self.path or self.now >= self.repathAt or (self.pathGoal - flat).Magnitude > CELL_REPATH then
			self.path = self.nav:path(self.pos, flat)
			self.pathGoal = flat
			self.repathAt = self.now + 1.2
			if not self.path then
				return true
			end
		end
		-- зрізаємо кути: беремо найдальшу точку, до якої можна пройти прямо
		local path = self.path
		while #path > 1 and self.nav:clear(self.pos, path[2], 1.5) do
			table.remove(path, 1)
		end
		waypoint = path[1]
		if (waypoint - self.pos).Magnitude < 0.6 then
			table.remove(path, 1)
			if #path == 0 then
				self.path = nil
				return (flat - self.pos).Magnitude < MapData.CELL
			end
			waypoint = path[1]
			if (waypoint - self.pos).Magnitude > MapData.CELL * 2 then
				-- сходи: вона вже на іншому поверсі
				self.hooks.event("Stairs", self.pos)
				self.pos = waypoint
				self.hooks.event("Stairs", self.pos)
				return false
			end
		end
	end
	local d = waypoint - self.pos
	local step = math.min(d.Magnitude, speed * dt)
	if d.Magnitude > 0.01 then
		self.pos += d.Unit * step
		self.dir = d.Unit
	end
	return false
end

function Monster:pickPatrol(targets)
	-- частіше блукає десь неподалік від гравців, щоб було напружено
	if #targets > 0 and self.now > self.calmUntil and math.random() < self.diff.Near then
		local t = self:turn(targets)
		local p = self.nav:randomNear(t.pos, 6, 15)
		if p and self.nav:path(self.pos, p) then
			return p
		end
	end
	for _ = 1, 12 do
		local r = MapData.Rooms[math.random(#MapData.Rooms)]
		-- здебільшого тримається того поверху, де є люди
		if #targets > 0 and math.random() < 0.45 then
			local _, ty = Nav.toCell(targets[math.random(#targets)].pos)
			if Nav.floorAt(ty) ~= Nav.floorAt(r.y) then
				continue
			end
		end
		local p = Nav.toWorld(r.x + r.w // 2, r.y + r.h // 2)
		local close = false
		for _, t in targets do
			close = close or (t.pos - p).Magnitude < 48
		end
		-- дає людям спокійно пошукати: здебільшого обходить їхні кімнати
		local avoid = if self.now < self.calmUntil then 1 else self.diff.Avoid -- загубила слід: іде геть
		if not (close and math.random() < avoid) and self.nav:path(self.pos, p) then
			return p
		end
	end
	return self.pos
end

function Monster:retreat(targets)
	-- після удару зникає в найдальшій кімнаті
	local best, bestD = nil, -1
	for _, r in MapData.Rooms do
		local p = Nav.toWorld(r.x + r.w // 2, r.y + r.h // 2)
		local near = math.huge
		for _, t in targets do
			near = math.min(near, (t.pos - p).Magnitude)
		end
		near = math.min(near, (START_POS - p).Magnitude * 1.2)
		if near > bestD and self.nav:path(START_POS, p) then
			best, bestD = p, near
		end
	end
	if best then
		self.pos = best
	end
	self.path, self.goal, self.target, self.pullFrom = nil, nil, nil, nil
	self.restUntil = self.now + (if self.enraged then 3 else Config.RestAfterCatch * self.diff.Rest)
	self.alert, self.hunt = 0, 0
	self:setState("patrol")
end

function Monster:step(dt)
	self.now += dt
	local targets = self.hooks.targets()

	if self.now >= self.restUntil and #targets > 0 then
		-- 1. Кого бачимо?
		local seen, seenD = self:choose(targets)
		-- спершу придивляється: є час погасити світло, присісти або втекти
		local sure = self.enraged or self.state == "chase"
		if seen and not sure then
			self.alert += dt / self.diff.Reaction * (if seenD < 9 then 4 elseif seenD < 18 then 1.6 else 1)
			sure = self.alert >= 1
			if not sure then
				self.lastPos = seen.pos
				local to = Vector3.new(seen.pos.X - self.pos.X, 0, seen.pos.Z - self.pos.Z)
				if to.Magnitude > 0.5 then
					self.dir = to.Unit
				end
				if self.state ~= "alert" then
					self:setState("alert")
					self.hooks.event("Alert", self.pos)
				end
			end
		elseif not seen then
			self.alert = math.max(0, self.alert - dt * 0.5)
			if self.state == "alert" and self.alert <= 0 then
				-- «здалося»: повільно йде перевірити те місце
				self.goal, self.path = self.lastPos, nil
				self:setState("investigate")
			end
		end
		if seen and sure then
			self.alert = 1
			if self.state ~= "chase" or self.target ~= seen.id then
				if self.state == "chase" then
					self.hooks.event("Spotted", self.pos) -- кинулася на іншого
				end
				self.hunt = 0
			end
			self.target = seen.id
			self.lastSeen = self.now
			self.lastPos = seen.pos
			self.pullFrom = nil
			self:setState("chase")
		elseif self.state == "chase" then
			-- 2. Жертва щойно залізла в шафу на очах — вона знає
			for _, t in targets do
				if t.id == self.target and t.hidden and not self.pullFrom then
					local near = (t.closetOut - self.pos).Magnitude < 16
					self.lastPos = t.closetOut
					if self.diff.PullOut and near and self.now - self.lastSeen < 0.9 then
						self.pullFrom = t.closetOut
					else
						-- шафа рятує: підійде, постоїть, подихає крізь щілини — і піде
						self.alert = 0
						self.goal, self.path = t.closetOut, nil
						self:setState("investigate")
					end
					break
				end
			end
			if self.state == "chase" and not self.pullFrom and self.now - self.lastSeen > self.diff.Lose then
				self.searchUntil = self.now + 11
				self.goal = nil
				self:setState("search")
			end
		end

		-- 3. Дія
		local chaseSpeed = (if self.enraged then Config.FinalSpeed else Config.ChaseSpeed + self.speedBonus) * self.diff.Speed
		if self.state == "chase" then
			self.hunt += dt
			if self.target then
				self.heat[self.target] = (self.heat[self.target] or 0) + dt
			end
			if self.diff.Tires and not self.enraged and self.hunt > self.diff.Hunt + 0.3 then -- іншого поруч не знайшлося
				self:leave()
				targets = {} -- цього кроку вже нікого не ловить
			end
		end
		if self.state == "chase" then
			local current
			for _, t in targets do
				if t.id == self.target then
					current = t
				end
			end
			-- перші секунди після втрати з очей ще «чує» жертву
			if current and not current.hidden and self.now - self.lastSeen < 1.2 then
				self.lastPos = current.pos
			end
			local arrived = self:moveTo(self.lastPos, chaseSpeed, dt)
			if current then
				local d = Vector3.new(current.pos.X - self.pos.X, 0, current.pos.Z - self.pos.Z).Magnitude
				if (not current.hidden and d < Config.CatchDistance and self.nav:los(self.pos, current.pos))
					or (current.hidden and self.pullFrom and d < 6)
				then
					self.heat[current.id] = (self.heat[current.id] or 0) + 20
					self.hooks.catch(current)
					self.hooks.event("Leave", self.pos)
					self:retreat(self.hooks.targets())
				elseif self.pullFrom and not current.hidden then
					self.pullFrom = nil
				elseif arrived and self.pullFrom then
					self.pullFrom = nil
				end
			else
				self.searchUntil = self.now + 5
				self.pullFrom = nil
				self:setState("search")
			end
		elseif self.state == "alert" then
			self.path = nil -- стоїть і дивиться
		elseif self.state == "investigate" then
			if self:moveTo(self.goal, Config.InvestigateSpeed, dt) then
				self.lastPos = self.pos
				self.goal = nil
				self.searchUntil = self.now + 7
				self:setState("search")
			end
		elseif self.state == "search" then
			if not self.goal or self:moveTo(self.goal, Config.InvestigateSpeed, dt) then
				self.goal = self.nav:randomNear(self.lastPos or self.pos, 1, 5)
				if self.goal and not self.nav:path(self.pos, self.goal) then
					self.goal = nil
				end
			end
			if self.now > self.searchUntil then
				-- нікого не знайшла: на якийсь час лишає гравців у спокої
				self:leave()
			end
		else
			if not self.goal or self:moveTo(self.goal, Config.PatrolSpeed + self.speedBonus, dt) then
				self.goal = self:pickPatrol(targets)
			end
		end
	end

	if self.now >= self.sendAt then
		self.sendAt = self.now + 0.05
		self.root.CFrame = CFrame.lookAt(self.pos, self.pos + self.dir)
	end
end

return Monster
