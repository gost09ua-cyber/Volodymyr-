--!nonstrict
-- ТРИНАДЦЯТИЙ на екрані гравця. Очима його не видно: чути шурхіт кіноплівки, блимає ліхтарик, по краях екрана йде сніг,
-- а на підлозі самі з'являються мокрі сліди. Увімкнув камеру — і ось він: надто високий пацієнт без обличчя, з біркою 13.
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
local HATCH = Nav.toWorld(MapData.MonsterStart.x, MapData.MonsterStart.y)

-- ===== тіло =====
local SKIN, CLOTH, DARK = C(190, 180, 166), C(222, 222, 214), C(120, 106, 98)
local function newBody()
	local model = Instance.new("Model")
	model.Name = "Thirteen"
	local parts, joints, offs = {}, {}, {}
	local function add(joint, size, off, color, round)
		local p = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Size = size, Color = color, Material = if color == CLOTH then M.Fabric elseif color == SKIN then M.Leather else M.SmoothPlastic }, model)
		if round then
			make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
		end
		table.insert(parts, p)
		table.insert(joints, joint)
		table.insert(offs, off)
		return p
	end
	-- довга лікарняна сорочка
	add("trunk", V(1.75, 2.3, 1), CFrame.new(0, 4.5, 0), CLOTH, true)
	add("trunk", V(2.1, 0.7, 0.86), CFrame.new(0, 5.2, 0), CLOTH, true)
	add("trunk", V(1.5, 2.4, 0.92), CFrame.new(0, 3.5, 0), CLOTH, true)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local len = 2.3 + (i * 5 % 4) * 0.12
		add("trunk", V(0.44, len, 0.06), CFrame.new(math.sin(a) * 0.62, 3.55 - len / 2, math.cos(a) * 0.42) * A(0, a, 0) * A(-0.09, 0, (i % 3 - 1) * 0.04), CLOTH)
	end
	add("trunk", V(0.44, 1, 0.46), CFrame.new(0, 5.6, 0), SKIN, true)
	-- бирка на шиї: та, якої бракує на дошці в палаті 13
	add("trunk", V(0.03, 0.72, 0.03), CFrame.new(-0.13, 5.2, -0.47) * A(-0.12, 0, 0.3), DARK)
	add("trunk", V(0.03, 0.72, 0.03), CFrame.new(0.13, 5.2, -0.47) * A(-0.12, 0, -0.3), DARK)
	local tag = add("trunk", V(0.72, 0.46, 0.04), CFrame.new(0, 4.68, -0.56) * A(0.08, 0, 0.09), C(206, 178, 122))
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Front, CanvasSize = Vector2.new(144, 92), LightInfluence = 1 }, tag)
	make("TextLabel", { Text = "13", BackgroundTransparency = 1, Font = Enum.Font.SpecialElite, TextScaled = true, TextColor3 = C(30, 18, 14), Size = UDim2.fromScale(1, 1) }, gui)
	-- голова: шкіра заросла там, де мали бути очі й рот
	add("head", V(1.06, 1.36, 1.2), CFrame.new(0, 0.72, 0), SKIN, true)
	add("head", V(0.84, 0.96, 0.94), CFrame.new(0, 0.3, -0.08), SKIN, true)
	add("head", V(0.8, 0.2, 0.3), CFrame.new(0, 0.92, -0.45), SKIN, true)
	add("head", V(0.2, 0.42, 0.26), CFrame.new(0, 0.62, -0.55), SKIN, true)
	for _, x in { -1, 1 } do
		add("head", V(0.3, 0.24, 0.12), CFrame.new(x * 0.22, 0.75, -0.53) * A(0, x * -0.35, 0), C(150, 138, 126), true)
		add("head", V(0.26, 0.22, 0.3), CFrame.new(x * 0.3, 0.48, -0.38), SKIN, true)
		add("head", V(0.14, 0.34, 0.24), CFrame.new(x * 0.53, 0.66, 0.02), SKIN, true)
	end
	add("head", V(0.44, 0.05, 0.08), CFrame.new(0, 0.2, -0.53), C(150, 138, 126), true)
	-- руки до колін і босі ноги
	for side, s in { L = -1, R = 1 } do
		add("arm" .. side, V(0.52, 1.1, 0.54), CFrame.new(0, -0.35, 0), CLOTH, true)
		add("arm" .. side, V(0.27, 1.9, 0.29), CFrame.new(0, -0.95, 0), SKIN)
		add("fore" .. side, V(0.32, 0.34, 0.34), CFrame.new(0, 0, 0), SKIN, true)
		add("fore" .. side, V(0.22, 1.6, 0.24), CFrame.new(0, -0.8, 0), SKIN)
		add("fore" .. side, V(0.34, 0.6, 0.18), CFrame.new(0, -1.8, 0), SKIN, true)
		for i = -1, 1 do
			add("fore" .. side, V(0.07, 0.66, 0.07), CFrame.new(i * 0.1, -2.25, 0) * A(0.12, 0, i * 0.1), SKIN)
		end
		add("leg" .. side, V(0.32, 2, 0.36), CFrame.new(0, -0.95, 0), SKIN)
		add("leg" .. side, V(0.4, 0.24, 0.95), CFrame.new(0, -1.95, -0.2), SKIN, true)
	end

	local J, cfs = {}, {}
	-- step — скільки пройшов, cover — 0..1: затуляє обличчя від камери
	local function pose(root, step, cover, t)
		local swing = math.sin(step) * 0.3
		J.trunk = root * A(-0.05 - cover * 0.12, 0, math.sin(t * 0.7) * 0.03)
		J.head = J.trunk * CFrame.new(0, 5.85, 0) * A(-cover * 0.35, math.sin(t * 0.5) * 0.12, 0.26 - cover * 0.2)
		for side, s in { L = -1, R = 1 } do
			J["arm" .. side] = J.trunk * CFrame.new(s * 1, 5.1, 0) * A(0.05 + cover * 1.05 - swing * s * 0.15, 0, s * (0.05 - cover * 0.27))
			J["fore" .. side] = J["arm" .. side] * CFrame.new(0, -1.9, 0) * A(0.1 + cover * 2.6, 0, 0)
			J["leg" .. side] = root * CFrame.new(s * 0.34, 2.05, 0) * A(swing * s, 0, 0)
		end
		for i, off in offs do
			cfs[i] = J[joints[i]] * off
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return { model = model, parts = parts, pose = pose }
end

-- ===== торкнувся =====
-- Жодного крику: плівка сповільнюється, він нахиляється до самого обличчя, а далі — лише кроки сходами вниз
function Thirteen.dream(lives, spare)
	local cam = workspace.CurrentCamera
	local from, started = cam.CFrame, os.clock()
	cam.CameraType = Enum.CameraType.Scriptable
	Hud.hide(true)
	World.blackout(6)
	local reel = Sfx.play("Film", 1.4, 1, 3)
	local body = newBody()
	body.model.Parent = workspace
	local lamp = make("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, Size = V(0.2, 0.2, 0.2) }, body.model)
	make("PointLight", { Color = C(210, 220, 235), Range = 8, Brightness = 1.1 }, lamp)
	local t = 0
	while t < 2 do
		t += RunService.RenderStepped:Wait()
		reel.PlaybackSpeed = math.max(0.2, 1 - t * 0.42)
		local lean = math.min(1, t / 1.8) ^ 2
		cam.CFrame = from
		body.pose(from * CFrame.new(0, -6.5, -4.6 + lean * 2.6) * A(0, math.pi, 0), 0, 0, 2 + t)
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

-- мокрі сліди босих ніг: з'являються самі й висихають
local function newPrints()
	local list, n = {}, 0
	for i = 1, 12 do
		local p = make("Part", { Name = "WetPrint", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Size = V(0.46, 0.05, 1.05), Color = C(16, 20, 24), Material = M.Glass, Reflectance = 0.15, Transparency = 1 }, workspace)
		make("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, p)
		list[i] = p
	end
	local function put(at)
		n = n % #list + 1
		list[n].CFrame = at * CFrame.new(if n % 2 == 0 then 0.42 else -0.42, 0.05, 0)
		list[n].Transparency = 0.15
	end
	local function dry(dt)
		for _, p in list do
			if p.Transparency < 1 then
				p.Transparency = math.min(1, p.Transparency + dt * 0.13)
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
			elseif state == "gone" and was == "come" then
				goneAt = now -- камера його прогнала: плівка рветься
				Sfx.at("Tear", pos + V(0, 5, 0), if Sfx.soft then 0.5 else 1.2, 0.9, 90, 4)
			end
			was = state
			Controls.hunted = here
			if not here then
				Controls.lampBack()
			end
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
		local show = filming and playing and pos ~= nil and (here or fading)
		if show then
			body = body or newBody()
			frame += dt
			if frame > FRAME or not body.model.Parent then
				frame = 0
				local cover = if fading then math.min(1, (now - goneAt) / 0.3) else math.clamp((player:GetAttribute("Shot") or 0) * 1.6 - 0.9, 0, 0.7)
				local shake = CFrame.new(math.random(-5, 5) / 100, 0, math.random(-5, 5) / 100)
				body.pose(CFrame.new(pos * V(1, 0, 1)) * rot * shake, walked * 0.85, cover, now)
				local thin = if fading then (now - goneAt) / 1.1 else 0
				for _, p in body.parts do
					p.Transparency = if thin > 0 then math.clamp(thin + math.random() * 0.5, 0, 1) else 0
				end
			end
			body.model.Parent = workspace
		elseif body and body.model.Parent then
			body.model.Parent = nil
		end

		local turn = nil
		if here and filming then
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
