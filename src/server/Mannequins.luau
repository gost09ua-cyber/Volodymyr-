--!nonstrict
-- Манекени: завмирають, коли на них дивляться. Відвернувся — вони вже ближче.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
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

function Mannequins.new(nav, parent, hooks)
	local self = setmetatable({ nav = nav, hooks = hooks, list = {}, now = 0, tick = 0 }, Mannequins)
	for i = 1, Config.MannequinCount do
		local pos = Nav.toWorld(HOME.x + i, HOME.y + 1)
		local model, root = Props.mannequin(parent, CFrame.new(pos), true)
		self.list[i] = { model = model, root = root, home = pos, pos = pos, rest = 0, moving = false }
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
	local targets = self.hooks.targets()
	for _, m in self.list do
		local watched, best, bestD = false, nil, 85
		for _, t in targets do
			local to = Vector3.new(m.pos.X - t.pos.X, 0, m.pos.Z - t.pos.Z)
			local d = to.Magnitude
			if d < 95 and self.nav:los(t.pos, m.pos) and (d < 0.1 or to.Unit:Dot(t.look) > 0.42) then
				watched = true
			end
			local cx, cy = Nav.toCell(t.pos)
			local room = Nav.roomAt(cx, cy)
			-- полюють лише в третій зоні
			if not t.hidden and d < bestD and room and room.zone == 3 then
				best, bestD = t, d
			end
		end
		if best and not watched and self.now > m.rest then
			local goal = best.pos
			if not self.nav:los(m.pos, goal) then
				local path = self.nav:path(m.pos, goal)
				goal = path and (path[3] or path[2]) or m.pos
				if path and path[2] and not self.nav:clear(m.pos, goal, 1.2) then
					goal = if self.nav:clear(m.pos, path[2], 1.2) then path[2] else path[1]
				end
			end
			local d = Vector3.new(goal.X - m.pos.X, 0, goal.Z - m.pos.Z)
			if d.Magnitude > 0.1 then
				m.pos += d.Unit * math.min(d.Magnitude, Config.MannequinSpeed * dt)
			end
			local face = Vector3.new(best.pos.X - m.pos.X, 0, best.pos.Z - m.pos.Z)
			if face.Magnitude > 0.1 then
				m.root.CFrame = CFrame.lookAt(m.pos, m.pos + face) * CFrame.new(0, 0.2, 0)
			end
			if not m.moving then
				m.moving = true
				self.hooks.event("Mannequin", m.pos)
			end
			if face.Magnitude < 3.6 and self.nav:los(m.pos, best.pos) then
				self.hooks.catch(best)
				m.pos = m.home
				m.rest = self.now + 45
				m.root.CFrame = CFrame.new(m.pos + Vector3.new(0, 0.2, 0))
			end
		else
			m.moving = false
		end
	end
end

return Mannequins
