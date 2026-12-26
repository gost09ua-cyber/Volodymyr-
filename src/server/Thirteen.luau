--!nonstrict
-- ТРИНАДЦЯТИЙ: друга небезпека на «СТРАШНО» й «КОШМАРІ». Уся його вдача — в Config.Difficulty[…].Thirteen.
-- Газ тримав його вві сні: прокидається, коли перекрито всі вентилі, а коли Віра ламає генератор, засинає знову.
-- Очима його не видно, лише крізь стару камеру, і проганяє його теж лише вона: тримай у кадрі, доки не зникне.
-- Іде повільно, просто до жертви. Шафа не рятує, зате від нього можна піти: довго він не ходить.
-- Поруч із Вірою не з'являється: вона двадцять років стерегла, щоб він не вийшов.
-- Сервер рухає лише невидиму точку; тіло, шурхіт плівки й сліди показує кожен клієнт (client/Thirteen).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Nav = require(ReplicatedStorage.Shared.Nav)
local Monster = require(script.Parent.Monster)

local FLAT = Vector3.new(1, 0, 1)
local SEE = 50 -- звідки камера ще бере його
local FRAME = 0.82 -- наскільки рівно треба тримати камеру (1 = просто на нього)
local TOUCH = 4.2 -- так близько вже торкається
local GUARD, FLEE = 62, 40 -- не приходить, якщо Віра ближче; іде геть, якщо вона підійшла
local DOOR, KNOCK, WAIT = 9, 4, 2.5 -- перед шафою: де стає, скільки чекає і скільки дає тому, хто вийшов

local Thirteen = {}
Thirteen.__index = Thirteen
Thirteen.moveTo = Monster.moveTo -- ходить тими самими коридорами, що й вона

-- hooks: targets() — як у Віри; vira() — вона сама або nil; awake() — чи він зараз не спить;
-- touch(target) — торкнувся; first() — прийшов уперше за гру
function Thirteen.new(nav, root, hooks, set, party)
	return setmetatable({
		nav = nav,
		root = root,
		hooks = hooks,
		set = set,
		pace = 1 / (1 + 0.12 * (party - 1)), -- до великої команди ходить частіше
		pos = root.Position * FLAT,
		dir = Vector3.new(0, 0, 1),
		now = 0,
		tick = 0,
		nextAt = nil, -- коли прийде; nil — спить
		prey = nil, -- до кого зараз іде
		visits = {}, -- гравець -> скільки разів до нього вже приходив
		bars = {}, -- кому зараз видно смужку зйомки
	}, Thirteen)
end

local function floorOf(pos)
	return Nav.floorAt((select(2, Nav.toCell(pos))))
end

-- з'явитися: до того, хто найдалі від друзів, і з місця, якого він не бачить
function Thirteen:come(targets)
	local vira = self.hooks.vira()
	local function guarded(pos)
		return vira ~= nil and (vira.pos - pos).Magnitude < GUARD
	end
	local prey, best = nil, -math.huge
	for _, t in targets do
		if not guarded(t.pos) and not (vira and vira.state == "chase" and vira.target == t.id) then
			local alone = 60
			for _, o in targets do
				if o ~= t then
					alone = math.min(alone, (o.pos - t.pos).Magnitude)
				end
			end
			local score = alone - (self.visits[t.id] or 0) * 40 + math.random() * 10
			if score > best then
				prey, best = t, score
			end
		end
	end
	if not prey then
		return false
	end
	for try = 1, 16 do
		local p = self.nav:randomNear(prey.pos, 6, 10)
		if p and floorOf(p) == floorOf(prey.pos) and not guarded(p) and (try > 10 or not self.nav:los(p, prey.pos)) then
			local path = self.nav:path(p, prey.pos)
			if path and #path <= 15 then
				if not next(self.visits) then
					self.hooks.first()
				end
				self.visits[prey.id] = (self.visits[prey.id] or 0) + 1
				self.prey, self.pos, self.path = prey.id, p, nil
				self.shot, self.knock, self.waitUntil, self.leaveAt = 0, 0, 0, self.now + self.set.Stay
				self.root.CFrame = CFrame.new(p)
				self.root:SetAttribute("State", "come")
				return true
			end
		end
	end
	return false
end

-- state: "gone" — його прогнала камера; nil — просто пішов
function Thirteen:leave(state)
	if self.prey then
		self.prey = nil
		local every = self.set.Every
		self.nextAt = self.now + (every[1] + math.random() * (every[2] - every[1])) * self.pace
		self.root:SetAttribute("State", state)
		self:showBars({})
	end
end

-- смужка у видошукачі: лише в тих, хто тримає його в кадрі
function Thirteen:showBars(seen)
	for player in self.bars do
		if not seen[player] then
			player:SetAttribute("Shot", nil)
		end
	end
	for player in seen do
		local value = math.ceil(self.shot / self.set.Film * 20) / 20
		if player:GetAttribute("Shot") ~= value then
			player:SetAttribute("Shot", value)
		end
	end
	self.bars = seen
end

function Thirteen:filmed(t)
	local to, look = (self.pos - t.pos) * FLAT, t.look * FLAT
	if not t.rec.film or t.hidden or to.Magnitude > SEE then
		return false
	end
	return (to.Magnitude < 3 or (look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) > FRAME)) and self.nav:los(t.pos, self.pos)
end

function Thirteen:step(dt)
	self.now += dt
	self.tick += dt
	if self.tick < 0.1 then
		return
	end
	dt, self.tick = self.tick, 0
	if not self.hooks.awake() then
		self:leave()
		self.nextAt = nil
		return
	end
	self.nextAt = self.nextAt or self.now + self.set.First
	local targets = self.hooks.targets()
	if not self.prey then
		if self.now >= self.nextAt and not self:come(targets) then
			self.nextAt = self.now + 5 -- зараз не час: Віра поруч або ніде стати
		end
		return
	end

	local prey
	for _, t in targets do
		if t.id == self.prey then
			prey = t
		end
	end
	local vira = self.hooks.vira()
	local scared = vira and prey and math.min((vira.pos - self.pos).Magnitude, (vira.pos - prey.pos).Magnitude) < FLEE
	if not prey or scared or self.now > self.leaveAt or floorOf(prey.pos) ~= floorOf(self.pos) then
		self:leave()
		return
	end

	-- скільки камер тримає його в кадрі: кілька друзів проганяють швидше
	local seen, cameras = {}, 0
	for _, t in targets do
		if self:filmed(t) then
			seen[t.id] = true
			cameras += 1
		end
	end
	self.shot = math.max(0, self.shot + (if cameras > 0 then cameras else -0.5) * dt)
	if self.shot >= self.set.Film then
		self:leave("gone")
		return
	end
	self:showBars(seen)

	local goal = if prey.hidden then prey.closetOut else prey.pos
	local close = (goal - self.pos).Magnitude
	local sees = self.nav:los(self.pos, goal)
	if prey.hidden and close < DOOR and sees then
		-- стоїть перед шафою і слухає, чи дихаєш
		self.knock += dt
		if self.knock >= KNOCK then
			self:leave()
			self.hooks.touch(prey)
			return
		end
	else
		if self.knock > 0 then
			self.knock, self.waitUntil = 0, self.now + WAIT -- вийшов до нього сам: є мить, щоб підняти камеру
		end
		if self.now >= self.waitUntil then
			self:moveTo(goal, self.set.Speed * (if cameras > 0 then 0.5 else 1), dt)
			if not prey.hidden and sees and close < TOUCH then
				self:leave()
				self.hooks.touch(prey)
				return
			end
		end
	end
	local face = (prey.pos - self.pos) * FLAT
	self.root.CFrame = CFrame.lookAt(self.pos, self.pos + (if sees and face.Magnitude > 0.1 then face else self.dir))
end

return Thirteen
