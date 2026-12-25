--!nonstrict
-- Тіло «Її»: виснажена медсестра з оголеними ребрами, розірваним до вух ротом і надто довгими руками.
-- Ходить згорбившись, смикаючись, а женеться навкарачки. Анімація рахується кодом.
local Creature = {}
Creature.__index = Creature

local C, M = Color3.fromRGB, Enum.Material
local A = CFrame.Angles

local PALETTES = {
	nurse = { skin = C(104, 98, 86), cloth = C(74, 70, 62), hair = C(9, 7, 7), stain = C(78, 8, 6), eye = C(196, 188, 160), tooth = C(150, 134, 92), dark = C(1, 0, 0), bruise = C(44, 26, 28) },
	shadow = { skin = C(0, 0, 0), cloth = C(0, 0, 0), hair = C(0, 0, 0), stain = C(40, 0, 0), eye = C(255, 40, 30), tooth = C(70, 6, 4), dark = C(0, 0, 0), bruise = C(0, 0, 0) },
}

function Creature.new(style, parent)
	local pal = PALETTES[style or "nurse"]
	local self = setmetatable({ parts = {}, cfs = {}, joints = {}, offs = {}, phase = 0, jaw = 0.25 }, Creature)
	local model = Instance.new("Model")
	model.Name = "Creature"
	self.model = model

	local function add(joint, size, off, color, material, mesh)
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Size = size
		p.Color = color
		-- чорний неон не відбиває світла: тінь лишається чорною навіть під ліхтариком
		-- порожнечі очей і рота теж: у них нічого не видно
		p.Material = if style == "shadow" or color == pal.dark then M.Neon
			else material or (if color == pal.skin then M.Leather elseif color == pal.hair then M.Fabric else M.SmoothPlastic)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if mesh then
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = mesh
			sm.Parent = p
		end
		p.Parent = model
		table.insert(self.parts, p)
		table.insert(self.joints, joint)
		table.insert(self.offs, off)
		return p
	end
	local S = Enum.MeshType.Sphere

	local V = Vector3.new
	-- тулуб: таз, запалий живіт, порожня грудна клітка з оголеними ребрами
	add("torso", V(1.2, 0.8, 0.75), CFrame.new(0, 0.1, 0), pal.cloth, nil, S)
	add("torso", V(0.72, 1.5, 0.5), CFrame.new(0, 0.95, 0.06), pal.skin, nil, S)
	add("torso", V(1.25, 1.9, 0.62), CFrame.new(0, 2.1, 0.02), pal.dark, nil, S)
	add("torso", V(0.14, 1.35, 0.12), CFrame.new(0, 2.15, -0.42), pal.skin)
	for i = 0, 4 do
		local y, w = 1.5 + i * 0.29, 0.62 + math.sin(i * 0.75) * 0.13
		for _, x in { -1, 1 } do
			add("torso", V(w, 0.1, 0.1), CFrame.new(x * w * 0.5, y - 0.05, -0.4) * A(0, x * -0.28, x * 0.22), pal.skin)
			add("torso", V(0.09, 0.1, 0.72), CFrame.new(x * w, y + 0.04, 0) * A(0.12, 0, 0), pal.skin)
		end
	end
	-- хребет випирає крізь спину
	for i = 0, 6 do
		add("torso", V(0.24, 0.3, 0.3), CFrame.new(0, 0.7 + i * 0.4, 0.42 + math.sin(i * 0.5) * 0.12), pal.skin, nil, S)
	end
	-- залишки халата: один бік зірвано, усе в крові
	add("torso", V(1.75, 0.42, 0.9), CFrame.new(0, 2.95, 0), pal.cloth, M.Fabric)
	add("torso", V(0.62, 2.3, 0.08), CFrame.new(-0.5, 1.9, -0.52) * A(0.04, 0.1, 0.05), pal.cloth, M.Fabric)
	add("torso", V(0.4, 1.7, 0.05), CFrame.new(-0.42, 1.7, -0.58) * A(0.04, 0.1, 0.05), pal.stain)
	add("torso", V(1.5, 1.5, 0.08), CFrame.new(0.05, 1.5, 0.62) * A(-0.05, 0, 0.04), pal.cloth, M.Fabric)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local len = 1.5 + (i * 7 % 5) * 0.32
		local x, z = math.sin(a) * 0.62, math.cos(a) * 0.46
		add("torso", V(0.42, len, 0.07), CFrame.new(x, -len / 2 + 0.15, z) * A(0, a, 0) * A(-0.1, 0, (i % 3 - 1) * 0.07), if i % 4 == 1 then pal.stain else pal.cloth, M.Fabric)
	end
	-- довга зламана шия
	for i = 0, 2 do
		add("torso", V(0.46 - i * 0.03, 0.46, 0.46), CFrame.new((i % 2) * 0.09 - 0.04, 3.1 + i * 0.27, -0.03 * i), pal.skin, nil, S)
	end
	add("torso", V(0.5, 0.07, 0.5), CFrame.new(0, 3.3, 0) * A(0.2, 0, 0.18), pal.stain)

	-- череп
	add("head", V(1.22, 1.6, 1.34), CFrame.new(0, 0.95, 0), pal.skin, nil, S)
	add("head", V(0.98, 1.1, 1.04), CFrame.new(0, 0.45, -0.1), pal.skin, nil, S)
	for _, x in { -1, 1 } do
		-- вилиці, синці, величезні порожні очниці з білою цяткою
		add("head", V(0.34, 0.24, 0.36), CFrame.new(x * 0.38, 0.66, -0.36) * A(0, 0, x * 0.4), pal.skin, nil, S)
		add("head", V(0.6, 0.78, 0.3), CFrame.new(x * 0.28, 1.04, -0.48) * A(0, 0, x * -0.18), pal.bruise, nil, S)
		add("head", V(0.46, 0.62, 0.3), CFrame.new(x * 0.28, 1.04, -0.54) * A(0, 0, x * -0.18), pal.dark, nil, S)
		add("head", V(0.06, 0.06, 0.06), CFrame.new(x * 0.25, 1.02, -0.7), pal.eye, M.Neon, S)
		add("head", V(0.09, 0.24, 0.1), CFrame.new(x * 0.07, 0.74, -0.6) * A(0, 0, x * -0.25), pal.dark, nil, S)
		-- чорне тече з очей до підборіддя
		add("head", V(0.12, 0.8, 0.12), CFrame.new(x * 0.3, 0.62, -0.545) * A(-0.1, 0, x * 0.05), pal.dark, nil, S)
		add("head", V(0.07, 0.6, 0.1), CFrame.new(x * 0.17, 0.62, -0.585) * A(-0.06, 0, 0), pal.stain, nil, S)
		-- рот розірвано до вух і грубо зшито
		add("head", V(0.62, 0.13, 0.12), CFrame.new(x * 0.5, 0.36, -0.36) * A(0, x * -0.95, x * 0.32), pal.stain)
		for k = 0, 2 do
			add("head", V(0.035, 0.26, 0.05), CFrame.new(x * (0.42 + k * 0.1), 0.33 + k * 0.07, -0.5 + k * 0.12) * A(0, x * -0.95, x * 0.32), pal.dark)
		end
	end
	-- паща
	add("head", V(0.84, 0.36, 0.4), CFrame.new(0, 0.44, -0.44), pal.stain, nil, S)
	add("head", V(0.76, 1.05, 0.5), CFrame.new(0, 0.08, -0.44), pal.dark, nil, S)
	add("jaw", V(0.92, 0.52, 0.95), CFrame.new(0, -0.32, -0.2), pal.skin, nil, S)
	add("jaw", V(0.6, 0.3, 0.3), CFrame.new(0, -0.2, -0.5), pal.stain, nil, S)
	add("jaw", V(0.34, 0.9, 0.06), CFrame.new(0.06, -0.72, -0.55) * A(0.1, 0, 0.05), pal.stain)
	for i = -4, 4 do
		local long = 0.2 + (i * i * 5 % 7) * 0.045
		local z = -0.66 + math.abs(i) * 0.045
		add("head", V(0.055, long, 0.055), CFrame.new(i * 0.083, 0.46 - long / 2, z) * A(0.08, 0, (i % 3 - 1) * 0.14), pal.tooth)
		if math.abs(i) < 4 then
			add("jaw", V(0.055, long * 0.9, 0.055), CFrame.new(i * 0.083, -0.16 + long * 0.45, z + 0.02) * A(-0.08, 0, (i % 2) * 0.22 - 0.1), pal.tooth)
		end
	end
	-- тріщина на лобі та зім'ята шапочка медсестри
	add("head", V(0.05, 0.5, 0.08), CFrame.new(0.14, 1.45, -0.52) * A(0.45, 0, 0.35), pal.stain, nil, S)
	add("head", V(1.02, 0.42, 0.46), CFrame.new(0.12, 1.86, -0.1) * A(0.2, 0.1, -0.2), pal.cloth, M.Fabric)
	add("head", V(0.3, 0.3, 0.05), CFrame.new(0.15, 1.88, -0.35) * A(0.2, 0.1, -0.2), pal.stain)
	-- мокре волосся: довге ззаду, рідкі пасма поверх обличчя
	add("head", V(1.36, 1.2, 1.4), CFrame.new(0, 1.24, 0.14), pal.hair, nil, S)
	for i = 0, 14 do
		local a = math.pi * (i / 14)
		local len = 2.5 + (i * 5 % 7) * 0.3
		add("hair", V(0.2, len, 0.1), CFrame.new(math.cos(a) * 0.66, 1.25 - len / 2, math.sin(a) * 0.62 - 0.08) * A(0, -a, math.cos(a) * 0.05), pal.hair)
	end
	for _, h in { { -0.56, 2.6 }, { -0.44, 1.7 }, { -0.3, 2.2 }, { 0.12, 1 }, { 0.47, 1.9 }, { 0.58, 2.5 } } do
		add("hair", V(0.07, h[2], 0.05), CFrame.new(h[1], 1.55 - h[2] / 2, -0.74 + math.abs(h[1]) * 0.35) * A(0, 0, h[1] * 0.08), pal.hair)
	end
	-- руки й ноги: самі кістки та суглоби
	for _, s in { "L", "R" } do
		add("upper" .. s, V(0.56, 0.56, 0.56), CFrame.new(0, 0, 0), pal.skin, nil, S)
		add("upper" .. s, V(0.3, 2.2, 0.32), CFrame.new(0, -1.1, 0), pal.skin)
		add("fore" .. s, V(0.42, 0.46, 0.46), CFrame.new(0, 0, 0), pal.skin, nil, S)
		add("fore" .. s, V(0.25, 1.3, 0.27), CFrame.new(0, -0.65, 0), pal.skin)
		add("fore" .. s, V(0.27, 1.3, 0.29), CFrame.new(0, -1.85, 0), pal.stain)
		add("hand" .. s, V(0.5, 0.62, 0.2), CFrame.new(0, -0.25, 0), pal.stain, nil, S)
		for i = -1.5, 1.5 do
			-- пальці з двох суглобів і чорні кігті
			local finger = CFrame.new(i * 0.13, -0.5, 0) * A(0.25, 0, i * 0.14)
			add("hand" .. s, V(0.085, 0.72, 0.09), finger * CFrame.new(0, -0.34, 0), pal.skin)
			add("hand" .. s, V(0.07, 0.66, 0.07), finger * CFrame.new(0, -0.68, 0) * A(-0.7, 0, 0) * CFrame.new(0, -0.3, 0), pal.dark)
		end
		add("thigh" .. s, V(0.36, 2.2, 0.4), CFrame.new(0, -1.1, 0), pal.skin)
		add("shin" .. s, V(0.44, 0.5, 0.48), CFrame.new(0, 0, -0.03), if s == "L" then pal.stain else pal.skin, nil, S)
		add("shin" .. s, V(0.26, 2, 0.3), CFrame.new(0, -1, 0), pal.skin)
		add("shin" .. s, V(0.4, 0.2, 1.05), CFrame.new(0, -2.05, -0.3), pal.skin)
	end
	self.count = #self.parts
	self.J = {}
	self:pose(CFrame.new(0, -500, 0), 0, 0, "idle")
	model.Parent = parent or workspace
	return self
end

local function mix(a, b, k)
	return a + (b - a) * k
end

-- moved: скільки стадів пройдено за кадр; mood: idle | walk | chase | reach
function Creature:pose(root, dt, moved, mood)
	self.phase += moved * 0.62
	self.time = (self.time or 0) + dt
	local t, J = self.time, self.J
	local reach = mood == "reach"
	-- crawl: 0 — іде згорбившись, 1 — мчить навкарачки
	local goal = if mood == "chase" then 1 else 0
	self.crawl = if self.crawl then self.crawl + (goal - self.crawl) * math.min(1, dt * 6) else goal
	local k = self.crawl
	-- коли крадеться, рухається ривками, як у зламаній кіноплівці
	local ph = mix(math.floor(self.phase * 2.5) / 2.5, self.phase, k)
	local jerk = math.floor(t * 11) / 11
	local swing = math.sin(ph)
	local amp = if moved > 0.001 then mix(0.5, 0.75, k) else 0
	-- різкі посмикування голови
	local twitch = if math.noise(jerk * 2.3, 7.1) > 0.24 then math.noise(jerk * 23, 3.3) * 1.5 else 0
	local lean = mix(if reach then -0.35 else -0.27, -1.18, k)
	local bob = math.abs(math.cos(ph)) * mix(0.18, 0.4, k) * amp

	local hips = root * CFrame.new(0, mix(4.3, 3.35, k) + bob, mix(0, 1.2, k))
	local torso = hips * A(lean + math.sin(t * 1.4) * 0.03, swing * 0.12 * amp, math.sin(t * 0.9) * 0.04 + swing * 0.1 * k * amp)
	J.torso = torso
	local tilt = mix(0.34, 0.12, k)
	local head = torso * CFrame.new(0, 3.62, -0.12) * A(-lean + twitch * 0.35, math.sin(t * 0.7) * 0.2 + twitch, tilt + twitch * 0.8) * A(self.headPitch or 0, 0, 0)
	J.head = head
	J.jaw = head * CFrame.new(0, -0.02 - self.jaw * 0.34, 0) * A(-self.jaw * 0.5, 0, 0)
	J.hair = head * A(math.sin(t * 1.7) * 0.05 + 0.5 * k, 0, math.sin(t * 1.1) * 0.05)
	for s, side in { L = -1, R = 1 } do
		local sw = swing * side
		local shake = math.noise(t * 9, side * 5) * 0.25
		local shoulder = torso * CFrame.new(side * 0.95, 2.75, 0)
		local up, elbow, spread, back
		if reach then
			-- тягне руки до обличчя
			up, elbow, spread, back = 1.75 + sw * 0.35, 0.35 + shake * 0.5, side * 0.12, 0
		else
			-- одна рука волочиться, друга піднята й перебирає пальцями
			local raised = if side == 1 then 0.75 else 0
			up = mix(-sw * 0.5 * amp - lean + raised * 0.5, -lean - sw * 0.75 * amp, k)
			elbow = mix(0.25 + raised * 1.2 + shake, 0.15, k)
			spread, back = side * mix(0.12, 0.85, k), side * mix(0, -0.8, k)
		end
		J["upper" .. s] = shoulder * A(up, 0, spread)
		J["fore" .. s] = J["upper" .. s] * CFrame.new(0, -2.25, 0) * A(elbow, 0, back)
		J["hand" .. s] = J["fore" .. s] * CFrame.new(0, -2.5, 0) * A(mix(0.2 + shake, 0.9, k), 0, 0)
		local leg = hips * CFrame.new(side * 0.42, 0, 0) * A(mix(sw * amp, 0.85 + sw * 0.7 * amp, k), 0, side * 0.3 * k)
		J["thigh" .. s] = leg
		J["shin" .. s] = leg * CFrame.new(0, -2.2, 0) * A(mix(-math.max(0, math.cos(ph) * side) * amp * 1.1 - 0.05, -1.3, k), 0, 0)
	end
	local cfs = self.cfs
	for i = 1, #self.parts do
		cfs[i] = J[self.joints[i]] * self.offs[i]
	end
	workspace:BulkMoveTo(self.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- поставити так, щоб обличчя опинилося в target (дивиться вздовж -Z цілі)
function Creature:faceAt(target, dt, mood)
	self:pose(CFrame.new(), dt, 0, mood or "reach")
	local rel = CFrame.new((self.J.head * CFrame.new(0, 0.7, 0)).Position)
	self:pose(target * rel:Inverse(), 0, 0, mood or "reach")
end

function Creature:setTransparency(v)
	for _, p in self.parts do
		p.Transparency = v
	end
end

function Creature:destroy()
	self.model:Destroy()
end

return Creature
