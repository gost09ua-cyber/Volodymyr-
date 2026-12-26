--!nonstrict
-- ТРИНАДЦЯТИЙ на екрані гравця. Очима його не видно: чути шурхіт кіноплівки, блимає ліхтарик, по краях екрана йде сніг,
-- а на підлозі самі з'являються мокрі сліди. Увімкнув камеру — і ось він: надто високий пацієнт, з головою в плівці, з біркою 13.
-- Куди він іде і скільки його вже знято, вирішує сервер (server/Thirteen).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapData = require(ReplicatedStorage.Shared.MapData)
local Nav = require(ReplicatedStorage.Shared.Nav)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local World = require(script.Parent.World)
local Controls = require(script.Parent.Controls)

local Thirteen = {}
local player = Players.LocalPlayer
local make = Fx.make
local C, V, A, M = Color3.fromRGB, Vector3.new, CFrame.Angles, Enum.Material
local HEAR = 60 -- звідки вже чути плівку
local FRAME = 1 / 9 -- рухається, як у старому кіно: дев'ять кадрів на секунду
local GROUND = 0.19 -- найвища підлога в лікарні: сліди лежать на ній, а не під нею
local HATCH = Nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y)

-- ===== тіло: пацієнт у довгій сорочці, з голови до рук обмотаний старою кіноплівкою. Вона й шурхотить =====
local SKIN, CLOTH, WET, FILM, HOLE = C(124, 114, 102), C(108, 108, 98), C(50, 47, 40), C(24, 17, 13), C(118, 110, 94)
local function newBody(close) -- close: побачимо впритул, тож плівка на голові дрібніша
	local model = Instance.new("Model")
	model.Name = "Thirteen"
	local parts, joints, offs, tape = {}, {}, {}, {}
	local function add(joint, size, off, color, round)
		local n = #parts + 1
		tape[n] = color == FILM or color == HOLE
		local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = not tape[n], Size = size, Color = color, Material = if tape[n] then M.SmoothPlastic elseif color == SKIN then M.Leather else M.Sand }, model)
		if round then
			make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
		end
		parts[n], joints[n], offs[n] = p, joint, off
		return p
	end
	-- шматок плівки з дірочками по краях
	local function strip(joint, off, w, h, fine)
		add(joint, V(w, h, 0.03), off, FILM)
		local holes: { number } = if fine then { -0.25, 0.25 } else { 0 }
		for _, y in { -1, 1 } do
			for _, x in holes do
				add(joint, V(w * (if fine then 0.22 else 0.3), 0.035, 0.036), off * CFrame.new(x * w, y * (h / 2 - 0.045), 0), HOLE)
			end
		end
	end
	-- виток плівки: навколо голови, руки чи тулуба
	local function coil(joint, off, rx, rz, h, n, fine)
		for i = 1, n do
			local a = i / n * math.pi * 2
			strip(joint, off * CFrame.new(math.sin(a) * rx, 0, math.cos(a) * rz) * A(0, a, 0), math.pi * (rx + rz) / n * 1.14, h, fine)
		end
	end
	-- сорочка: складки від шиї до колін, поділ мокрий
	add("trunk", V(1.1, 4.4, 0.62), CFrame.new(0, 3.9, 0), WET, true)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local side = V(math.sin(a), 0, math.cos(a))
		local out = if i % 2 == 0 then 1 else 0.88
		local top, hem = V(side.X * 0.6 * out, 5.8, side.Z * 0.32 * out), V(side.X * 0.76 * out, 1.95 - (i * 7 % 5) * 0.16, side.Z * 0.6 * out)
		local mid = top:Lerp(hem, 0.6 + (i * 3 % 4) * 0.05)
		for _, s in { { top, mid, CLOTH }, { mid, hem, WET } } do
			add("trunk", V(0.33, (s[1] - s[2]).Magnitude, 0.05), CFrame.lookAt((s[1] + s[2]) / 2, s[2], side) * A(math.pi / 2, (i % 2 * 2 - 1) * 0.42, 0), s[3])
		end
	end
	for _, s in { -1, 1 } do
		add("trunk", V(0.92, 0.12, 0.66), CFrame.new(s * 0.42, 5.92, 0) * A(0, 0, s * -0.45), CLOTH)
	end
	coil("trunk", CFrame.new(0, 4.9, 0) * A(0.1, 0, 0.5), 0.78, 0.5, 0.3, 9)
	coil("trunk", CFrame.new(0, 3.7, 0) * A(-0.1, 0, -0.34), 0.76, 0.56, 0.3, 9)
	add("trunk", V(0.32, 1.3, 0.34), CFrame.new(0, 6.25, -0.04) * A(0.12, 0, 0), SKIN, true)
	-- бирка на шиї: та, якої бракує на дошці в палаті 13
	local tag = add("trunk", V(0.62, 0.42, 0.04), CFrame.new(0.08, 5.35, -0.62) * A(0.1, 0, 0.14), C(168, 142, 96))
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Front, CanvasSize = Vector2.new(144, 98), LightInfluence = 1 }, tag)
	make("TextLabel", { Text = "13", BackgroundTransparency = 1, Font = Enum.Font.SpecialElite, TextScaled = true, TextColor3 = C(20, 10, 8), Size = UDim2.fromScale(1, 1) }, gui)
	-- голова: лише плівка, а між витками світяться очі
	add("head", V(0.9, 1.34, 1), CFrame.new(0, 0.7, 0), C(5, 4, 4), true).Material = M.SmoothPlastic
	for _, c in { { 0.16, 0.34, 0.38, 0.2, 0.16 }, { 0.4, 0.45, 0.5, -0.2, -0.24 }, { 0.58, 0.49, 0.55, 0.12, 0.1 }, { 0.98, 0.48, 0.54, 0.16, -0.16 }, { 1.12, 0.42, 0.48, -0.16, 0.3 }, { 1.28, 0.28, 0.33, 0.24, -0.1 } } do
		coil("head", CFrame.new(0, c[1], 0) * A(c[4], 0, c[5]), c[2], c[3], 0.27, if close then 14 else 8, close)
	end
	for _, x in { -1, 1 } do
		add("head", V(0.16, 0.12, 0.12), CFrame.new(x * 0.19, 0.86, -0.49), C(255, 250, 235), true).Material = M.Neon
	end
	-- руки нижче колін, теж у плівці, і босі ноги
	for side, s in { L = -1, R = 1 } do
		add("arm" .. side, V(0.4, 0.5, 0.42), CFrame.new(0, -0.05, 0), CLOTH, true)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			add("arm" .. side, V(0.27, 1.3 + (i * 5 % 3) * 0.13, 0.05), CFrame.new(math.sin(a) * 0.19, -0.6, math.cos(a) * 0.2) * A(0, a, 0) * A(-0.07, (i % 2 * 2 - 1) * 0.35, 0), CLOTH)
		end
		add("arm" .. side, V(0.18, 1.9, 0.2), CFrame.new(0, -0.95, 0), SKIN)
		add("fore" .. side, V(0.21, 0.24, 0.22), CFrame.new(0, 0, 0), SKIN, true)
		add("fore" .. side, V(0.17, 1.8, 0.19), CFrame.new(0, -0.9, 0), SKIN)
		for i = 0, 2 do
			coil("fore" .. side, CFrame.new(0, -0.6 - i * 0.42, 0) * A(0.3 * (i % 2 * 2 - 1), 0, 0.24 * s), 0.14, 0.15, 0.22, 5)
		end
		add("fore" .. side, V(0.34, 0.66, 0.14), CFrame.new(0, -2.04, 0), SKIN, true)
		-- пальці надто довгі: три фаланги й суглоби
		for i = -1.5, 1.5 do
			local tip = CFrame.new(i * 0.08, -2.26, 0) * A(0, 0, i * 0.1)
			for k, long in { 0.46, 0.4, 0.34 } do
				local w = 0.085 - k * 0.011
				add("fore" .. side, V(long, w, w), tip * CFrame.new(0, -long / 2, 0) * A(0, 0, math.pi / 2), SKIN).Shape = Enum.PartType.Cylinder
				tip *= CFrame.new(0, -long, 0) * A(if close then 0.17 else -0.17, 0, 0) -- close: згинаються до тебе, а не до себе
				add("fore" .. side, V(w, w, w) * 1.12, tip, SKIN).Shape = Enum.PartType.Ball
			end
		end
		add("leg" .. side, V(0.25, 2.6, 0.28), CFrame.new(0, -1.3, 0), SKIN)
		add("leg" .. side, V(0.34, 0.2, 0.95), CFrame.new(0, -2.62, -0.24), SKIN, true)
	end
	-- вільні кінці плівки: з голови й рук
	local ribbons = {}
	for i, r in { { "head", CFrame.new(0.44, 0.35, 0.1), 7 }, { "head", CFrame.new(-0.42, 0.5, 0.2), 8 }, { "head", CFrame.new(0.05, 0.1, 0.42), 6 }, { "foreL", CFrame.new(0, -1.6, 0.1), 3 }, { "foreR", CFrame.new(0, -1.6, 0.1), 4 } } do
		local names = {}
		for k = 1, r[3] do
			names[k] = `ribbon{i}_{k}`
			strip(names[k], A(0, 0, math.pi / 2), 0.48, 0.24)
		end
		ribbons[i] = { joint = r[1], at = r[2], names = names }
	end

	local J, cfs = {}, {}
	-- рука: де плече, куди тягнеться кисть і в який бік дивиться лікоть
	local function reach(side, from, to, elbow, front)
		local d = to - from
		local dir, len = d.Unit, math.clamp(d.Magnitude, 0.5, 3.68)
		local along = (len * len + 0.37) / (2 * len) -- 0.37 = 1.9² − 1.8²
		local mid = from + dir * along + (elbow - dir * elbow:Dot(dir)).Unit * math.sqrt(math.max(0, 3.61 - along * along))
		J["arm" .. side] = CFrame.lookAt(from, mid, front) * A(math.pi / 2, 0, 0)
		J["fore" .. side] = CFrame.lookAt(mid, from + dir * len, front) * A(math.pi / 2, 0, 0)
	end
	-- step — скільки пройшов; cover — 0..1: затуляє обличчя; burst — 0..1: плівка розлітається; grab — 0..1: закриває очі тобі
	local function pose(root, step, cover, t, burst, grab: number)
		local swing = math.sin(step) * 0.26
		J.trunk = root * A(-0.04 - cover * 0.1, 0, math.sin(t * 0.7) * 0.03)
		J.head = J.trunk * CFrame.new(0, 6.6, -0.1) * A(-cover * 0.25, math.sin(t * 0.5) * 0.15, 0.36 - cover * 0.3)
		for side, s in { L = -1, R = 1 } do
			local to = V(s * 1.02, 2.15, -0.1 + swing * s * 1.2):Lerp(V(s * 0.42, 6.75, -0.98), cover):Lerp(V(s * 0.34, 6.62, -1.35), grab)
			reach(side, J.trunk * V(s * 0.8, 5.72, 0), J.trunk * to, J.trunk:VectorToWorldSpace(V(s * 0.5, 0, 1):Lerp(V(s * 0.9, -1, -0.2), cover):Lerp(V(s * 0.25, -1, -0.3), grab)), J.trunk.LookVector)
			J["leg" .. side] = root * CFrame.new(s * 0.26, 2.72, 0) * A(swing * s, 0, 0)
		end
		for i, r in ribbons do
			local cf = CFrame.new((J[r.joint] * r.at).Position) * root.Rotation * A(0, i * 1.3, 0)
			for k, name in r.names do
				cf *= A(math.sin(t * 1.9 + i * 2 + k * 0.7) * 0.13, 0, math.sin(t * 1.3 + i + k) * 0.12)
				J[name] = cf * CFrame.new(0, -0.23, 0)
				cf *= CFrame.new(0, -0.46, 0)
			end
		end
		for i, off in offs do
			cfs[i] = J[joints[i]] * off
			if burst > 0 and tape[i] then -- плівка рветься й осипається
				local n = V(math.noise(i, 1.5), math.noise(i, 2.5), math.noise(i, 3.5))
				cfs[i] = CFrame.new(n * burst * 5 - V(0, burst * burst * 4, 0)) * cfs[i] * A(n.X * burst * 7, n.Y * burst * 7, n.Z * burst * 7)
			end
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- k — 0..1: тіло тане одразу, клапті плівки — останніми
	local function fade(k)
		for i, p in parts do
			p.Transparency = if k <= 0 then 0 elseif tape[i] then math.clamp(k * 1.8 - 0.8, 0, 1) else math.min(1, k * 4)
		end
	end
	return { model = model, pose = pose, fade = fade }
end

-- ===== торкнувся =====
-- Жодного крику: плівка сповільнюється, він нахиляється до самого обличчя й закриває тобі очі, а далі — лише кроки сходами вниз
function Thirteen.dream(lives, spare)
	local cam = workspace.CurrentCamera
	local started = os.clock()
	-- чорна порожнеча високо над лікарнею: там його не затулить ні стіна, ні дверцята шафи
	local from = CFrame.new(cam.CFrame.Position + V(0, 400, 0))
	cam.CameraType = Enum.CameraType.Scriptable
	Hud.hide(true)
	World.blackout(6)
	local reel = Sfx.play("Film", 1.4, 1, 3)
	local body = newBody(true)
	for _, n in { V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1) } do
		make("Part", { Name = "Void", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = V(24, 24, 24) - V(math.abs(n.X), math.abs(n.Y), math.abs(n.Z)) * 23, Position = from.Position + n * 12, Color = C(0, 0, 0), Material = M.Neon }, body.model)
	end
	body.model.Parent = workspace
	local lamp = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, Size = V(0.2, 0.2, 0.2) }, body.model)
	make("PointLight", { Color = C(210, 220, 235), Range = 8, Brightness = 1.1 }, lamp)
	local t = 0
	while t < 2.15 do
		t += RunService.RenderStepped:Wait()
		reel.PlaybackSpeed = math.max(0.2, 1 - t * 0.42)
		local lean, grab = math.min(1, t / 1.8) ^ 2, math.clamp(t - 1.05, 0, 1)
		cam.CFrame = from
		body.pose(from * CFrame.new(0, -7.35, -5 + lean * 2.9) * A(0, math.pi, 0), 0, 0, 2 + t, 0, grab * grab * (3 - 2 * grab))
		lamp.CFrame = from * CFrame.new(0.9, 0.8, -0.6)
	end
	Fx.setBlack(0)
	body.model:Destroy()
	Hud.hide(false)
	for i = 1, 7 do
		Sfx.play("Step", 0.75 - i * 0.08, 0.8 - i * 0.045, 2)
		if i == 2 then
			Hud.bigText("ХОДІМО ВНИЗ", nil, 1.6)
		end
		task.wait(0.42)
	end
	task.wait(math.max(0, 5.9 - (os.clock() - started))) -- тим часом сервер переносить нас до люка
	cam.CameraType = Enum.CameraType.Custom
	if lives <= 0 then
		Hud.bigText("ТИ ЗАЛИШИВСЯ ТУТ НАЗАВЖДИ", nil, 2.4)
	else
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - HATCH).Magnitude < 20 then
			cam.CFrame = CFrame.lookAt(root.Position + V(0, 2, 0), HATCH) -- прокидаєшся на краю люка й дивишся вниз
		end
		Hud.bigText(`ТИ ПРОКИНУВСЯ. ЖИТТІВ: {lives}`, C(220, 210, 190), 1.6)
		if spare then
			Hud.msg("Цього разу він лише торкнувся. Наступного забере життя", "bad", 7)
		end
	end
	Fx.fade(1, 2.4)
end

-- ===== перешкоди на екрані: видно й без звуку =====
local function newSnow()
	local gui = make("ScreenGui", { Name = "Snow", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 6, Enabled = false }, player:WaitForChild("PlayerGui"))
	local bits = {}
	for i = 1, 40 do
		bits[i] = make("Frame", { BackgroundColor3 = C(214, 220, 216), BorderSizePixel = 0 }, gui)
	end
	local wait = 0
	return function(dt, level)
		gui.Enabled = level > 0.03
		wait += dt
		if not gui.Enabled or wait < 0.05 then
			return
		end
		wait = 0
		for i, b in bits do
			if i <= 3 then -- смуга через увесь екран
				b.Size, b.Position = UDim2.new(1, 0, 0, math.random(1, 3)), UDim2.fromScale(0, math.random())
				b.BackgroundTransparency = 1 - level * math.random() * 0.35
			else
				local x = math.random() ^ 2 * 0.15
				b.Size, b.Position = UDim2.fromOffset(math.random(3, 46), math.random(1, 3)), UDim2.fromScale(if i % 2 == 0 then x else 1 - x - 0.02, math.random())
				b.BackgroundTransparency = 1 - level * math.random() * 0.8
			end
		end
	end
end

-- мокрі сліди босих ніг: з'являються самі й висихають. Ступня: подушка, край, п'ята й чотири пальці (x, z, ширина, довжина)
local FOOT = { { 0, -0.2, 0.42, 0.46 }, { 0.08, 0.08, 0.2, 0.52 }, { 0.03, 0.36, 0.28, 0.38 }, { -0.14, -0.49, 0.15, 0.18 }, { 0, -0.52, 0.1, 0.14 }, { 0.1, -0.49, 0.09, 0.12 }, { 0.18, -0.42, 0.08, 0.1 } }
local function newPrints()
	local folder = make("Folder", { Name = "WetPrints" }, workspace)
	local list, n = {}, 0
	for i = 1, 12 do
		local foot = { wet = 0 }
		for k in FOOT do
			local p = make("Part", { Name = "WetPrint", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = V(FOOT[k][3], 0.04, FOOT[k][4]), Color = C(150, 168, 172), Material = M.SmoothPlastic, Reflectance = 0.1, Transparency = 1 }, folder)
			make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
			foot[k] = p
		end
		list[i] = foot
	end
	local function put(at)
		n = n % #list + 1
		local s = if n % 2 == 0 then 1 else -1
		for k, q in FOOT do
			list[n][k].CFrame = at * CFrame.new(s * (0.34 + q[1]), GROUND, q[2])
		end
		list[n].wet = 1
	end
	local function dry(dt)
		for _, foot in list do
			if foot.wet > 0 then
				foot.wet = math.max(0, foot.wet - dt / 7)
				for k in FOOT do
					foot[k].Transparency = 1 - foot.wet * 0.65
				end
			end
		end
	end
	return put, dry
end

function Thirteen.init()
	local snow = newSnow()
	local put, dry = newPrints()
	local ear = make("Part", { Name = "FilmSound", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = V(0.2, 0.2, 0.2) }, workspace)
	local reel = Sfx.loop("Film", 0, 1, ear)
	reel.PlaybackRegionsEnabled, reel.LoopRegion = true, NumberRange.new(1.6, 10.2) -- по краях запису тиша, а плівка не вмовкає
	reel.RollOffMode, reel.RollOffMinDistance, reel.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 14, HEAR + 20
	local hiss = Sfx.loop("Static", 0)
	-- стрілки у видошукачі: у який бік повернутись, щоб він потрапив у кадр
	local film = Hud.matchFrame():FindFirstChild("Film")
	local arrows = {}
	for side, x in { ["«"] = 0.32, ["»"] = 0.68 } do
		arrows[side] = Hud.text({ Name = "Turn", Text = side, TextColor3 = C(255, 60, 48), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.08, 0.2), Position = UDim2.fromScale(x, 0.43), Visible = false }, film)
	end

	local root, body, pos, rot
	local was, visit, goneAt = nil, 0, -10
	local near = false -- поруч саме з нами. Друзі на іншому кінці лікарні нічого не помічають
	local frame, walked, printed = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		if not root or not root.Parent then
			root = CollectionService:GetTagged("Thirteen")[1]
		end
		local now, playing = os.clock(), Controls.playing()
		local state = root and playing and root:GetAttribute("State") or nil
		local here = state == "come"
		if state ~= was then
			if here then
				pos, rot = root.Position, root.CFrame.Rotation
			elseif state == "gone" and near then
				goneAt = now -- камера його прогнала: плівка рветься
				Sfx.at("Tear", pos + V(0, 5, 0), if Sfx.soft then 0.5 else 1.2, 0.9, 90, 4)
			end
			was = state
		end
		local cam = workspace.CurrentCamera
		local far = math.huge
		if here then
			local before = pos
			pos = pos:Lerp(root.Position, 1 - math.exp(-7 * dt))
			rot = rot:Lerp(root.CFrame.Rotation, 1 - math.exp(-7 * dt))
			walked += (pos - before).Magnitude
			far = ((cam.CFrame.Position - pos) * V(1, 0, 1)).Magnitude
			if walked - printed > 2.1 then
				printed = walked
				if far < HEAR then
					put(CFrame.new(pos * V(1, 0, 1)) * rot)
				end
			end
		end
		dry(dt)

		-- що ближче, то тихіше довкола, гучніша плівка й більше снігу
		local goal = if here then math.clamp(1 - (far - 10) / HEAR, 0, 1) else 0
		if near ~= (goal > 0) then
			near = goal > 0
			Controls.hunted = near
			if near then
				body = body or newBody() -- заздалегідь, щоб гра не смикнулась, коли ввімкнуть камеру
			else
				Controls.lampBack()
			end
		end
		visit += (goal - visit) * math.min(1, dt * 2.5)
		World.visit = if goal == 0 and visit < 0.02 then 0 else visit
		snow(dt, math.max(visit ^ 1.5, 1 - (now - goneAt) * 1.4) * (if Sfx.soft then 0.5 else 1))
		if pos then
			ear.CFrame = CFrame.new(pos + V(0, 4, 0))
		end
		reel.Volume = visit * 1.5
		reel.PlaybackSpeed = 0.92 + math.noise(now * 0.8, 13) * 0.12
		hiss.Volume = visit ^ 3 * 0.22

		-- тіло бачить лише камера
		local filming = player:GetAttribute("Film") == true
		local fading = now - goneAt < 1.1
		local show = filming and playing and (near or fading)
		if show then
			frame += dt
			if frame > FRAME or not body.model.Parent then
				frame = 0
				local cover = if fading then 1 else math.clamp((player:GetAttribute("Shot") or 0) * 2 - 0.9, 0, 1)
				local burst = if fading then (now - goneAt) / 1.1 else 0
				local shake = CFrame.new(math.random(-5, 5) / 100, 0, math.random(-5, 5) / 100)
				body.pose(CFrame.new(pos.X, GROUND - 0.1, pos.Z) * rot * shake, walked * 0.85, cover, now, burst, 0)
				body.fade(burst)
			end
			body.model.Parent = workspace
		elseif body and body.model.Parent then
			body.model.Parent = nil
		end

		Hud.callCamera(near and not filming and not player:GetAttribute("Hidden"))
		local turn = nil
		if near and filming then
			local rel = cam.CFrame:PointToObjectSpace(pos + V(0, 4, 0))
			local angle = math.atan2(rel.X, -rel.Z)
			turn = if math.abs(angle) < 0.5 then nil elseif angle < 0 then "«" else "»"
		end
		for side, label in arrows do
			label.Visible = side == turn
			label.TextTransparency = 0.15 + 0.5 * math.abs(math.sin(now * 5))
		end
	end)
end

return Thirteen
