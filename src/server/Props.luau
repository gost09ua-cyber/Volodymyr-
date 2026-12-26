--!nonstrict
-- Меблі та предмети з простих деталей. Локальна система: z = відстань від стіни в кімнату.
local CollectionService = game:GetService("CollectionService")
local Props = {}

local M = Enum.Material
local C = Color3.fromRGB
local RUST, METAL, DARK, WOOD, SHEET = C(92, 60, 42), C(96, 102, 104), C(28, 28, 30), C(70, 50, 34), C(150, 146, 130)

function Props.part(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end
local part = Props.part

local function at(base, x, y, z)
	return base * CFrame.new(x, y, -z)
end

function Props.text(p, face, str, color, font, transparency)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- Roblox не робить літер понад 100 пікселів: на великих табличках беремо менше пікселів на стад
	gui.PixelsPerStud = if p.Size.Y > 5 then 95 / p.Size.Y else 40
	gui.LightInfluence = 1
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = str
	label.TextColor3 = color
	label.TextTransparency = transparency or 0
	label.Font = font or Enum.Font.Oswald
	label.TextScaled = true
	label.Parent = gui
	return label, gui
end

function Props.light(parent, color, range, brightness, shadows)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows or false
	l.Parent = parent
	return l
end

function Props.prompt(parent, action, object, hold)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = parent
	return p
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- ===== МЕБЛІ =====
-- Кожна функція повертає список місць:
--   { top = cf }                  — стільниця: тут лежить те, що видно одразу
--   { cf = cf, open = true }      — відкрита полиця: річ видно без пошуку
--   { cf = cf, front = p, move } — шухляда або дверцята: спершу треба відчинити
local TweenService = game:GetService("TweenService")
local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function slide(parts, target)
	local shut = {}
	for i, p in parts do
		shut[i] = p.CFrame
	end
	-- open = true відчиняє, false зачиняє назад
	return function(open)
		for i, p in parts do
			TweenService:Create(p, SLIDE, { CFrame = if open then target(shut[i]) else shut[i] }):Play()
		end
	end
end

local WHITE, STEEL = C(168, 172, 164), C(126, 134, 136)
-- крапельниця: x, z — де стоїть
local function drip(m, b, x, z)
	local soft = { CanCollide = false }
	part(m, "Pole", Vector3.new(0.12, 6.6, 0.12), at(b, x, 3.3, z), STEEL, M.Metal, soft)
	part(m, "Foot", Vector3.new(1.2, 0.12, 0.12), at(b, x, 0.12, z), STEEL, M.Metal, soft)
	part(m, "Foot", Vector3.new(0.12, 0.12, 1.2), at(b, x, 0.12, z), STEEL, M.Metal, soft)
	part(m, "Hook", Vector3.new(0.9, 0.08, 0.08), at(b, x, 6.5, z), STEEL, M.Metal, soft)
	part(m, "Bag", Vector3.new(0.55, 0.9, 0.18), at(b, x + 0.35, 5.9, z), if math.random() < 0.5 then C(96, 14, 12) else C(150, 160, 140), M.Glass, { CanCollide = false, Transparency = 0.2 })
	part(m, "Tube", Vector3.new(0.04, 3, 0.04), at(b, x + 0.35, 4, z), C(120, 30, 26), M.SmoothPlastic, soft)
end

-- шухляда: y — середина, front — де її передня стінка; виїжджає на ext
local function drawer(m, b, x, y, front, w, h, depth, ext, color, material)
	local soft = { CanCollide = false }
	local face = part(m, "Drawer", Vector3.new(w, h, 0.12), at(b, x, y, front), color, material, soft)
	local floor = y - h * 0.14 -- дно підняте, щоб передня стінка не затуляла річ
	local parts = {
		face,
		part(m, "DrawerFloor", Vector3.new(w - 0.14, 0.06, depth), at(b, x, floor, front - depth / 2), DARK, M.Wood, soft),
		part(m, "DrawerSide", Vector3.new(0.06, h * 0.5, depth), at(b, x - w / 2 + 0.08, floor + h * 0.26, front - depth / 2), color, material, soft),
		part(m, "DrawerSide", Vector3.new(0.06, h * 0.5, depth), at(b, x + w / 2 - 0.08, floor + h * 0.26, front - depth / 2), color, material, soft),
		part(m, "Handle", Vector3.new(w * 0.35, 0.1, 0.16), at(b, x, y + 0.1, front + 0.12), C(150, 138, 104), M.Metal, soft),
	}
	local shift = b.LookVector * ext
	return {
		cf = at(b, x, floor + 0.04, front + ext - 0.7),
		front = face,
		move = slide(parts, function(cf)
			return cf + shift
		end),
	}
end

-- дверцята на завісах: side = -1 ліва завіса, 1 права
local function door(m, b, x, y, front, w, h, side, item, color, material)
	local soft = { CanCollide = false }
	local face = part(m, "CabinetDoor", Vector3.new(w - 0.06, h, 0.12), at(b, x, y, front), color, material, soft)
	local knob = part(m, "Handle", Vector3.new(0.12, 0.5, 0.16), at(b, x - side * (w / 2 - 0.22), y, front + 0.12), C(150, 138, 104), M.Metal, soft)
	local hinge = at(b, x + side * w / 2, y, front)
	local turn = hinge * CFrame.Angles(0, side * math.rad(-112), 0) * hinge:Inverse()
	return {
		cf = item,
		front = face,
		move = slide({ face, knob }, function(cf)
			return turn * cf
		end),
	}
end
local F = {}
Props.Furniture = F

function F.bed(parent, b)
	local m = model(parent, "Bed")
	for _, x in { -1.6, 1.6 } do
		for _, z in { 0.4, 5 } do
			part(m, "Leg", Vector3.new(0.25, 2, 0.25), at(b, x, 1, z), RUST, M.CorrodedMetal)
		end
	end
	part(m, "Frame", Vector3.new(3.5, 0.3, 5.2), at(b, 0, 1.9, 2.8), RUST, M.CorrodedMetal)
	part(m, "Mattress", Vector3.new(3.2, 0.5, 5), at(b, 0, 2.3, 2.8), SHEET, M.Fabric)
	part(m, "Stain", Vector3.new(1.6, 0.04, 1.9), at(b, 0.3, 2.56, 3), C(60, 34, 26), M.Fabric)
	part(m, "Pillow", Vector3.new(2, 0.4, 1), at(b, 0, 2.7, 0.9) * CFrame.Angles(0, 0.2, 0), C(165, 160, 145), M.Fabric)
	part(m, "Head", Vector3.new(3.5, 2, 0.2), at(b, 0, 2.8, 0.25), RUST, M.CorrodedMetal)
	if math.random() < 0.45 then
		drip(m, b, 2.3, 0.8)
	end
	-- рване простирадло звисає: з-під ліжка видно лише підлогу й чиїсь ноги
	for k = -2, 2 do
		local long = 0.5 + (k * k % 3) * 0.2
		part(m, "Rag", Vector3.new(0.56, long, 0.05), at(b, k * 0.62, 2.05 - long / 2, 5.45), SHEET, M.Fabric, { CanCollide = false })
	end
	-- кнопка висить перед ліжком, щоб її було видно і стоячи, і з-під ліжка
	local handle = part(m, "HideSpot", Vector3.new(0.3, 0.3, 0.3), at(b, 0, 1.1, 6.6), DARK, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	return { { top = at(b, -0.9, 2.6, 4) } }, {
		model = m,
		handle = handle,
		label = "Ліжко",
		low = true,
		inside = at(b, 0, 0.75, 2.7) * CFrame.Angles(-math.pi / 2, 0, 0), -- лежимо долілиць, головою до кімнати
		view = at(b, 0, -1.3, 4.7), -- очі біля самої підлоги
		outside = at(b, 0, 3, 7.4),
	}
end

function F.desk(parent, b)
	local m = model(parent, "Desk")
	part(m, "Top", Vector3.new(4.6, 0.25, 2.4), at(b, 0, 3, 1.4), WOOD, M.WoodPlanks)
	part(m, "SideL", Vector3.new(0.2, 2.9, 2.2), at(b, -2.1, 1.45, 1.4), WOOD, M.Wood)
	part(m, "SideR", Vector3.new(0.12, 2.9, 2.2), at(b, 2.2, 1.45, 1.4), WOOD, M.Wood)
	part(m, "SideM", Vector3.new(0.12, 2.9, 2.2), at(b, 0.62, 1.45, 1.4), WOOD, M.Wood)
	part(m, "Back", Vector3.new(4.3, 2.4, 0.1), at(b, 0, 1.6, 0.35), WOOD, M.Wood)
	part(m, "Paper", Vector3.new(0.9, 0.03, 1.2), at(b, -1.2, 3.14, 1.4) * CFrame.Angles(0, 0.4, 0), C(170, 162, 140), M.SmoothPlastic)
	local out = { { top = at(b, 0.4, 3.13, 1.5) } }
	-- три шухляди праворуч: кожна відчиняється окремо
	for i = 0, 2 do
		table.insert(out, drawer(m, b, 1.41, 0.52 + i * 0.93, 2.52, 1.42, 0.86, 1.9, ({ 1.5, 1.3, 1.1 })[i + 1], C(92, 66, 44), M.Wood))
	end
	return out
end

function F.cabinet(parent, b)
	local m = model(parent, "Cabinet")
	for _, x in { -1.24, 1.24 } do
		part(m, "Side", Vector3.new(0.12, 3.4, 1.8), at(b, x, 1.7, 1), METAL, M.Metal)
	end
	part(m, "Back", Vector3.new(2.5, 3.4, 0.1), at(b, 0, 1.7, 0.15), METAL, M.Metal)
	part(m, "Top", Vector3.new(2.7, 0.12, 1.95), at(b, 0, 3.4, 1.02), METAL, M.DiamondPlate)
	local out = { { top = at(b, 0, 3.46, 1) } }
	for i = 0, 2 do
		table.insert(out, drawer(m, b, 0, 0.58 + i * 1.1, 1.92, 2.34, 1, 1.6, ({ 1.4, 1.2, 1 })[i + 1], C(80, 86, 88), M.Metal))
	end
	return out
end

-- шафка з двома дверцятами: за кожними своя полиця
function F.cupboard(parent, b)
	local m = model(parent, "Cupboard")
	local paint = C(86, 98, 88)
	for _, x in { -1.8, 0, 1.8 } do
		part(m, "Side", Vector3.new(0.12, 5, 1.6), at(b, x, 2.5, 0.9), paint, M.Wood)
	end
	part(m, "Back", Vector3.new(3.6, 5, 0.1), at(b, 0, 2.5, 0.1), DARK, M.Wood)
	part(m, "Top", Vector3.new(3.8, 0.14, 1.8), at(b, 0, 5.05, 0.95), paint, M.Wood)
	for _, y in { 0.1, 1.5, 3 } do
		part(m, "Board", Vector3.new(3.6, 0.12, 1.5), at(b, 0, y, 0.9), paint, M.Wood)
	end
	local out = {}
	for _, side in { -1, 1 } do
		Props.junk(m, at(b, side * 0.9, 1.57, 1))
		table.insert(out, door(m, b, side * 0.9, 2.5, 1.76, 1.8, 4.9, side, at(b, side * 0.9, 3.07, 1), paint, M.Wood))
	end
	return out
end

function F.shelf(parent, b)
	local m = model(parent, "Shelf")
	for _, x in { -2.4, 2.4 } do
		part(m, "Side", Vector3.new(0.2, 8, 1.7), at(b, x, 4, 1), METAL, M.CorrodedMetal)
	end
	for i, y in { 0.6, 2.4, 4.2, 6.2, 7.8 } do
		part(m, "Board", Vector3.new(4.8, 0.2, 1.7), at(b, 0, y, 1), METAL, M.CorrodedMetal)
		if i == 1 or i == 4 then
			part(m, "Box", Vector3.new(1.4, 1, 1.2), at(b, -1.3 + (i % 3) * 0.9, y + 0.6, 1) * CFrame.Angles(0, i * 0.3, 0), C(94, 74, 50), M.Cardboard)
		end
	end
	part(m, "Jar", Vector3.new(0.6, 0.9, 0.6), at(b, -1.9, 2.95, 0.7), C(90, 110, 80), M.Glass, { Transparency = 0.35 })
	-- відкриті полиці: усе видно одразу
	return {
		{ cf = at(b, 1.1, 2.5, 1.2), open = true },
		{ cf = at(b, -0.9, 4.3, 1.2), open = true },
	}
end

function F.gurney(parent, b)
	local m = model(parent, "Gurney")
	part(m, "Top", Vector3.new(5.4, 0.3, 2.3), at(b, 0, 3, 1.5), METAL, M.Metal)
	part(m, "Base", Vector3.new(4.4, 0.15, 1.6), at(b, 0, 0.9, 1.5), RUST, M.CorrodedMetal)
	for _, x in { -2, 2 } do
		part(m, "Leg", Vector3.new(0.2, 2.8, 0.2), at(b, x, 1.5, 1.5) * CFrame.Angles(0, 0, 0.12 * x), RUST, M.CorrodedMetal)
	end
	-- під простирадлом щось є
	part(m, "Sheet", Vector3.new(4.4, 0.5, 1.9), at(b, -0.3, 3.4, 1.5), SHEET, M.Fabric)
	part(m, "SheetHead", Vector3.new(1.1, 0.9, 1.1), at(b, -2, 3.6, 1.5), SHEET, M.Fabric)
	return { { top = at(b, 2.3, 3.15, 1.5) } }
end

function F.sink(parent, b)
	local m = model(parent, "Sink")
	part(m, "Bowl", Vector3.new(2.6, 0.9, 1.9), at(b, 0, 3, 1), C(128, 130, 122), M.Marble)
	part(m, "Leg", Vector3.new(0.4, 2.2, 0.4), at(b, 0, 1.5, 0.3), C(120, 122, 115), M.Marble)
	part(m, "Mirror", Vector3.new(2.6, 3, 0.1), at(b, 0, 6, 0.1), C(70, 80, 84), M.Glass, { Reflectance = 0.25 })
	part(m, "Tap", Vector3.new(0.2, 0.7, 0.6), at(b, 0, 3.7, 0.5), METAL, M.Metal)
	-- під раковиною дверцята
	for _, x in { -1.1, 1.1 } do
		part(m, "Side", Vector3.new(0.1, 2.5, 1.5), at(b, x, 1.25, 0.9), C(96, 100, 92), M.Wood)
	end
	part(m, "Floor", Vector3.new(2.2, 0.1, 1.5), at(b, 0, 0.4, 0.9), C(96, 100, 92), M.Wood)
	return { door(m, b, 0, 1.3, 1.7, 2.2, 2.3, 1, at(b, 0, 0.46, 1.2), C(110, 114, 104), M.Wood) }
end

function F.bathtub(parent, b)
	local m = model(parent, "Bathtub")
	part(m, "Bottom", Vector3.new(5.2, 0.4, 2.6), at(b, 0, 0.5, 1.6), C(120, 122, 112), M.Marble)
	part(m, "A", Vector3.new(5.2, 2, 0.3), at(b, 0, 1.5, 0.4), C(120, 122, 112), M.Marble)
	part(m, "B", Vector3.new(5.2, 2, 0.3), at(b, 0, 1.5, 2.8), C(120, 122, 112), M.Marble)
	part(m, "C1", Vector3.new(0.3, 2, 2.2), at(b, -2.45, 1.5, 1.6), C(120, 122, 112), M.Marble)
	part(m, "D", Vector3.new(0.3, 2, 2.2), at(b, 2.45, 1.5, 1.6), C(120, 122, 112), M.Marble)
	part(m, "Water", Vector3.new(4.6, 0.1, 2.1), at(b, 0, 1.9, 1.6), C(14, 16, 12), M.Glass, { Transparency = 0.1, Reflectance = 0.1 })
	return {}
end

function F.crib(parent, b)
	local m = model(parent, "Crib")
	part(m, "Base", Vector3.new(3.6, 0.3, 2.2), at(b, 0, 1.6, 1.5), WOOD, M.Wood)
	for i = 0, 6 do
		for _, z in { 0.5, 2.5 } do
			part(m, "Bar", Vector3.new(0.15, 2.6, 0.15), at(b, -1.65 + i * 0.55, 1.9, z), C(120, 108, 92), M.Wood)
		end
	end
	part(m, "Rail1", Vector3.new(3.6, 0.2, 0.25), at(b, 0, 3.2, 0.5), C(120, 108, 92), M.Wood)
	part(m, "Rail2", Vector3.new(3.6, 0.2, 0.25), at(b, 0, 3.2, 2.5), C(120, 108, 92), M.Wood)
	-- лялька
	part(m, "DollBody", Vector3.new(0.6, 0.8, 0.4), at(b, 0.6, 2.2, 1.3), C(96, 40, 44), M.Fabric)
	part(m, "DollHead", Vector3.new(0.6, 0.6, 0.6), at(b, 0.6, 2.9, 1.3), C(196, 178, 160), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
	for _, x in { -0.13, 0.13 } do
		part(m, "Eye", Vector3.new(0.13, 0.13, 0.08), at(b, 0.6 + x, 2.95, 1.58), DARK, M.SmoothPlastic)
	end
	return { { cf = at(b, -1, 1.75, 1.5), open = true } }
end

function F.pew(parent, b)
	local m = model(parent, "Pew")
	part(m, "Seat", Vector3.new(5, 0.3, 1.6), at(b, 0, 1.7, 1.5), WOOD, M.Wood)
	part(m, "Back", Vector3.new(5, 2.6, 0.25), at(b, 0, 3, 0.6) * CFrame.Angles(0.12, 0, 0), WOOD, M.Wood)
	for _, x in { -2.2, 2.2 } do
		part(m, "Leg", Vector3.new(0.3, 1.7, 1.5), at(b, x, 0.85, 1.4), WOOD, M.Wood)
	end
	return { { top = at(b, 1, 1.85, 1.5) } }
end

function F.altar(parent, b)
	local m = model(parent, "Altar")
	part(m, "Stone", Vector3.new(4.6, 3, 2), at(b, 0, 1.5, 1.3), C(74, 72, 70), M.Slate)
	for _, x in { -1.8, -1.3, 1.8 } do
		part(m, "Candle", Vector3.new(0.3, 0.8, 0.3), at(b, x, 3.4, 1), C(190, 180, 150), M.SmoothPlastic)
	end
	local flame = part(m, "Flame", Vector3.new(0.16, 0.3, 0.16), at(b, 1.8, 3.95, 1), C(255, 150, 60), M.Neon)
	Props.light(flame, C(255, 130, 50), 11, 0.7)
	return { { top = at(b, 0, 3, 1.4) } }
end

function F.wheelchair(parent, b)
	local m = model(parent, "Wheelchair")
	local w = at(b, 0, 0, 2) * CFrame.Angles(0, 0.5, 0)
	local soft = { CanCollide = false }
	local function p(name, x, y, z, sx, sy, sz, color, material, extra)
		return part(m, name, Vector3.new(sx, sy, sz), w * CFrame.new(x, y, z), color, material, extra)
	end
	p("Seat", 0, 2, 0, 1.9, 0.2, 1.8, DARK, M.Leather)
	p("Back", 0, 3.2, 0.95, 1.9, 2.2, 0.16, DARK, M.Leather)
	for _, s in { -1, 1 } do
		p("Post", s, 3.1, 1.05, 0.14, 3, 0.14, STEEL, M.Metal, soft)
		p("Handle", s, 4.6, 1.4, 0.18, 0.18, 0.8, DARK, M.SmoothPlastic, soft)
		p("Arm", s, 3, 0, 0.26, 0.16, 1.7, DARK, M.Leather, soft)
		p("Frame", s, 1.5, -0.75, 0.14, 1.9, 0.14, STEEL, M.Metal, soft)
		p("Foot", s * 0.5, 0.5, -1.5, 0.8, 0.1, 0.7, STEEL, M.DiamondPlate, soft)
		p("Caster", s * 0.85, 0.35, -1, 0.16, 0.7, 0.7, DARK, M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		-- велике колесо: обід із відрізків і спиці
		for k = 0, 9 do
			local a = CFrame.new(s * 1.15, 1.3, 0.4) * CFrame.Angles(k * math.pi / 5, 0, 0)
			part(m, "Tyre", Vector3.new(0.18, 0.16, 0.86), w * a * CFrame.new(0, 1.22, 0), C(22, 22, 22), M.SmoothPlastic, soft)
			if k < 5 then
				part(m, "Spoke", Vector3.new(0.05, 2.4, 0.05), w * a, STEEL, M.Metal, soft)
			end
		end
	end
	return {}
end

function F.tank(parent, b)
	local m = model(parent, "Boiler")
	part(m, "Tank", Vector3.new(6, 3.4, 3.4), at(b, 0, 3, 1.9) * CFrame.Angles(0, 0, math.pi / 2), RUST, M.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	part(m, "Pipe", Vector3.new(7, 0.7, 0.7), at(b, 0, 9.5, 1.5) * CFrame.Angles(0, 0, math.pi / 2), RUST, M.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	part(m, "Hatch", Vector3.new(1.4, 1.4, 0.3), at(b, 0, 2.2, 3.6), DARK, M.Metal)
	local glow = part(m, "Glow", Vector3.new(0.9, 0.2, 0.1), at(b, 0, 2.2, 3.78), C(255, 80, 20), M.Neon)
	Props.light(glow, C(255, 80, 20), 9, 0.8)
	return {}
end

function F.mannequin(parent, b)
	Props.mannequin(parent, at(b, 0, 0, 1.8), false)
	return {}
end

function F.crate(parent, b)
	local m = model(parent, "Crate")
	for _, x in { -1.95, 0.75 } do
		part(m, "Wall", Vector3.new(0.14, 2.6, 2.6), at(b, x, 1.3, 1.6), WOOD, M.WoodPlanks)
	end
	for _, z in { 0.35, 2.85 } do
		part(m, "Wall", Vector3.new(2.8, 2.6, 0.14), at(b, -0.6, 1.3, z), WOOD, M.WoodPlanks)
	end
	part(m, "Straw", Vector3.new(2.6, 0.2, 2.4), at(b, -0.6, 1.7, 1.6), C(120, 98, 56), M.Grass)
	part(m, "Small", Vector3.new(1.5, 1.6, 1.5), at(b, 1.8, 0.8, 1.3) * CFrame.Angles(0, 0.4, 0), WOOD, M.WoodPlanks)
	-- кришка відкидається до стіни
	local lid = part(m, "Lid", Vector3.new(2.9, 0.16, 2.7), at(b, -0.6, 2.7, 1.6), C(88, 62, 42), M.WoodPlanks, { CanCollide = false })
	local hinge = at(b, -0.6, 2.7, 0.3)
	local turn = hinge * CFrame.Angles(math.rad(82), 0, 0) * hinge:Inverse()
	return { { cf = at(b, -0.6, 1.82, 1.8), front = lid, move = slide({ lid }, function(cf)
		return turn * cf
	end) } }
end

-- ===== ЛІКАРНЯНЕ =====
-- реанімаційне ліжко: монітор з рівною лінією і крапельниця. Під нього не залізеш: там механізм
function F.icubed(parent, b)
	local m = model(parent, "IcuBed")
	part(m, "Base", Vector3.new(2.6, 1.6, 4), at(b, 0, 0.9, 2.9), STEEL, M.Metal)
	part(m, "Mattress", Vector3.new(3.2, 0.6, 5.4), at(b, 0, 2.2, 3), SHEET, M.Fabric)
	part(m, "Head", Vector3.new(3.4, 2, 0.2), at(b, 0, 2.9, 0.3), WHITE, M.SmoothPlastic)
	part(m, "Stain", Vector3.new(1.9, 0.04, 2.4), at(b, -0.2, 2.52, 3.4), C(70, 14, 10), M.Fabric)
	for _, x in { -1.7, 1.7 } do
		part(m, "Rail", Vector3.new(0.1, 0.6, 3), at(b, x, 2.8, 2.6), STEEL, M.Metal)
	end
	part(m, "Strap", Vector3.new(3.3, 0.08, 0.35), at(b, 0, 2.56, 2.4), C(58, 40, 28), M.Leather)
	drip(m, b, -2.3, 1)
	part(m, "Arm", Vector3.new(0.14, 0.14, 1.4), at(b, 2.2, 5.4, 0.7), STEEL, M.Metal, { CanCollide = false })
	local screen = part(m, "Monitor", Vector3.new(1.7, 1.3, 0.3), at(b, 2.2, 5.4, 1.4), C(14, 18, 16), M.SmoothPlastic, { CanCollide = false })
	local line = part(m, "Pulse", Vector3.new(1.4, 0.07, 0.04), at(b, 2.2, 5.4, 1.58), C(70, 255, 120), M.Neon, { CanCollide = false })
	for k = 1, 3 do
		part(m, "Beat", Vector3.new(0.06, 0.3 + k * 0.12, 0.04), at(b, 1.6 + k * 0.16, 5.4, 1.58), C(70, 255, 120), M.Neon, { CanCollide = false })
	end
	Props.light(line, C(70, 255, 130), 9, 0.7)
	screen.Reflectance = 0.05
	return { { top = at(b, 0.9, 2.55, 4.6) } }
end

-- ширма: інколи за нею хтось стоїть
function F.curtain(parent, b)
	local m = model(parent, "Curtain")
	local soft = { CanCollide = false }
	part(m, "Rail", Vector3.new(4.6, 0.12, 0.12), at(b, 0, 7.4, 2.6), STEEL, M.Metal, soft)
	for _, x in { -2.3, 2.3 } do
		part(m, "Post", Vector3.new(0.12, 7.4, 0.12), at(b, x, 3.7, 2.6), STEEL, M.Metal, soft)
	end
	for i = 0, 5 do
		part(m, "Cloth", Vector3.new(0.82, 6.3, 0.1), at(b, -1.95 + i * 0.78, 4.1, 2.6 + (i % 2) * 0.14), C(116, 132, 122), M.Fabric, { CanCollide = false, Transparency = 0.12 })
	end
	part(m, "Hand", Vector3.new(0.5, 0.6, 0.03), at(b, 0.7, 4.6, 2.86), C(92, 12, 10), M.SmoothPlastic, soft)
	part(m, "Smear", Vector3.new(0.4, 1.8, 0.03), at(b, 0.75, 3.5, 2.86), C(92, 12, 10), M.SmoothPlastic, soft)
	if math.random() < 0.5 then
		Props.mannequin(m, at(b, 0, 0, 1.3), false)
	end
	return {}
end

-- скляна аптечна шафка: двоє дверцят, за кожними своя полиця
function F.medcab(parent, b)
	local m = model(parent, "MedCabinet")
	for _, x in { -1.6, 0, 1.6 } do
		part(m, "Side", Vector3.new(0.1, 6, 1.5), at(b, x, 3, 0.85), WHITE, M.Metal)
	end
	part(m, "Back", Vector3.new(3.2, 6, 0.1), at(b, 0, 3, 0.1), C(120, 126, 120), M.Metal)
	part(m, "Top", Vector3.new(3.4, 0.14, 1.7), at(b, 0, 6.05, 0.9), WHITE, M.Metal)
	for _, y in { 0.1, 1.7, 3.2, 4.7 } do
		part(m, "Board", Vector3.new(3.2, 0.1, 1.4), at(b, 0, y, 0.85), WHITE, M.Metal)
	end
	for k = 0, 5 do
		part(m, "Bottle", Vector3.new(0.6, 0.3, 0.3), at(b, -1.2 + k * 0.48, 5.06, 0.7) * CFrame.Angles(0, 0, math.pi / 2), if k % 2 == 0 then C(110, 60, 24) else C(70, 96, 84), M.Glass, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	end
	part(m, "CrossA", Vector3.new(1, 0.3, 0.06), at(b, 0, 6.6, 0.3), C(170, 24, 20), M.SmoothPlastic, { CanCollide = false })
	part(m, "CrossB", Vector3.new(0.3, 1, 0.06), at(b, 0, 6.6, 0.32), C(170, 24, 20), M.SmoothPlastic, { CanCollide = false })
	local out = {}
	for _, side in { -1, 1 } do
		local d = door(m, b, side * 0.8, 3, 1.66, 1.6, 5.9, side, at(b, side * 0.8, 3.26, 1), C(150, 170, 164), M.Glass)
		d.front.Transparency = 0.45
		table.insert(out, d)
	end
	return out
end

-- світний екран зі знімками
function F.xray(parent, b)
	local m = model(parent, "XRay")
	part(m, "Frame", Vector3.new(4.8, 2.8, 0.2), at(b, 0, 5.4, 0.15), DARK, M.Metal)
	for _, x in { -1.15, 1.15 } do
		local film = part(m, "Film", Vector3.new(2, 2.4, 0.08), at(b, x, 5.4, 0.3), C(120, 160, 176), M.Neon, { Transparency = 0.35 })
		part(m, "Skull", Vector3.new(0.9, 1, 0.05), at(b, x, 5.8, 0.38), C(20, 30, 36), M.SmoothPlastic, { CanCollide = false })
		part(m, "Jaw", Vector3.new(0.6, 0.45, 0.05), at(b, x, 5.05, 0.38), C(20, 30, 36), M.SmoothPlastic, { CanCollide = false })
		for _, e in { -0.2, 0.2 } do
			part(m, "Eye", Vector3.new(0.2, 0.24, 0.05), at(b, x + e, 5.9, 0.42), C(190, 225, 235), M.Neon, { CanCollide = false })
		end
		if x > 0 then
			Props.light(film, C(150, 200, 220), 9, 0.6)
		end
	end
	part(m, "Desk", Vector3.new(4.4, 0.2, 1.6), at(b, 0, 3, 0.9), STEEL, M.Metal)
	part(m, "Under", Vector3.new(4, 2.8, 0.2), at(b, 0, 1.5, 0.3), STEEL, M.Metal)
	return { { top = at(b, 1.2, 3.1, 0.9) } }
end

-- лавка для відвідувачів
function F.bench(parent, b)
	local m = model(parent, "Bench")
	for i = 0, 2 do
		local x = -1.7 + i * 1.7
		part(m, "Seat", Vector3.new(1.5, 0.2, 1.5), at(b, x, 1.7, 1.3), C(44, 74, 84), M.SmoothPlastic)
		part(m, "Back", Vector3.new(1.5, 1.6, 0.16), at(b, x, 2.8, 0.55), C(44, 74, 84), M.SmoothPlastic)
	end
	part(m, "Beam", Vector3.new(5, 0.2, 0.3), at(b, 0, 1.45, 1.2), STEEL, M.Metal)
	for _, x in { -2, 2 } do
		part(m, "Leg", Vector3.new(0.2, 1.4, 1.3), at(b, x, 0.7, 1.2), STEEL, M.Metal)
	end
	return { { top = at(b, 1.7, 1.82, 1.3) } }
end

-- ВЕЛИКІ РЕЧІ ПОСЕРЕД КІМНАТИ: cf — точка на підлозі
local Center = {}
Props.Center = Center
function Center.operating(parent, cf)
	local m = model(parent, "OperatingTable")
	local soft = { CanCollide = false }
	part(m, "Column", Vector3.new(1.2, 2.6, 1.2), cf * CFrame.new(0, 1.3, 0), STEEL, M.Metal)
	part(m, "Top", Vector3.new(2.4, 0.35, 6), cf * CFrame.new(0, 2.8, 0), C(70, 78, 80), M.Metal)
	part(m, "Pad", Vector3.new(2.2, 0.25, 5.8), cf * CFrame.new(0, 3.05, 0), C(30, 44, 42), M.Leather)
	part(m, "Blood", Vector3.new(1.6, 0.04, 2.6), cf * CFrame.new(0.1, 3.2, 0.3), C(84, 8, 6), M.SmoothPlastic, soft)
	part(m, "Pool", Vector3.new(3.4, 0.03, 4.2), cf * CFrame.new(0.8, 0.17, 0.6) * CFrame.Angles(0, 0.3, 0), C(58, 6, 5), M.SmoothPlastic, soft)
	for _, z in { -1.4, 1.2 } do
		part(m, "Strap", Vector3.new(2.6, 0.08, 0.35), cf * CFrame.new(0, 3.24, z), C(58, 40, 28), M.Leather, soft)
	end
	part(m, "Stem", Vector3.new(0.25, 4, 0.25), cf * CFrame.new(0, 11, 0), STEEL, M.Metal, soft)
	part(m, "LampHead", Vector3.new(0.6, 3.4, 3.4), cf * CFrame.new(0, 8.8, 0) * CFrame.Angles(0, 0, math.pi / 2 + 0.2), STEEL, M.Metal, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	local bulb = part(m, "Bulb", Vector3.new(0.1, 1.1, 1.1), cf * CFrame.new(0.05, 8.45, 0) * CFrame.Angles(0, 0, math.pi / 2 + 0.2), C(190, 210, 190), M.Neon, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	local spot = Instance.new("SpotLight")
	spot.Face, spot.Angle, spot.Range, spot.Brightness, spot.Color = Enum.NormalId.Left, 70, 14, 1.6, C(200, 225, 205)
	spot.Parent = bulb
	-- столик з інструментами
	part(m, "Tray", Vector3.new(1.6, 0.1, 1.1), cf * CFrame.new(2.6, 3, -1.6), STEEL, M.Metal)
	part(m, "TrayLeg", Vector3.new(0.15, 3, 0.15), cf * CFrame.new(2.6, 1.5, -1.6), STEEL, M.Metal)
	for k = 0, 3 do
		part(m, "Tool", Vector3.new(0.08, 0.05, 0.8), cf * CFrame.new(2.1 + k * 0.32, 3.09, -1.6), if k == 2 then C(110, 12, 10) else METAL, M.Metal, soft)
	end
end
function Center.table(parent, cf)
	local m = model(parent, "DiningTable")
	part(m, "Top", Vector3.new(3.4, 0.2, 5.4), cf * CFrame.new(0, 3, 0), C(120, 118, 104), M.SmoothPlastic)
	part(m, "Leg", Vector3.new(0.4, 3, 3.6), cf * CFrame.new(0, 1.5, 0), STEEL, M.Metal)
	for _, x in { -2.4, 2.4 } do
		part(m, "Bench", Vector3.new(1.1, 0.2, 5), cf * CFrame.new(x, 1.8, 0), C(44, 74, 84), M.SmoothPlastic)
		part(m, "BenchLeg", Vector3.new(0.3, 1.8, 4), cf * CFrame.new(x, 0.9, 0), STEEL, M.Metal)
	end
	-- накрито на тринадцятьох, але хтось не доїв
	for k = -1, 1 do
		for _, x in { -1.1, 1.1 } do
			part(m, "Plate", Vector3.new(0.08, 0.9, 0.9), cf * CFrame.new(x, 3.14, k * 1.7) * CFrame.Angles(0, 0, math.pi / 2), C(170, 168, 156), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		end
	end
	part(m, "Food", Vector3.new(0.6, 0.2, 0.5), cf * CFrame.new(1.1, 3.25, 1.7), C(74, 14, 12), M.Slate, { CanCollide = false })
end
function Center.autopsy(parent, cf)
	Center.operating(parent, cf)
	local m = model(parent, "BodyBag")
	part(m, "Bag", Vector3.new(1.9, 1, 5), cf * CFrame.new(0, 3.7, 0), C(18, 20, 22), M.Leather, { CanCollide = false })
	part(m, "Zip", Vector3.new(0.08, 0.04, 4.6), cf * CFrame.new(0, 4.22, 0), STEEL, M.Metal, { CanCollide = false })
end

-- ===== СХОДИ Й ЛІФТ =====
-- кожен повертає { handle, sign }: ручка для кнопки E
function Props.stairs(parent, b, floor)
	local m = model(parent, "Stairs")
	local high = if floor == 1 then 4.8 else 0
	if floor == 1 then
		for i = 1, 8 do
			part(m, "Step", Vector3.new(8, i * 0.6, 0.8), at(b, 0, i * 0.3, 10.2 - i * 0.75), C(78, 78, 72), M.Concrete)
			part(m, "Edge", Vector3.new(8, 0.06, 0.16), at(b, 0, i * 0.6 + 0.02, 10.52 - i * 0.75), C(150, 126, 40), M.SmoothPlastic, { CanCollide = false })
		end
		part(m, "Landing", Vector3.new(8, 4.8, 4), at(b, 0, 2.4, 2), C(78, 78, 72), M.Concrete)
	end
	for _, x in { -4.2, 4.2 } do
		part(m, "Rail", Vector3.new(0.2, 0.2, 7.6), at(b, x, high / 2 + 3.2, 6.6) * CFrame.Angles(if floor == 1 then math.rad(-32) else 0, 0, 0), RUST, M.CorrodedMetal, { CanCollide = false })
	end
	-- двері з матовим склом, за яким темрява
	part(m, "Frame", Vector3.new(6.4, 7.6, 0.3), at(b, 0, high + 3.8, 0.2), DARK, M.Metal)
	for _, x in { -1.45, 1.45 } do
		part(m, "Door", Vector3.new(2.8, 7, 0.25), at(b, x, high + 3.5, 0.45), C(70, 88, 84), M.CorrodedMetal)
		part(m, "Glass", Vector3.new(1.3, 2, 0.06), at(b, x, high + 5, 0.6), C(8, 10, 12), M.Glass, { Reflectance = 0.1 })
	end
	local spot = part(m, "Handle", Vector3.new(0.6, 0.6, 0.3), at(b, 0, high + 3.2, 0.75), C(150, 138, 104), M.Metal, { CanCollide = false })
	local sign = part(m, "Sign", Vector3.new(5, 1.1, 0.12), at(b, 0, 12.2, 0.4), C(10, 40, 26), M.Metal)
	local _, gui = Props.text(sign, Enum.NormalId.Front, "Сходи", C(110, 250, 160))
	gui.LightInfluence = 0
	Props.light(sign, C(60, 220, 130), 14, 0.8)
	return { model = m, handle = spot }
end

function Props.lift(parent, b, floor)
	local m = model(parent, "Lift")
	part(m, "Frame", Vector3.new(8.4, 9.6, 0.4), at(b, 0, 4.8, 0.3), DARK, M.Metal)
	for _, x in { -1.8, 1.8 } do
		part(m, "Door", Vector3.new(3.5, 8.4, 0.3), at(b, x, 4.2, 0.6), STEEL, M.DiamondPlate)
	end
	part(m, "Gap", Vector3.new(0.12, 8.4, 0.34), at(b, 0, 4.2, 0.6), C(6, 6, 6), M.SmoothPlastic)
	-- хтось намагався відчинити зсередини
	for k = 0, 3 do
		part(m, "Scratch", Vector3.new(0.08, 1.9, 0.04), at(b, 0.7 + k * 0.28, 4.6, 0.78) * CFrame.Angles(0, 0, 0.16), C(84, 10, 8), M.SmoothPlastic, { CanCollide = false })
	end
	local panel = part(m, "Panel", Vector3.new(0.9, 1.6, 0.2), at(b, 4.8, 4.2, 0.4), C(50, 54, 56), M.Metal)
	local button = part(m, "Button", Vector3.new(0.4, 0.4, 0.16), at(b, 4.8, 4.3, 0.56), C(60, 20, 16), M.Neon)
	local board = part(m, "Floor", Vector3.new(1.8, 1.2, 0.2), at(b, 0, 10.4, 0.4), C(12, 8, 8), M.Metal)
	local digit, gui = Props.text(board, Enum.NormalId.Front, tostring(floor), C(80, 20, 16))
	gui.LightInfluence = 0
	local light = Props.light(button, C(90, 230, 130), 10, 0.8)
	light.Enabled = false
	return {
		model = m,
		handle = panel,
		-- генератор запрацював: ліфт ожив. Заглох — знову мертвий
		power = function(on)
			button.Color, digit.TextColor3, light.Enabled = if on then C(70, 230, 110) else C(60, 20, 16), if on then C(255, 60, 40) else C(80, 20, 16), on
		end,
	}
end

-- табличка з назвою кімнати
function Props.plate(parent, cf, text)
	local p = part(parent, "RoomPlate", Vector3.new(4.6, 1, 0.12), cf, C(30, 60, 58), M.Metal, { CanCollide = false })
	local _, gui = Props.text(p, Enum.NormalId.Front, text, C(206, 214, 200))
	gui.LightInfluence = 0.35
end

function Props.pills(parent, cf)
	local m = model(parent, "PillBox")
	local jar = part(m, "Jar", Vector3.new(0.7, 0.5, 0.5), cf * CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.pi / 2), C(60, 130, 210), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	part(m, "Lid", Vector3.new(0.18, 0.56, 0.56), cf * CFrame.new(0, 0.78, 0) * CFrame.Angles(0, 0, math.pi / 2), C(200, 200, 194), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	Props.light(jar, C(90, 170, 255), 4, 0.5)
	return m, jar
end

-- дрібниці, які трапляються в шухлядах замість потрібного
function Props.junk(parent, cf)
	local m = model(parent, "Junk")
	local soft = { CanCollide = false }
	local kind = math.random(7)
	local spin = cf * CFrame.Angles(0, math.random(-8, 8) / 10, 0)
	if kind == 1 then -- пігулки
		part(m, "Pills", Vector3.new(0.5, 0.32, 0.32), spin * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, 0), C(176, 96, 34), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		part(m, "Cap", Vector3.new(0.14, 0.36, 0.36), spin * CFrame.new(0.3, 0.2, 0), C(190, 186, 176), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
	elseif kind == 2 then -- стара світлина з видряпаним обличчям
		part(m, "Photo", Vector3.new(0.8, 0.03, 0.6), spin * CFrame.new(0, 0.05, 0), C(150, 138, 112), M.SmoothPlastic, soft)
		part(m, "Figure", Vector3.new(0.2, 0.02, 0.4), spin * CFrame.new(0, 0.07, 0.04), C(40, 36, 34), M.SmoothPlastic, soft)
		part(m, "Scratch", Vector3.new(0.3, 0.02, 0.04), spin * CFrame.new(0, 0.075, -0.1) * CFrame.Angles(0, 0.7, 0), C(130, 16, 12), M.SmoothPlastic, soft)
	elseif kind == 3 then -- голова ляльки без одного ока
		part(m, "Doll", Vector3.new(0.62, 0.62, 0.62), spin * CFrame.new(0, 0.33, 0), C(196, 178, 160), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Ball })
		part(m, "EyeL", Vector3.new(0.13, 0.15, 0.06), spin * CFrame.new(-0.13, 0.4, -0.28), DARK, M.SmoothPlastic, soft)
		part(m, "EyeR", Vector3.new(0.16, 0.18, 0.06), spin * CFrame.new(0.14, 0.4, -0.27), C(110, 12, 10), M.SmoothPlastic, soft)
	elseif kind == 4 then -- закривавлений бинт
		part(m, "Roll", Vector3.new(0.5, 0.42, 0.42), spin * CFrame.new(0, 0.22, 0), C(186, 176, 156), M.Fabric, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		part(m, "Tail", Vector3.new(0.4, 0.03, 0.7), spin * CFrame.new(0, 0.04, -0.35), C(110, 34, 26), M.Fabric, soft)
	elseif kind == 5 then -- шприц
		part(m, "Tube", Vector3.new(0.7, 0.16, 0.16), spin * CFrame.new(0, 0.1, 0), C(180, 200, 200), M.Glass, { CanCollide = false, Transparency = 0.3, Shape = Enum.PartType.Cylinder })
		part(m, "Needle", Vector3.new(0.4, 0.03, 0.03), spin * CFrame.new(0.52, 0.1, 0), METAL, M.Metal, soft)
	elseif kind == 6 then -- ножиці
		for _, s in { -1, 1 } do
			part(m, "Blade", Vector3.new(0.9, 0.04, 0.09), spin * CFrame.new(0, 0.05 + s * 0.02, 0) * CFrame.Angles(0, s * 0.22, 0), METAL, M.Metal, soft)
			part(m, "Ring", Vector3.new(0.05, 0.3, 0.3), spin * CFrame.new(-0.5, 0.06, s * 0.16) * CFrame.Angles(0, 0, math.pi / 2), RUST, M.Metal, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		end
	else -- пожовклі папери
		for k = 1, 3 do
			part(m, "Sheet", Vector3.new(0.8, 0.02, 1), spin * CFrame.new(0, 0.02 + k * 0.025, 0) * CFrame.Angles(0, k * 0.35, 0), C(176 - k * 8, 164 - k * 8, 132), M.SmoothPlastic, soft)
		end
	end
	return m
end

-- Манекен. Якщо alive — один корінь, до якого все приварено (сервер рухає лише корінь).
-- Манекен із суглобами: порцелянова шкіра в тріщинах, порожні очниці, розтягнутий рот і довгі пальці.
-- Поза — це кути суглобів, тому живий манекен щоразу завмирає інакше.
local POSES = {
	-- spine, head {x,y,z}, рука {плече, вбік, лікоть, кисть}, нога {стегно, коліно}
	{ -0.05, { 0, 0.1, 0.25 }, { 0.15, 0.1, 0.35, 0.2 }, { 0.5, 0.08, 0.9, 0.3 }, { 0, 0.05 }, { 0.1, 0.15 } }, -- стоїть, рука напівзігнута
	{ -0.3, { -0.35, -0.5, 0.3 }, { 0.05, 0.1, 0.1, 0 }, { 0.1, 0.12, 0.2, 0.2 }, { 0.15, 0.25 }, { 0, 0.05 } }, -- зсутулився, дивиться вбік
	{ 0, { -0.5, 0, 0.1 }, { 2.7, 0.3, 0.5, 0.4 }, { 2.5, 0.2, 0.9, 0.5 }, { 0, 0.05 }, { 0, 0.05 } }, -- закинув руки за голову
	{ -0.2, { 0.3, 0.6, -0.4 }, { 1.5, 0.05, 0.2, -0.6 }, { 0.2, 0.15, 0.5, 0.2 }, { 0.3, 0.3 }, { -0.25, 0.1 } }, -- тягне одну руку
}
local HUNT = {
	{ -0.45, { 0.35, 0.2, 0.5 }, { 1.7, 0.1, 0.25, -0.5 }, { 1.2, 0.2, 0.9, 0.3 }, { 0.65, 0.6 }, { -0.4, 0.35 } },
	{ -0.6, { 0.55, -0.3, -0.6 }, { 1.0, 0.35, 0.7, 0.4 }, { 2.0, 0.1, 0.15, -0.7 }, { -0.4, 0.4 }, { 0.7, 0.7 } },
	{ -0.35, { 0.2, 0.9, 0.2 }, { 0.3, 0.5, 1.3, 0.5 }, { 1.6, 0.4, 0.4, -0.3 }, { 0.5, 0.9 }, { -0.2, 0.2 } },
	{ -0.75, { 0.8, 0, 0.7 }, { 1.4, 0.3, 0.1, -0.2 }, { 1.4, 0.3, 0.1, -0.2 }, { 0.8, 1 }, { -0.35, 0.6 } },
}
local GRAB = { -0.35, { 0.25, 0, 0.35 }, { 1.75, 0.35, 0.15, 0.5 }, { 1.75, 0.35, 0.15, 0.5 }, { 0.2, 0.2 }, { -0.15, 0.1 } }

local function joints(pose)
	local A, J = CFrame.Angles, {}
	-- таз стоїть на тій нозі, що довша, тому ступні не провалюються й не висять
	local function reach(leg)
		return 1.65 * math.cos(leg[1]) + 1.7 * math.cos(leg[1] - leg[2])
	end
	local hips = CFrame.new(0, math.max(reach(pose[5]), reach(pose[6])) + 0.15, 0)
	J.hips = hips
	J.chest = hips * CFrame.new(0, 0.3, 0) * A(pose[1], 0, 0)
	J.head = J.chest * CFrame.new(0, 2.5, 0) * A(pose[2][1], pose[2][2], pose[2][3])
	for i, side in { -1, 1 } do
		local arm, leg = pose[2 + i], pose[4 + i]
		J["up" .. i] = J.chest * CFrame.new(side * 1, 2, 0) * A(arm[1], 0, side * arm[2])
		J["fore" .. i] = J["up" .. i] * CFrame.new(0, -1.6, 0) * A(arm[3], 0, 0)
		J["hand" .. i] = J["fore" .. i] * CFrame.new(0, -1.6, 0) * A(arm[4], 0, 0)
		J["thigh" .. i] = hips * CFrame.new(side * 0.45, 0, 0) * A(leg[1], 0, side * 0.05)
		J["shin" .. i] = J["thigh" .. i] * CFrame.new(0, -1.65, 0) * A(-leg[2], 0, 0)
		J["foot" .. i] = J["shin" .. i] * CFrame.new(0, -1.7, 0) * A(leg[2] - leg[1], 0, 0)
	end
	return J
end

-- повертає model, root, setPose(номер | "grab"); живий стоїть на зварках, декорація закріплена
function Props.mannequin(parent, cf, alive)
	local m = model(parent, "Mannequin")
	local V, A = Vector3.new, CFrame.Angles
	local skin = if alive then C(104, 96, 82) else C(112, 106, 94)
	local SEAM, HOLE, BLOOD = C(26, 20, 18), C(1, 0, 0), C(58, 6, 5)
	local base = cf * CFrame.new(0, 0.2, 0)
	local root = part(m, "Root", V(0.4, 0.4, 0.4), base, skin, M.SmoothPlastic, { Transparency = 1, CanCollide = false })
	local pieces = {}
	local J = joints(if alive then HUNT[1] else POSES[math.random(#POSES)])
	local function place(p, joint, off)
		local rel = CFrame.new(0, -0.2, 0) * J[joint] * off
		if p.Anchored then
			p.CFrame = base * rel
		else
			p:FindFirstChild("Joint").C0 = rel
		end
	end
	local function add(holder, joint, size, off, color, round, name)
		-- шкіра — брудний потрісканий гіпс; очниці й рот не відбивають світла, тому здаються бездонними
		local p = part(holder, name or "Limb", size, base, color or skin, if color == HOLE then M.Neon elseif color then M.SmoothPlastic else M.Plaster, { CanCollide = false, CanTouch = false })
		if round then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		if alive then
			p.Massless, p.Anchored = true, false
			local w = Instance.new("Weld")
			w.Name = "Joint"
			w.Part0, w.Part1 = root, p
			w.Parent = p
		end
		place(p, joint, off)
		table.insert(pieces, { p, joint, off })
		return p
	end
	-- тулуб із видимими швами
	add(m, "hips", V(1.5, 1.2, 0.95), CFrame.new(0, 0.05, 0), nil, true)
	add(m, "chest", V(1.12, 1.6, 0.75), CFrame.new(0, 0.55, 0), nil, true)
	add(m, "chest", V(1.05, 0.12, 0.8), CFrame.new(0, 0.32, 0), SEAM, true)
	add(m, "chest", V(1.8, 1.9, 0.98), CFrame.new(0, 1.5, 0), nil, true)
	add(m, "chest", V(0.06, 1.1, 0.1), CFrame.new(0.25, 1.4, -0.55) * A(0, 0, 0.35), SEAM)
	add(m, "chest", V(0.05, 0.6, 0.1), CFrame.new(-0.05, 1.75, -0.55) * A(0, 0, -0.6), SEAM)
	add(m, "chest", V(0.46, 0.8, 0.46), CFrame.new(0, 2.4, 0), nil, true)
	add(m, "chest", V(0.54, 0.12, 0.54), CFrame.new(0, 2.42, 0), SEAM, true)
	-- голова окремою групою: декорації вміють повертати її на клієнті
	local head = Instance.new("Model")
	head.Name = "Head"
	head.Parent = m
	local neck = add(head, "head", V(0.3, 0.3, 0.3), CFrame.new(), SEAM, true, "Neck")
	head.PrimaryPart = neck
	add(head, "head", V(1.2, 1.6, 1.3), CFrame.new(0, 0.85, 0), nil, true)
	add(head, "head", V(0.85, 0.9, 0.9), CFrame.new(0, 0.42, -0.12), nil, true)
	add(head, "head", V(0.18, 0.4, 0.24), CFrame.new(0, 0.78, -0.62) * A(0.2, 0, 0), nil, true)
	for _, x in { -1, 1 } do
		add(head, "head", V(0.36, 0.42, 0.2), CFrame.new(x * 0.27, 0.98, -0.54) * A(0, 0, x * -0.2), HOLE, true, "Eye")
		add(head, "head", V(0.07, 0.75, 0.06), CFrame.new(x * 0.3, 0.6, -0.55) * A(-0.12, 0, 0), if alive then BLOOD else SEAM, true)
	end
	-- рот: у живого роззявлений, з рідкими зубами; у декорації — тонка надто широка посмішка
	if alive then
		add(head, "head", V(0.6, 0.8, 0.24), CFrame.new(0, 0.26, -0.5), HOLE, true, "Mouth")
		for i = -2, 2 do
			add(head, "head", V(0.06, 0.2, 0.06), CFrame.new(i * 0.1, 0.52 - math.abs(i) * 0.04, -0.6), C(170, 156, 120))
			add(head, "head", V(0.06, 0.16, 0.06), CFrame.new(i * 0.1, 0.0 + math.abs(i) * 0.04, -0.57), C(170, 156, 120))
		end
	else
		add(head, "head", V(0.72, 0.07, 0.1), CFrame.new(0, 0.38, -0.54), HOLE, false, "Mouth")
		for _, x in { -1, 1 } do
			add(head, "head", V(0.05, 0.24, 0.1), CFrame.new(x * 0.37, 0.47, -0.46) * A(0, 0, x * -0.5), HOLE)
		end
	end
	-- тріщина через усе обличчя
	add(head, "head", V(0.045, 0.6, 0.06), CFrame.new(-0.2, 1.35, -0.46) * A(0.42, 0, 0.4), HOLE)
	add(head, "head", V(0.04, 0.36, 0.06), CFrame.new(-0.02, 1.2, -0.56) * A(0.2, 0, -0.7), HOLE)
	for i = 1, 2 do
		local hand = "hand" .. i
		add(m, "up" .. i, V(0.48, 0.48, 0.48), CFrame.new(), SEAM, true)
		add(m, "up" .. i, V(0.42, 1.85, 0.44), CFrame.new(0, -0.8, 0), nil, true)
		add(m, "fore" .. i, V(0.34, 0.34, 0.34), CFrame.new(), SEAM, true)
		add(m, "fore" .. i, V(0.33, 1.85, 0.35), CFrame.new(0, -0.8, 0), nil, true)
		add(m, hand, V(0.44, 0.6, 0.2), CFrame.new(0, -0.2, 0), if alive then BLOOD else nil, true, "Hand")
		for k = -1, 1 do
			add(m, hand, V(0.09, if alive then 0.95 else 0.55, 0.1), CFrame.new(k * 0.14, if alive then -0.8 else -0.6, -0.04) * A(0.18, 0, k * 0.16), if alive then BLOOD else nil, true)
		end
		add(m, "thigh" .. i, V(0.6, 2, 0.64), CFrame.new(0, -0.8, 0), nil, true)
		add(m, "shin" .. i, V(0.4, 0.4, 0.4), CFrame.new(), SEAM, true)
		add(m, "shin" .. i, V(0.42, 2, 0.46), CFrame.new(0, -0.82, 0), nil, true)
		add(m, "foot" .. i, V(0.5, 0.34, 1.1), CFrame.new(0, 0, -0.25), nil, true)
	end
	if alive then
		add(m, "chest", V(0.7, 1, 0.12), CFrame.new(-0.3, 1.2, -0.52), BLOOD, true)
		-- лікарняна бирка на шиї
		add(m, "chest", V(0.5, 0.34, 0.05), CFrame.new(0.05, 1.85, -0.62) * A(-0.1, 0, 0.12), C(190, 180, 150))
	end
	m.PrimaryPart = root
	if not alive then
		CollectionService:AddTag(head, "DollHead")
	end
	return m, root, function(which)
		J = joints(if which == "grab" then GRAB else HUNT[(which - 1) % #HUNT + 1])
		for _, q in pieces do
			place(q[1], q[2], q[3])
		end
	end
end

-- ===== ШАФА, де можна сховатися =====
function Props.closet(parent, b)
	local m = model(parent, "Closet")
	local col = C(66, 74, 70)
	part(m, "Back", Vector3.new(4, 8, 0.2), at(b, 0, 4, 0.2), col, M.Metal)
	part(m, "L", Vector3.new(0.2, 8, 3.4), at(b, -1.95, 4, 1.8), col, M.Metal)
	part(m, "R", Vector3.new(0.2, 8, 3.4), at(b, 1.95, 4, 1.8), col, M.Metal)
	part(m, "Top", Vector3.new(4.1, 0.2, 3.5), at(b, 0, 8.05, 1.8), col, M.Metal)
	-- дверцята зі щілинами на рівні очей
	part(m, "DoorLow", Vector3.new(3.8, 3.7, 0.2), at(b, 0, 1.85, 3.5), col, M.Metal)
	part(m, "DoorHigh", Vector3.new(3.8, 2.1, 0.2), at(b, 0, 6.95, 3.5), col, M.Metal)
	for i = 0, 2 do
		part(m, "Slat", Vector3.new(3.8, 0.24, 0.2), at(b, 0, 4.2 + i * 0.72, 3.5), col, M.Metal)
	end
	part(m, "DoorGap", Vector3.new(0.08, 8, 0.24), at(b, 0, 4, 3.5), DARK, M.Metal)
	-- усередині без написів: щоразу інший малюнок на задній стінці, видно крізь щілини
	local BLOOD, BLACK = C(84, 8, 6), C(6, 4, 4)
	local function mark(size, x, y, angle, color, z)
		part(m, "Mark", size, at(b, x, y, z or 0.33) * CFrame.Angles(0, 0, math.rad(angle or 0)), color or BLOOD, M.SmoothPlastic, { CanCollide = false })
	end
	local art = math.random(4)
	if art == 1 then
		-- обличчя, намальоване пальцем: чорні очі, з яких тече, і зубатий рот
		for _, side in { -1, 1 } do
			mark(Vector3.new(0.62, 0.8, 0.04), side * 0.62, 5.5, side * 14, BLACK)
			mark(Vector3.new(0.1, math.random(9, 18) / 10, 0.04), side * 0.62, 4.6, 0)
		end
		for k = -4, 4 do
			mark(Vector3.new(0.1, 0.62, 0.04), k * 0.24, 4.05 + math.abs(k) * 0.09, if k % 2 == 0 then 32 else -32)
		end
	elseif art == 2 then
		-- криваві відбитки долонь, що сповзають донизу
		for k = 1, 3 do
			local x, y = -1.9 + k * 0.95, math.random(44, 60) / 10
			mark(Vector3.new(0.46, 0.5, 0.04), x, y)
			for f = -1.5, 1.5 do
				mark(Vector3.new(0.09, 0.42, 0.04), x + f * 0.13, y + 0.44, -f * 7)
			end
			mark(Vector3.new(0.09, 0.34, 0.04), x + 0.32, y + 0.06, -50)
			mark(Vector3.new(0.3, 1.5, 0.03), x, y - 0.9)
		end
	elseif art == 3 then
		-- глибокі сліди кігтів
		for k = 0, 3 do
			mark(Vector3.new(0.09, 2.6, 0.04), -0.75 + k * 0.42, 5 + (k % 2) * 0.2, -22, BLACK)
			mark(Vector3.new(0.05, 2.1, 0.05), -0.7 + k * 0.42, 5, -22)
		end
	end
	for _ = 1, 5 do
		-- патьоки на задній стінці
		local long = math.random(6, 22) / 10
		mark(Vector3.new(0.12, long, 0.04), math.random(-16, 16) / 10, 4 - long / 2)
	end
	-- на дверцятах, просто перед очима, лише тонкі подряпини
	for k = 0, 2 do
		mark(Vector3.new(0.04, 0.9, 0.04), 0.9 + k * 0.16, 6.5, -16, BLACK, 3.37)
	end
	local handle = part(m, "Handle", Vector3.new(0.2, 0.9, 0.3), at(b, 0.5, 4.3, 3.7), C(130, 120, 90), M.Metal)
	return {
		model = m,
		handle = handle,
		inside = at(b, 0, 3, 1.8), -- дивиться з шафи в кімнату
		outside = at(b, 0, 3, 5.4),
	}
end

-- ===== ПРЕДМЕТИ =====
function Props.fuse(parent, cf)
	local m = model(parent, "Fuse")
	local core = part(m, "Core", Vector3.new(1, 0.42, 0.42), cf * CFrame.new(0, 0.3, 0), C(255, 190, 90), M.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	for _, x in { -0.6, 0.6 } do
		part(m, "Cap", Vector3.new(0.3, 0.55, 0.55), cf * CFrame.new(x, 0.3, 0), METAL, M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	end
	Props.light(core, C(255, 170, 70), 6, 0.7)
	return m, core
end

function Props.key(parent, cf, color)
	local m = model(parent, "Key")
	local ring = part(m, "Ring", Vector3.new(0.18, 0.7, 0.7), cf * CFrame.new(-0.5, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), color, M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	part(m, "Stem", Vector3.new(1.1, 0.14, 0.16), cf * CFrame.new(0.3, 0.12, 0), color, M.Metal, { CanCollide = false })
	part(m, "Bit", Vector3.new(0.14, 0.14, 0.4), cf * CFrame.new(0.7, 0.12, 0.2), color, M.Metal, { CanCollide = false })
	Props.light(ring, color, 6, 0.9)
	return m, ring
end

function Props.tape(parent, cf)
	local m = model(parent, "Tape")
	local body = part(m, "Body", Vector3.new(1.1, 0.2, 0.7), cf * CFrame.new(0, 0.12, 0), C(38, 36, 40), M.SmoothPlastic, { CanCollide = false })
	part(m, "Label", Vector3.new(0.8, 0.02, 0.3), cf * CFrame.new(0, 0.23, 0.08), C(200, 180, 130), M.SmoothPlastic, { CanCollide = false })
	for _, x in { -0.2, 0.2 } do
		part(m, "Reel", Vector3.new(0.16, 0.03, 0.16), cf * CFrame.new(x, 0.24, -0.16), C(220, 220, 210), M.SmoothPlastic, { CanCollide = false })
	end
	Props.light(body, C(190, 120, 255), 6, 0.7)
	return m, body
end

function Props.battery(parent, cf)
	local m = model(parent, "Battery")
	local body = part(m, "Body", Vector3.new(0.8, 0.4, 0.4), cf * CFrame.new(0, 0.2, 0), C(60, 150, 70), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	part(m, "Tip", Vector3.new(0.12, 0.2, 0.2), cf * CFrame.new(0.45, 0.2, 0), METAL, M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	Props.light(body, C(90, 220, 100), 4, 0.5)
	return m, body
end

function Props.medkit(parent, cf)
	local m = model(parent, "Medkit")
	local box = part(m, "Box", Vector3.new(1.2, 0.5, 0.9), cf * CFrame.new(0, 0.25, 0), C(190, 186, 176), M.SmoothPlastic, { CanCollide = false })
	part(m, "CrossA", Vector3.new(0.5, 0.05, 0.16), cf * CFrame.new(0, 0.52, 0), C(190, 24, 20), M.Neon, { CanCollide = false })
	part(m, "CrossB", Vector3.new(0.16, 0.06, 0.5), cf * CFrame.new(0, 0.52, 0), C(190, 24, 20), M.Neon, { CanCollide = false })
	Props.light(box, C(255, 90, 80), 5, 0.6)
	return m, box
end

function Props.note(parent, cf, digit, order)
	local m = model(parent, "Note")
	local paper = part(m, "Paper", Vector3.new(1.1, 0.05, 1.4), cf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0.3, 0), C(214, 202, 168), M.SmoothPlastic, { CanCollide = false })
	Props.text(paper, Enum.NormalId.Top, `№{order}: {digit}`, C(120, 16, 16))
	Props.light(paper, C(220, 210, 170), 4, 0.5)
	return m, paper
end

-- ===== ОБ'ЄКТИ ЗАВДАНЬ =====
function Props.generator(parent, b, fuses)
	local m = model(parent, "Generator")
	part(m, "Body", Vector3.new(5, 3.4, 2.6), at(b, 0, 1.9, 1.6), C(84, 90, 62), M.CorrodedMetal)
	part(m, "Pipe", Vector3.new(5.8, 0.6, 0.6), at(b, 0, 6.5, 0.8) * CFrame.Angles(0, 0, math.pi / 2), RUST, M.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	local panel = part(m, "Panel", Vector3.new(3.2, 1.8, 0.2), at(b, -0.4, 2.4, 3), DARK, M.Metal)
	local slots = {}
	for i = 1, fuses do
		slots[i] = part(m, "Slot", Vector3.new(1.5 / fuses, 1.1, 0.15), at(b, -0.4 + ((i - 0.5) / fuses - 0.5) * 2.9, 2.4, 3.12), C(50, 14, 10), M.SmoothPlastic)
	end
	return {
		model = m,
		panel = panel,
		-- перші n гнізд світяться
		fill = function(n)
			for i, slot in slots do
				slot.Color, slot.Material = if i <= n then C(255, 190, 90) else C(50, 14, 10), if i <= n then M.Neon else M.SmoothPlastic
			end
		end,
	}
end

function Props.valve(parent, b)
	local m = model(parent, "Valve")
	part(m, "Pipe", Vector3.new(5.8, 0.8, 0.8), at(b, 0, 6.5, 0.6) * CFrame.Angles(0, 0, math.pi / 2), RUST, M.CorrodedMetal, { Shape = Enum.PartType.Cylinder })
	part(m, "Joint", Vector3.new(1, 1, 1.2), at(b, 0, 4, 0.8), RUST, M.CorrodedMetal)
	local wheel = part(m, "Wheel", Vector3.new(0.3, 2, 2), at(b, 0, 4, 1.6) * CFrame.Angles(0, math.pi / 2, 0), C(150, 26, 20), M.Metal, { Shape = Enum.PartType.Cylinder })
	local lamp = part(m, "Indicator", Vector3.new(0.5, 0.5, 0.3), at(b, 0, 5.8, 1.1), C(255, 30, 20), M.Neon)
	local l = Props.light(lamp, C(255, 30, 20), 8, 0.8)
	return { model = m, wheel = wheel, lamp = lamp, light = l }
end

-- план лікарні: знайдеш його — і в усієї команди з'являється мапа
function Props.map(parent, cf)
	local m = model(parent, "HospitalMap")
	local paper = part(m, "Paper", Vector3.new(2, 0.06, 1.5), cf * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0.2, 0), C(150, 190, 220), M.SmoothPlastic, { CanCollide = false })
	Props.text(paper, Enum.NormalId.Top, "Мапа", C(20, 40, 90))
	Props.light(paper, C(120, 190, 255), 12, 1.4)
	return m, paper
end

-- бирка пацієнта на шнурку
function Props.tag(parent, cf)
	local m = model(parent, "Tag")
	local plate = part(m, "Plate", Vector3.new(0.9, 0.08, 0.6), cf * CFrame.new(0, 0.1, 0), C(196, 190, 170), M.Metal, { CanCollide = false })
	part(m, "Cord", Vector3.new(0.9, 0.04, 0.06), cf * CFrame.new(-0.7, 0.08, 0) * CFrame.Angles(0, 0.4, 0), C(90, 20, 16), M.Fabric, { CanCollide = false })
	Props.light(plate, C(255, 120, 170), 6, 0.8)
	return m, plate
end

-- дошка з дванадцятьма гачками в палаті 13
function Props.board(parent, b)
	local m = model(parent, "TagBoard")
	local wood = part(m, "Wood", Vector3.new(5, 3.6, 0.25), at(b, 0, 4.6, 0.25), C(58, 40, 28), M.WoodPlanks)
	local title = part(m, "Title", Vector3.new(5, 0.8, 0.12), at(b, 0, 6.9, 0.25), C(20, 18, 18), M.Metal)
	local _, gui = Props.text(title, Enum.NormalId.Front, "ПАЛАТА 13", C(255, 150, 180))
	gui.LightInfluence = 0
	local hooks = {}
	for i = 1, 12 do
		local x, y = 1.8 - (i - 1) % 4 * 1.2, 5.7 - (i - 1) // 4 * 1.1
		part(m, "Hook", Vector3.new(0.1, 0.1, 0.3), at(b, x, y + 0.35, 0.5), METAL, M.Metal, { CanCollide = false })
		hooks[i] = at(b, x, y, 0.45)
	end
	Props.light(wood, C(255, 120, 160), 10, 0.7)
	local function hang(i, name)
		local plate = part(m, "Hung", Vector3.new(0.95, 0.6, 0.06), hooks[i], C(196, 190, 170), M.Metal, { CanCollide = false })
		Props.text(plate, Enum.NormalId.Front, name, C(120, 16, 16))
	end
	return { model = m, wood = wood, hang = hang }
end

function Props.safe(parent, b)
	local m = model(parent, "Safe")
	local col = C(74, 80, 84)
	-- порожнистий корпус: коли дверцята відчиняться, усередині видно ключ
	part(m, "Back", Vector3.new(4.4, 5, 0.3), at(b, 0, 2.5, 0.3), col, M.Metal)
	part(m, "L", Vector3.new(0.4, 5, 2.6), at(b, -2, 2.5, 1.5), col, M.Metal)
	part(m, "R", Vector3.new(0.4, 5, 2.6), at(b, 2, 2.5, 1.5), col, M.Metal)
	part(m, "Top", Vector3.new(4.4, 0.4, 2.6), at(b, 0, 4.8, 1.5), col, M.Metal)
	part(m, "Bottom", Vector3.new(4.4, 0.8, 2.6), at(b, 0, 0.4, 1.5), col, M.Metal)
	local key, ring = Props.key(m, at(b, 0, 1.6, 1.4), C(240, 200, 90))
	-- дверцята: усі ці деталі повертаються разом
	local hinge = at(b, -1.8, 2.6, 2.8)
	local pad = part(m, "Pad", Vector3.new(1.1, 1.3, 0.14), at(b, 0.85, 3, 3.06), C(60, 230, 130), M.Neon)
	local door = {
		part(m, "Door", Vector3.new(3.6, 3.8, 0.35), at(b, 0, 2.7, 2.8), C(96, 102, 106), M.DiamondPlate),
		pad,
		part(m, "Hub", Vector3.new(0.5, 0.5, 0.4), at(b, -0.7, 2.7, 3.1), C(190, 160, 80), M.Metal),
	}
	for k = 0, 2 do
		table.insert(door, part(m, "Wheel", Vector3.new(0.16, 1.7, 0.16), at(b, -0.7, 2.7, 3.2) * CFrame.Angles(0, 0, math.rad(k * 60)), C(190, 160, 80), M.Metal))
	end
	Props.light(pad, C(90, 240, 150), 9.5, 1.8) -- не далі: інакше сяє крізь стіну в сусідній кімнаті й надворі
	local sign = part(m, "Sign", Vector3.new(3.4, 1.1, 0.12), at(b, 0, 5.8, 0.4), C(18, 20, 20), M.Metal)
	local _, gui = Props.text(sign, Enum.NormalId.Front, "Сейф", C(110, 250, 160))
	gui.LightInfluence = 0 -- напис світиться й без електрики
	local function open()
		pad.Color = C(30, 60, 44)
		local turn = hinge * CFrame.Angles(0, math.rad(110), 0) * hinge:Inverse()
		for _, d in door do
			d.CanCollide = false
			d.CFrame = turn * d.CFrame
		end
	end
	return { model = m, pad = pad, open = open, key = key, ring = ring, spot = at(b, 0, 3.8, 1.5) }
end

return Props
