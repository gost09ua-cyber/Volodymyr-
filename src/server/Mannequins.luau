--!nonstrict
-- Манекени: завмирають, коли на них дивляться. Відвернувся — вони вже ближче.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Nav = require(ReplicatedStorage.Shared.Nav)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Props = require(script.Parent.Props)

local Mannequins = {}
Mannequins.__index = Mannequins

local HOME
for _, r in MapData.Rooms do
	if r.kind == "dolls" then
		HOME = r
	end
end

-- doll — характер манекенів із Config.Difficulty[…].Doll
function Mannequins.new(nav, parent, hooks, count, doll)
	local self = setmetatable({ nav = nav, hooks = hooks, doll = doll, list = {}, now = 0, tick = 0, restUntil = 0 }, Mannequins)
	for i = 1, count do
		local pos = Nav.toWorld(HOME.x + i, HOME.y + 1)
		local model, root, setPose = Props.mannequin(parent, CFrame.new(pos), true)
		model.Name = "LiveMannequin"
		setPose(i)
		self.list[i] = { model = model, root = root, setPose = setPose, stride = 0, pose = i, home = pos, pos = pos, unseen = 0, close = 0, moving = false }
	end
	return self
end

function Mannequins:step(dt)
	self.now += dt
	self.tick += dt
	if self.tick < 0.1 then
		return
	end
	dt, self.tick = self.tick, 0
	local targets, doll = self.hooks.targets(), self.doll
	-- іде лише один, найближчий: від кількох одразу не вбережешся
	local mover, prey, preyD = nil, nil, doll.Range
	for _, m in self.list do
		local watched = false
		local best, bestD = nil, math.huge
		for _, t in targets do
			local to = Vector3.new(m.pos.X - t.pos.X, 0, m.pos.Z - t.pos.Z)
			local d = to.Magnitude
			if d < 95 and self.nav:los(t.pos, m.pos) and (d < 0.1 or to.Unit:Dot(t.look) > 0.3) then
				watched = true
			end
			local cx, cy = Nav.toCell(t.pos)
			local room = Nav.roomAt(cx, cy)
			-- полюють лише в третій зоні й не чіпають того, хто саме порпається в шухляді
			if not t.hidden and not t.hands and d < bestD and room and room.zone == 3 then
				best, bestD = t, d
			end
		end
		if watched or not best then
			m.unseen, m.close = 0, 0
		else
			m.unseen += dt
		end
		if best and bestD < preyD and m.unseen >= doll.Wake then
			mover, prey, preyD = m, best, bestD
		end
	end
	for _, m in self.list do
		if m ~= mover or self.now < self.restUntil then
			m.moving, m.close = false, 0
			continue
		end
		local goal = prey.pos
		local sees = self.nav:los(m.pos, goal)
		-- підійшов упритул: стоїть за спиною й чекає. Обернешся — завмре, і все почнеться спочатку
		local waiting = sees and preyD < 7 and (not doll.Hurt or m.close < doll.Grace)
		if waiting then
			if m.close == 0 then
				m.setPose("grab") -- завмер із піднятими руками просто за спиною
				self.hooks.event("Mannequin", m.pos)
			end
			m.close += dt
		else
			if not sees then
				local path = self.nav:path(m.pos, goal)
				goal = path and (path[3] or path[2]) or m.pos
				if path and path[2] and not self.nav:clear(m.pos, goal, 1.2) then
					goal = if self.nav:clear(m.pos, path[2], 1.2) then path[2] else path[1]
				end
			end
			local d = Vector3.new(goal.X - m.pos.X, 0, goal.Z - m.pos.Z)
			if d.Magnitude > 0.1 then
				local step = math.min(d.Magnitude, doll.Speed * dt)
				m.pos += d.Unit * step
				-- кожні кілька кроків ламається в нову позу й клацає суглобами
				m.stride += step
				if m.stride > 3.4 then
					m.stride = 0
					m.pose += 1
					m.setPose(m.pose)
					self.hooks.event("DollStep", m.pos)
				end
			end
			if not m.moving then
				m.moving = true
				self.hooks.event("Mannequin", m.pos)
			end
		end
		local face = Vector3.new(prey.pos.X - m.pos.X, 0, prey.pos.Z - m.pos.Z)
		if face.Magnitude > 0.1 then
			m.root.CFrame = CFrame.lookAt(m.pos, m.pos + face) * CFrame.new(0, 0.2, 0)
		end
		if doll.Hurt and m.close >= doll.Grace and face.Magnitude < 3.6 and sees then
			self.hooks.catch(prey)
			-- після нападу всі вертаються на склад і надовго завмирають
			self.restUntil = self.now + doll.Rest
			for _, o in self.list do
				o.pos, o.unseen, o.close, o.moving = o.home, 0, 0, false
				o.root.CFrame = CFrame.new(o.pos + Vector3.new(0, 0.2, 0))
			end
			return
		end
	end
end

return Mannequins
