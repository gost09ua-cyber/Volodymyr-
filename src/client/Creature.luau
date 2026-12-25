--!nonstrict
-- Тіло «Її»: висока, худа, довгі руки, чорне волосся, роззявлений рот. Анімація рахується кодом.
local Creature = {}
Creature.__index = Creature

local C, M = Color3.fromRGB, Enum.Material
local A = CFrame.Angles

local PALETTES = {
	nurse = { skin = C(46, 42, 36), cloth = C(40, 38, 33), hair = C(12, 10, 10), stain = C(74, 18, 14), eye = C(255, 236, 200) },
	shadow = { skin = C(0, 0, 0), cloth = C(0, 0, 0), hair = C(0, 0, 0), stain = C(60, 0, 0), eye = C(255, 40, 30) },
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
		p.Material = if style == "shadow" then M.Neon else material or M.SmoothPlastic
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

	-- тулуб і рвана сукня
	add("torso", Vector3.new(1.7, 1.5, 0.9), CFrame.new(0, 2, 0), pal.cloth)
	add("torso", Vector3.new(1.25, 1.3, 0.75), CFrame.new(0, 0.7, 0), pal.cloth)
	add("torso", Vector3.new(1.1, 1, 0.05), CFrame.new(0.2, 1.7, -0.47), pal.stain)
	add("torso", Vector3.new(1.6, 1.6, 1.2), CFrame.new(0, -0.6, 0), pal.cloth)
	for i = -1, 1 do
		add("torso", Vector3.new(0.5, 1.3, 0.1), CFrame.new(i * 0.55, -1.8 - math.abs(i) * 0.25, -0.5) * A(0.1, 0, i * 0.08), pal.cloth)
		add("torso", Vector3.new(0.5, 1.5, 0.1), CFrame.new(i * 0.55, -1.8, 0.5) * A(-0.1, 0, i * 0.08), pal.cloth)
	end
	add("torso", Vector3.new(0.4, 0.9, 0.4), CFrame.new(0, 3.1, -0.1), pal.skin)
	-- голова
	add("head", Vector3.new(1.35, 1.75, 1.4), CFrame.new(0, 0.75, 0), pal.skin, nil, S)
	add("jaw", Vector3.new(1, 0.95, 1.05), CFrame.new(0, 0, -0.18), pal.skin, nil, S)
	self.mouthIndex = #self.parts + 1
	add("head", Vector3.new(0.72, 1, 0.45), CFrame.new(0, 0.16, -0.6), C(4, 0, 0), nil, S)
	-- криві гнилі зуби різної довжини
	for i = -3, 3 do
		local long = 0.13 + (i * i * 5 % 7) * 0.025
		add("head", Vector3.new(0.055, long, 0.06), CFrame.new(i * 0.085, 0.56 - long / 2, -0.74 + math.abs(i) * 0.03) * A(0, 0, (i % 3 - 1) * 0.16), C(84, 72, 44))
		add("jaw", Vector3.new(0.055, long, 0.06), CFrame.new(i * 0.085, 0.06 + long / 2, -0.66 + math.abs(i) * 0.03) * A(0, 0, (i % 2) * 0.2 - 0.1), C(76, 64, 40))
	end
	for _, x in { -0.3, 0.3 } do
		add("head", Vector3.new(0.46, 0.5, 0.3), CFrame.new(x, 1, -0.56), C(2, 0, 0), nil, S)
		add("head", Vector3.new(0.075, 0.075, 0.08), CFrame.new(x, 1, -0.7), pal.eye, M.Neon, S)
		-- кров тече з очей
		add("head", Vector3.new(0.13, 0.95, 0.16), CFrame.new(x * 1.05, 0.5, -0.58) * A(-0.22, 0, x * 0.3), pal.stain, nil, S)
		add("head", Vector3.new(0.07, 0.7, 0.12), CFrame.new(x * 0.6, 0.6, -0.65) * A(-0.12, 0, 0), pal.stain, nil, S)
	end
	-- волосся
	add("head", Vector3.new(1.5, 1.2, 1.5), CFrame.new(0, 1.2, 0.18), pal.hair, nil, S)
	for i = 0, 8 do
		local a = math.pi * (i / 8) -- від вуха до вуха через потилицю
		local len = 2 + (i % 3) * 0.6
		add("hair", Vector3.new(0.34, len, 0.12), CFrame.new(math.cos(a) * 0.72, 1 - len / 2, math.sin(a) * 0.62 - 0.05), pal.hair)
	end
	add("hair", Vector3.new(0.16, 1.6, 0.08), CFrame.new(-0.34, 0.6, -0.76), pal.hair)
	-- руки
	for _, s in { "L", "R" } do
		add("upper" .. s, Vector3.new(0.4, 2.3, 0.4), CFrame.new(0, -1.1, 0), pal.skin)
		add("fore" .. s, Vector3.new(0.32, 2.5, 0.32), CFrame.new(0, -1.2, 0), pal.skin)
		add("fore" .. s, Vector3.new(0.5, 0.6, 0.3), CFrame.new(0, -2.6, 0), pal.skin)
		for i = -1, 1 do
			add("fore" .. s, Vector3.new(0.1, 1.1, 0.1), CFrame.new(i * 0.19, -3.3, -0.1) * A(0.2, 0, i * 0.12), C(24, 18, 16))
		end
		add("thigh" .. s, Vector3.new(0.5, 2.3, 0.5), CFrame.new(0, -1.1, 0), pal.skin)
		add("shin" .. s, Vector3.new(0.38, 2.2, 0.38), CFrame.new(0, -1.05, 0), pal.skin)
		add("shin" .. s, Vector3.new(0.45, 0.25, 1), CFrame.new(0, -2.1, -0.25), pal.skin)
	end
	self.count = #self.parts
	self.J = {}
	self:pose(CFrame.new(0, -500, 0), 0, 0, "idle")
	model.Parent = parent or workspace
	return self
end

-- moved: скільки стадів пройдено за кадр; mood: idle | walk | chase | reach
function Creature:pose(root, dt, moved, mood)
	self.phase += moved * 0.62
	self.time = (self.time or 0) + dt
	local t, ph, J = self.time, self.phase, self.J
	local chase = mood == "chase" or mood == "reach"
	local swing = math.sin(ph)
	local amp = if moved > 0.001 then (if chase then 0.85 else 0.5) else 0
	-- різкі посмикування голови
	local twitch = if math.noise(t * 2.3, 7.1) > 0.28 then math.noise(t * 23, 3.3) * 1.3 else 0
	local lean = if chase then -0.42 else -0.16
	local bob = math.abs(math.cos(ph)) * 0.18 * amp

	local hips = root * CFrame.new(0, 4.3 + bob, 0)
	local torso = hips * A(lean + math.sin(t * 1.4) * 0.03, swing * 0.12 * amp, math.sin(t * 0.9) * 0.04)
	J.torso = torso
	local head = torso * CFrame.new(0, 3.4, -0.15) * A(-lean + twitch * 0.35, math.sin(t * 0.7) * 0.2 + twitch, 0.22 + twitch * 0.8) * A(self.headPitch or 0, 0, 0)
	J.head = head
	J.jaw = head * CFrame.new(0, -0.05 - self.jaw * 0.3, 0) * A(-self.jaw * 0.5, 0, 0)
	J.hair = head * A(math.sin(t * 1.7) * 0.05, 0, math.sin(t * 1.1) * 0.05)
	for s, side in { L = -1, R = 1 } do
		local sw = swing * side
		local shoulder = torso * CFrame.new(side * 1.02, 2.6, 0)
		if chase then
			-- тягне руки вперед
			local r = if mood == "reach" then 1.75 else 1.25
			J["upper" .. s] = shoulder * A(r + sw * 0.35, 0, side * 0.12)
			J["fore" .. s] = J["upper" .. s] * CFrame.new(0, -2.25, 0) * A(0.35 + math.sin(t * 9 + side) * 0.12, 0, 0)
		else
			J["upper" .. s] = shoulder * A(-sw * 0.5 * amp - lean, 0, side * 0.1)
			J["fore" .. s] = J["upper" .. s] * CFrame.new(0, -2.25, 0) * A(0.25 + math.sin(t * 2 + side) * 0.06, 0, 0)
		end
		local leg = hips * CFrame.new(side * 0.42, 0, 0) * A(sw * amp, 0, 0)
		J["thigh" .. s] = leg
		J["shin" .. s] = leg * CFrame.new(0, -2.2, 0) * A(-math.max(0, math.cos(ph) * side) * amp * 1.1 - 0.05, 0, 0)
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
