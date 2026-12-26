--!nonstrict
-- Будує лікарню з плану MapData. Щоразу меблі, схованки та місця предметів різні.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapData = require(ReplicatedStorage.Shared.MapData)
local Nav = require(ReplicatedStorage.Shared.Nav)
local Props = require(script.Parent.Props)

local part = Props.part
local M, C = Enum.Material, Color3.fromRGB
local CELL, WH = MapData.CELL, MapData.WALL_H

local MapBuilder = {}

local KINDS = {
	reception = { "desk", "bench", "cabinet", "cupboard", "bench", "wheelchair" },
	icu = { "icubed", "cabinet", "icubed", "medcab", "icubed", "cabinet", "curtain" },
	pharmacy = { "medcab", "shelf", "medcab", "cabinet", "desk" },
	treatment = { "gurney", "medcab", "curtain", "cabinet", "sink", "cupboard" },
	canteen = { "cupboard", "bench", "sink", "cabinet", "shelf" },
	staff = { "desk", "cupboard", "bench", "cabinet", "desk", "sink" },
	laundry = { "shelf", "crate", "cupboard", "sink", "cabinet" },
	chapel = { "altar", "pew", "pew", "pew", "cabinet" },
	ward = { "bed", "cabinet", "bed", "curtain", "bed", "cabinet", "wheelchair" },
	kitchen = { "sink", "shelf", "cupboard", "desk" },
	generator = { "crate", "cabinet", "shelf", "cupboard" },
	storage = { "shelf", "shelf", "crate", "cabinet", "desk" },
	nursery = { "crib", "crib", "cabinet", "cupboard", "desk" },
	surgery = { "medcab", "gurney", "cabinet", "xray", "cupboard", "sink" },
	lab = { "shelf", "desk", "medcab", "xray", "cabinet", "sink" },
	bath = { "bathtub", "sink", "bathtub", "sink", "cabinet" },
	morgue = { "gurney", "gurney", "cabinet", "gurney", "medcab" },
	dolls = { "mannequin", "mannequin", "crate", "mannequin", "shelf" },
	office = { "desk", "shelf", "cabinet", "cupboard", "xray" },
	boiler = { "tank", "crate", "tank", "shelf", "cabinet" },
	corridor = { "wheelchair", "gurney", "bench", "bench" },
}
-- що стоїть посеред великих кімнат
local CENTER = { surgery = "operating", morgue = "autopsy", canteen = "table" }
-- сейф щоразу в іншій кімнаті другого поверху
local SAFE_ROOMS = { "Кабінет лікаря", "Аптека", "Ординаторська", "Процедурна" }
-- лінія на підлозі коридору: зелена, червона, синя — за частиною лікарні
local GUIDE = { C(38, 84, 60), C(98, 30, 26), C(34, 52, 104) }

local FLOORS = {
	corridor = { C(64, 66, 60), M.CeramicTiles },
	surgery = { C(84, 92, 88), M.CeramicTiles },
	lab = { C(80, 86, 84), M.CeramicTiles },
	bath = { C(86, 94, 92), M.CeramicTiles },
	morgue = { C(70, 78, 80), M.CeramicTiles },
	kitchen = { C(82, 80, 70), M.CeramicTiles },
	chapel = { C(62, 44, 32), M.WoodPlanks },
	office = { C(66, 46, 32), M.WoodPlanks },
	nursery = { C(74, 56, 46), M.WoodPlanks },
	reception = { C(72, 70, 62), M.CeramicTiles },
	ward = { C(70, 78, 72), M.CeramicTiles },
	icu = { C(78, 90, 88), M.CeramicTiles },
	pharmacy = { C(86, 90, 82), M.CeramicTiles },
	treatment = { C(84, 92, 90), M.CeramicTiles },
	canteen = { C(84, 80, 68), M.CeramicTiles },
	staff = { C(66, 50, 38), M.WoodPlanks },
}

local WRITINGS = {
	"НЕ ОБЕРТАЙСЯ", "ВОНА ЧУЄ", "ВИМКНИ СВІТЛО", "ВОНА НЕ СПИТЬ", "ДЕ МОЄ ОБЛИЧЧЯ?", "ДИВИСЬ НА НИХ",
	"ЗАЛИШСЯ З НАМИ", "ЛЯГАЙ У ЛІЖКО", "|||| |||| |||", "13",
}

local function shuffle(t)
	for i = #t, 2, -1 do
		local j = math.random(i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end
MapBuilder.shuffle = shuffle

-- центр прямокутника клітинок у світі
local function center(r, y)
	return MapData.ORIGIN + Vector3.new((r.x - 1 + r.w / 2) * CELL, y or 0, (r.y - 1 + r.h / 2) * CELL)
end
MapBuilder.center = center

-- «жадібне» злиття клітинок у великі прямокутники, щоб було менше деталей
function MapBuilder.mergeRects(test)
	local used, out = {}, {}
	for y = 1, MapData.H do
		for x = 1, MapData.W do
			if test(x, y) and not used[Nav.index(x, y)] then
				local w = 1
				while x + w <= MapData.W and test(x + w, y) and not used[Nav.index(x + w, y)] do
					w += 1
				end
				local h, ok = 1, true
				while ok and y + h <= MapData.H do
					for k = x, x + w - 1 do
						if not test(k, y + h) or used[Nav.index(k, y + h)] then
							ok = false
							break
						end
					end
					if ok then
						h += 1
					end
				end
				for yy = y, y + h - 1 do
					for xx = x, x + w - 1 do
						used[Nav.index(xx, yy)] = true
					end
				end
				table.insert(out, { x = x, y = y, w = w, h = h })
			end
		end
	end
	return out
end

local DIRS = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }

-- слоти вздовж стін кімнати: база меблів + індекс клітинки
local function wallSlots(nav, room, taken)
	local slots = {}
	for y = room.y, room.y + room.h - 1 do
		for x = room.x, room.x + room.w - 1 do
			local i = Nav.index(x, y)
			local nearOpening = false
			for _, d in DIRS do
				local nx, ny = x + d[1], y + d[2]
				if nav.opening[Nav.index(nx, ny)] then
					nearOpening = true
				end
			end
			if not nearOpening and not taken[i] and not nav.opening[i] then
				for _, d in shuffle(table.clone(DIRS)) do
					if nav:isSolid(x + d[1], y + d[2]) then
						local wallPoint = Nav.toWorld(x, y) + Vector3.new(d[1], 0, d[2]) * (CELL / 2)
						local inward = Vector3.new(-d[1], 0, -d[2])
						table.insert(slots, { base = CFrame.lookAt(wallPoint, wallPoint + inward), cell = i, x = x, y = y })
						break
					end
				end
			end
		end
	end
	return shuffle(slots)
end

local function buildShell(folder, nav)
	-- два поверхи окремо: на плані між ними лежить подвір'я просто неба (Arrive.luau)
	local W = MapData.W * CELL
	for _, rows in { { 0, MapData.FLOOR_H }, { MapData.FLOOR_ROWS, MapData.H } } do
		local depth = (rows[2] - rows[1]) * CELL
		local mid = MapData.ORIGIN + Vector3.new(W / 2, 0, (rows[1] + rows[2]) / 2 * CELL)
		part(folder, "Floor", Vector3.new(W, 2, depth), CFrame.new(mid - Vector3.new(0, 1, 0)), C(52, 52, 50), M.Concrete)
		part(folder, "Ceiling", Vector3.new(W, 1, depth), CFrame.new(mid + Vector3.new(0, WH + 0.5, 0)), C(46, 46, 44), M.Concrete)
	end
	for _, group in { MapData.Rooms, MapData.Corridors } do
		for i, r in group do
			local style = FLOORS[r.kind] or { C(66, 64, 58), M.Concrete }
			-- трохи різна висота, щоб накладені підлоги коридорів не миготіли
			local top = 0.04 + (i % 5) * 0.012 + (if group == MapData.Corridors then 0.07 else 0)
			part(folder, "RoomFloor", Vector3.new(r.w * CELL, 0.2, r.h * CELL), CFrame.new(center(r, top - 0.1)), style[1], style[2])
		end
	end
	-- двері теж solid, але їх малюємо окремо
	local isDoor = {}
	for _, d in MapData.Doors do
		for y = d.y, d.y + d.h - 1 do
			for x = d.x, d.x + d.w - 1 do
				isDoor[Nav.index(x, y)] = true
			end
		end
	end
	local function wallCell(x, y)
		return nav:isSolid(x, y) and not isDoor[Nav.index(x, y)] and (y <= MapData.FLOOR_H or y > MapData.FLOOR_ROWS)
	end
	for _, r in MapBuilder.mergeRects(wallCell) do
		part(folder, "Wall", Vector3.new(r.w * CELL, WH, r.h * CELL), CFrame.new(center(r, WH / 2)), C(104, 106, 94), M.Plaster)
		part(folder, "WallBand", Vector3.new(r.w * CELL + 0.12, 4.4, r.h * CELL + 0.12), CFrame.new(center(r, 2.2)), C(44, 62, 56), M.CeramicTiles)
		part(folder, "WallTrim", Vector3.new(r.w * CELL + 0.24, 0.25, r.h * CELL + 0.24), CFrame.new(center(r, 4.5)), C(34, 32, 28), M.Wood)
	end
	-- перемички над прорізами та прочинені двері
	local function lintel(r)
		part(folder, "Lintel", Vector3.new(r.w * CELL, WH - 9, r.h * CELL), CFrame.new(center(r, 9 + (WH - 9) / 2)), C(98, 100, 88), M.Plaster)
	end
	for _, r in MapData.Openings do
		lintel(r)
		if r.w == 1 and r.h == 1 and math.random() < 0.65 then
			-- двері відчинені вздовж бокової стіни прорізу
			local alongX = nav:isSolid(r.x - 1, r.y)
			local off = if alongX then Vector3.new(-CELL / 2 + 0.35, 4.4, 0) else Vector3.new(0, 4.4, -CELL / 2 + 0.35)
			local cf = CFrame.new(center(r, 0) + off) * (if alongX then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new())
			part(folder, "OpenDoor", Vector3.new(5, 8.6, 0.3), cf, C(74, 60, 46), M.Wood, { CanCollide = false })
		end
	end
	for _, d in MapData.Doors do
		lintel(d)
	end
	-- таблички з назвами кімнат над кожним входом
	for _, r in MapData.Openings do
		local alongX = nav:isSolid(r.x - 1, r.y)
		local step = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
		local size = if alongX then r.h else r.w
		for _, side in { -1, 1 } do
			local away = if side == 1 then size else -1
			local room = Nav.roomAt(r.x + (if alongX then 0 else away), r.y + (if alongX then away else 0))
			if room and room.kind ~= "corridor" then
				-- табличка висить з протилежного боку: її бачиш, коли підходиш
				local pos = center(r, 10.2) - step * side * (size * CELL / 2 + 0.1)
				Props.plate(folder, CFrame.lookAt(pos, pos - step * side), room.id)
			end
		end
	end
	for _, r in MapData.Corridors do
		local wide = r.w > r.h
		local long = (if wide then r.w else r.h) * CELL - 2
		part(folder, "Guide", if wide then Vector3.new(long, 0.02, 0.5) else Vector3.new(0.5, 0.02, long), CFrame.new(center(r, 0.21)), GUIDE[r.zone], M.SmoothPlastic, { CanCollide = false })
		-- когось тягли підлогою
		if math.random() < 0.5 then
			local len = math.random(9, 20)
			local at = center(r, 0.23) + (if wide then Vector3.new(math.random(-1, 1) * long / 4, 0, 2.4) else Vector3.new(2.4, 0, math.random(-1, 1) * long / 4))
			local cf = CFrame.new(at) * CFrame.Angles(0, (if wide then math.pi / 2 else 0) + math.random(-10, 10) / 60, 0)
			for _, x in { -0.45, 0.4 } do
				part(folder, "Drag", Vector3.new(0.5, 0.02, len), cf * CFrame.new(x, 0, 0), C(62, 8, 6), M.SmoothPlastic, { CanCollide = false })
			end
			part(folder, "Pool", Vector3.new(0.04, 3, 3), cf * CFrame.new(0, 0, len / 2) * CFrame.Angles(0, 0, math.pi / 2), C(62, 8, 6), M.SmoothPlastic, { CanCollide = false, Shape = Enum.PartType.Cylinder })
		end
	end
end

local function lamp(folder, pos, strength)
	local p = part(folder, "Lamp", Vector3.new(4, 0.25, 0.9), CFrame.new(pos), C(52, 54, 50), M.SmoothPlastic, { CanCollide = false })
	part(folder, "LampBox", Vector3.new(4.4, 0.4, 1.3), CFrame.new(pos + Vector3.new(0, 0.25, 0)), C(40, 40, 38), M.Metal, { CanCollide = false })
	local l = Props.light(p, C(196, 214, 190), 26, strength, true)
	l.Enabled = false
	p:SetAttribute("Base", strength)
	p:SetAttribute("On", false)
	CollectionService:AddTag(p, "Lamp")
	return p
end

local DOOR_STYLE = {
	Red = { C(120, 22, 20), "Операційна" },
	Blue = { C(24, 50, 120), "ПАЛАТА 13" },
	Bolt = { C(70, 66, 58), "Вихід" },
	Exit = { C(58, 60, 58), "Вихід" },
}

local function buildDoor(folder, d)
	local style = DOOR_STYLE[d.id]
	local m = Instance.new("Model")
	m.Name = d.id .. "Door"
	m.Parent = folder
	local vertical = d.h > d.w or d.id == "Bolt" -- двері в вертикальній стіні
	local span = math.max(d.w, d.h) * CELL
	local cf = CFrame.new(center(d, 4.5)) * (if vertical then CFrame.Angles(0, math.pi / 2, 0) else CFrame.new())
	local slab = part(m, "Slab", Vector3.new(span, 9, 0.8), cf, style[1], M.CorrodedMetal)
	for _, z in { -0.45, 0.45 } do
		part(m, "Bar", Vector3.new(span, 0.5, 0.15), cf * CFrame.new(0, 1.8, z), C(30, 30, 30), M.Metal)
		part(m, "Bar", Vector3.new(span, 0.5, 0.15), cf * CFrame.new(0, -2.2, z), C(30, 30, 30), M.Metal)
	end
	local lock = part(m, "Lock", Vector3.new(1.4, 1.6, 1.8), cf * CFrame.new(0, -0.6, 0), C(150, 130, 60), M.Metal)
	for _, z in { -0.95, 0.95 } do
		part(m, "Keyhole", Vector3.new(0.3, 0.6, 0.1), cf * CFrame.new(0, -0.7, z), C(10, 10, 10), M.SmoothPlastic)
	end
	for _, side in { 1, -1 } do
		local sign = part(m, "Sign", Vector3.new(5, 1.2, 0.1), cf * CFrame.new(0, 3.3, 0.5 * side), C(24, 24, 22), M.Metal)
		Props.text(sign, if side == 1 then Enum.NormalId.Back else Enum.NormalId.Front, style[2], C(200, 190, 160))
	end
	return { id = d.id, model = m, slab = slab, lock = lock, data = d }
end

function MapBuilder.build(parent, valveCount, fuseCount)
	local nav = Nav.new()
	for _, d in MapData.Doors do
		nav:setDoor(d, false)
	end
	local folder = Instance.new("Folder")
	folder.Name = "Hospital"

	buildShell(folder, nav)

	local out = {
		folder = folder,
		nav = nav,
		doors = {},
		closets = {},
		lamps = {},
		spots = { {}, {}, {} }, -- шухляди, шафки й полиці за зонами
		tops = { {}, {}, {} }, -- стільниці, де речі лежать на видноті
		valves = {},
		portals = {}, -- сходи й ліфт
	}
	local safeRoom = SAFE_ROOMS[math.random(#SAFE_ROOMS)]
	for _, d in MapData.Doors do
		out.doors[d.id] = buildDoor(folder, d)
	end

	local taken = {}
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = folder

	-- залишаємо вільним місце старту та ґанок
	local s = MapData.Start
	for y = s.y - 1, s.y + s.h do
		for x = s.x - 1, s.x + s.w do
			taken[Nav.index(x, y)] = true
		end
	end

	local function claim(slot)
		taken[slot.cell] = true
		nav.soft[slot.cell] = true
	end

	-- вентилі: у трьох різних кімнатах зони 2
	local valveRooms = {}
	for _, r in MapData.Rooms do
		if r.zone == 2 then
			table.insert(valveRooms, r)
		end
	end
	shuffle(valveRooms)
	local isValveRoom = {}
	for i = 1, valveCount do
		isValveRoom[valveRooms[i].id] = true
	end

	for _, r in MapData.Rooms do
		local slots = wallSlots(nav, r, taken)
		local function pop()
			local slot = table.remove(slots)
			if slot then
				claim(slot)
			end
			return slot
		end
		if r.kind == "stairs" or r.kind == "lift" then
			-- задня стінка ніші; вихід — обличчям до коридору
			local wall = center(r) + Vector3.new(0, 0, r.h * CELL / 2)
			local floor = Nav.floorAt(r.y)
			local portal = Props[r.kind](furniture, CFrame.lookAt(wall, wall + Vector3.new(0, 0, -1)), floor)
			local out3 = wall + Vector3.new(0, 3, -12.5)
			portal.kind, portal.floor, portal.exit = r.kind, floor, CFrame.lookAt(out3, out3 + Vector3.new(0, 0, -1))
			table.insert(out.portals, portal)
			table.insert(out.lamps, lamp(folder, center(r, WH - 0.4) + Vector3.new(0, 0, -4), 0.9))
			continue
		end
		if CENTER[r.kind] and r.w >= 6 then
			local x, y = r.x + r.w // 2 - 1, r.y + r.h // 2
			local i = Nav.index(x, y)
			taken[i], nav.soft[i] = true, true
			Props.Center[CENTER[r.kind]](furniture, CFrame.new(Nav.toWorld(x, y)))
		end
		if r.kind == "generator" then
			out.generator = Props.generator(furniture, pop().base, fuseCount)
		elseif r.id == safeRoom then
			out.safe = Props.safe(furniture, pop().base)
			out.safe.room = r.id
		elseif r.id == "Палата 13" then
			out.board = Props.board(furniture, pop().base)
		end
		if isValveRoom[r.id] then
			local valve = Props.valve(furniture, pop().base)
			valve.room = r.id
			table.insert(out.valves, valve)
		end
		local closetSlot = pop()
		if closetSlot then
			table.insert(out.closets, Props.closet(furniture, closetSlot.base))
		end
		local kinds = KINDS[r.kind]
		local beds = out.closets
		local count = math.min(#slots, math.max(4, math.floor(#slots * 0.62)))
		local start = math.random(#kinds)
		for i = 1, count do
			local slot = pop()
			if not slot then
				break
			end
			local kind = kinds[(start + i) % #kinds + 1]
			local places, hideout = Props.Furniture[kind](furniture, slot.base)
			for _, place in places do
				place.room = r.id
				table.insert(if place.top then out.tops[r.zone] else out.spots[r.zone], place)
			end
			if hideout then
				-- під ліжко можна залізти, лише якщо перед ним вільно, щоб було куди вилізти
				local p = hideout.outside.Position
				local cell = Nav.index(Nav.toCell(p))
				if not nav:isSolid(Nav.toCell(p)) and not nav.soft[cell] then
					for k, other in slots do
						if other.cell == cell then
							table.remove(slots, k)
							break
						end
					end
					table.insert(beds, hideout)
				end
			end
		end
		-- напис на вільній стіні
		if slots[1] and math.random() < 0.6 then
			MapBuilder.writing(furniture, slots[1].base)
		end
		table.insert(out.lamps, lamp(folder, center(r, WH - 0.4), 1.1))
	end

	for _, r in MapData.Corridors do
		local slots = wallSlots(nav, r, taken)
		local closets = if r.w * r.h >= 30 then 2 else 1
		for i = 1, math.min(#slots, closets + 3) do
			local slot = table.remove(slots)
			claim(slot)
			if i <= closets then
				table.insert(out.closets, Props.closet(furniture, slot.base))
			elseif math.random() < 0.5 then
				local kinds = KINDS.corridor
				Props.Furniture[kinds[math.random(#kinds)]](furniture, slot.base)
			else
				MapBuilder.writing(furniture, slot.base)
			end
		end
		local long = math.max(r.w, r.h)
		local n = math.max(1, long // 7)
		for i = 1, n do
			local t = (i - 0.5) / n * long
			local pos = MapData.ORIGIN
				+ Vector3.new(
					(r.x - 1 + (if r.w > r.h then t else r.w / 2)) * CELL,
					WH - 0.4,
					(r.y - 1 + (if r.w > r.h then r.h / 2 else t)) * CELL
				)
			table.insert(out.lamps, lamp(folder, pos, 0.9))
		end
	end

	-- місячне світло за виходом
	out.moon = part(folder, "Moon", Vector3.new(CELL * 2, WH, 0.4), CFrame.new(center(MapData.Porch, WH / 2) + Vector3.new(0, 0, CELL / 2 - 0.2)), C(26, 30, 40), M.Neon)
	Props.light(out.moon, C(160, 190, 235), 40, 1.5)

	shuffle(out.valves)
	for z = 1, 3 do
		shuffle(out.spots[z])
		shuffle(out.tops[z])
	end
	folder.Parent = parent
	return out
end

function MapBuilder.writing(parent, base)
	local p = part(parent, "Writing", Vector3.new(5.6, 2.4, 0.05), base * CFrame.new(0, 7.2, -0.12), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1, CanCollide = false })
	local label = Props.text(p, Enum.NormalId.Front, WRITINGS[math.random(#WRITINGS)], C(112, 10, 8), Enum.Font.Oswald, 0.12)
	label.Rotation = math.random(-5, 5)
	return p
end

return MapBuilder
