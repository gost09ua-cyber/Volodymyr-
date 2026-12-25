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
	reception = { "desk", "pew", "cabinet", "cupboard", "wheelchair" },
	laundry = { "shelf", "crate", "cupboard", "sink", "cabinet" },
	chapel = { "altar", "pew", "pew", "pew", "cabinet" },
	ward = { "bed", "cabinet", "bed", "desk", "wheelchair" },
	kitchen = { "sink", "shelf", "cupboard", "desk" },
	generator = { "crate", "cabinet", "shelf", "cupboard" },
	storage = { "shelf", "shelf", "crate", "cabinet", "desk" },
	nursery = { "crib", "crib", "cabinet", "cupboard", "desk" },
	surgery = { "gurney", "cabinet", "cupboard", "shelf" },
	lab = { "shelf", "desk", "cabinet", "gurney", "sink" },
	bath = { "bathtub", "sink", "bathtub", "sink", "cabinet" },
	morgue = { "gurney", "gurney", "cabinet", "gurney" },
	dolls = { "mannequin", "mannequin", "crate", "mannequin", "shelf" },
	office = { "desk", "shelf", "cabinet", "cupboard" },
	boiler = { "tank", "crate", "tank", "shelf", "cabinet" },
	corridor = { "wheelchair", "gurney", "cabinet" },
}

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
	local W, H = MapData.W * CELL, MapData.H * CELL
	local mid = MapData.ORIGIN + Vector3.new(W / 2, 0, H / 2)
	part(folder, "Floor", Vector3.new(W, 2, H), CFrame.new(mid - Vector3.new(0, 1, 0)), C(52, 52, 50), M.Concrete)
	part(folder, "Ceiling", Vector3.new(W, 1, H), CFrame.new(mid + Vector3.new(0, WH + 0.5, 0)), C(46, 46, 44), M.Concrete)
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
		return nav:isSolid(x, y) and not isDoor[Nav.index(x, y)]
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
	}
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
		if r.kind == "generator" then
			out.generator = Props.generator(furniture, pop().base, fuseCount)
		elseif r.kind == "reception" then
			-- сейф на стіні навпроти старту: його видно з першої секунди
			local start, best = center(MapData.Start), 1
			local function far(slot)
				return slot.base.Position.Z + math.abs(slot.base.Position.X - start.X) * 0.1
			end
			for i, slot in slots do
				if far(slot) < far(slots[best]) then
					best = i
				end
			end
			local slot = table.remove(slots, best)
			claim(slot)
			out.safe = Props.safe(furniture, slot.base)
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
	local moon = part(folder, "Moon", Vector3.new(CELL * 2, 11, 0.4), CFrame.new(center(MapData.Porch, 5.5) + Vector3.new(0, 0, CELL / 2 - 0.2)), C(150, 180, 220), M.Neon)
	Props.light(moon, C(160, 190, 235), 40, 1.5)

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
