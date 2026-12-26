--!strict
-- План лікарні. 1 клітинка = CELL стадів. Усе решта (стіни, меблі, шлях монстра) рахується звідси.
export type Rect = { x: number, y: number, w: number, h: number }
export type Room = { id: string, x: number, y: number, w: number, h: number, zone: number, kind: string }
export type Door = { id: string, x: number, y: number, w: number, h: number }

local function room(id: string, kind: string, zone: number, x: number, y: number, w: number, h: number): Room
	return { id = id, kind = kind, zone = zone, x = x, y = y, w = w, h = h }
end
local function rect(x: number, y: number, w: number?, h: number?): Rect
	return { x = x, y = y, w = w or 1, h = h or 1 }
end

-- ДРУГИЙ ПОВЕРХ лежить на тій самій сітці, на 47 рядків далі. Між поверхами переносять сходи й ліфт.
local UP = 47
local function up(id: string, kind: string, x: number, y: number, w: number, h: number): Room
	return room(id, kind, 1, x, y + UP, w, h)
end

local MapData = {
	W = 46,
	H = 74,
	FLOOR_H = 34, -- рядків на першому поверсі
	FLOOR_ROWS = UP, -- з якого рядка починається другий
	CELL = 6,
	WALL_H = 13,
	ORIGIN = Vector3.new(0, 0, 0),
	LOBBY = Vector3.new(130, 0, -420),
	-- ліфти в залі приймальні: стань у кабіну, щоб зібрати команду (від центра лобі)
	LIFTS = { Vector3.new(-37, 3, -120.7), Vector3.new(-17, 3, -120.7), Vector3.new(17, 3, -120.7), Vector3.new(37, 3, -120.7) },
	-- дорога в лісі складається з однакових плиток; хто дійде до WRAP, непомітно повертається на одну плитку назад
	TILE = 40,
	TILES = 6,
	ROAD = 84, -- де починається перша плитка
	WRAP = 222,
	LIMBO = Vector3.new(130, -200, 100),
	-- ПРИЇЗД (Arrive.luau): між поверхами на плані лежить подвір'я просто неба, а фасад стоїть перед головним входом
	FRONT = Vector3.new(72, -3, 270), -- та сама лікарня, що й у лобі, лише без сходів
	GATE_X = -24, -- де ворота; далі на захід дорога йде в ліс
	ROAD_Z = 243,

	Rooms = {
		-- ЗОНА 1: старе крило
		room("Приймальня", "reception", 1, 9, 27, 8, 6),
		room("Пральня", "laundry", 1, 2, 25, 5, 6),
		room("Каплиця", "chapel", 1, 19, 25, 5, 7),
		room("Палата 11", "ward", 1, 5, 11, 6, 4),
		room("Палата 12", "ward", 1, 5, 17, 6, 4),
		room("Кухня", "kitchen", 1, 15, 11, 5, 4),
		room("Генераторна", "generator", 1, 15, 17, 5, 4),
		room("Склад", "storage", 1, 4, 2, 6, 5),
		room("Дитяча", "nursery", 1, 15, 2, 6, 5),
		room("Сходи", "stairs", 1, 8, 24, 3, 2),
		room("Ліфт", "lift", 1, 15, 24, 3, 2),
		-- ДРУГИЙ ПОВЕРХ (теж зона 1: відкритий від початку)
		up("Сходи", "stairs", 8, 24, 3, 2),
		up("Ліфт", "lift", 15, 24, 3, 2),
		up("Палата 21", "ward", 2, 11, 4, 4),
		up("Палата 22", "ward", 7, 11, 4, 4),
		up("Палата 23", "ward", 2, 17, 4, 4),
		up("Палата 24", "ward", 7, 17, 4, 4),
		up("Реанімація", "icu", 15, 11, 8, 4),
		up("Аптека", "pharmacy", 15, 17, 3, 4),
		up("Процедурна", "treatment", 19, 17, 4, 4),
		up("Їдальня", "canteen", 2, 2, 7, 5),
		up("Ординаторська", "staff", 10, 2, 5, 5),
		up("Кабінет лікаря", "office", 16, 2, 7, 5),
		-- ЗОНА 2: операційний блок
		room("Операційна", "surgery", 2, 25, 2, 7, 5),
		room("Лабораторія", "lab", 2, 33, 2, 6, 5),
		room("Душова", "bath", 2, 40, 2, 6, 5),
		room("Рентген", "surgery", 2, 28, 11, 6, 3),
		room("Архів", "storage", 2, 35, 11, 7, 3),
		-- ЗОНА 3: палата 13
		room("Морг", "morgue", 3, 28, 21, 7, 4),
		room("Склад манекенів", "dolls", 3, 36, 21, 6, 4),
		room("Кабінет директора", "office", 3, 26, 29, 7, 4),
		room("Котельня", "boiler", 3, 34, 29, 6, 4),
		room("Палата 13", "ward", 3, 41, 29, 5, 4),
	} :: { Room },

	Corridors = {
		room("Коридор A", "corridor", 1, 12, 4, 2, 23),
		room("Коридор B", "corridor", 1, 2, 8, 21, 2),
		room("Коридор C", "corridor", 1, 2, 22, 21, 2),
		room("Коридор D", "corridor", 1, 2, 8, 2, 16),
		room("Коридор E", "corridor", 1, 21, 8, 2, 16),
		up("Коридор 2A", "corridor", 12, 8, 2, 16),
		up("Коридор 2B", "corridor", 2, 8, 21, 2),
		up("Коридор 2C", "corridor", 2, 22, 21, 2),
		room("Коридор F", "corridor", 2, 24, 8, 21, 2),
		room("Коридор G", "corridor", 2, 25, 15, 20, 2),
		room("Коридор H", "corridor", 2, 25, 8, 2, 9),
		room("Коридор I", "corridor", 2, 43, 8, 2, 9),
		room("Коридор J", "corridor", 3, 25, 18, 20, 2),
		room("Коридор K", "corridor", 3, 25, 26, 20, 2),
		room("Коридор L", "corridor", 3, 25, 18, 2, 10),
		room("Коридор M", "corridor", 3, 43, 18, 2, 10),
	} :: { Room },

	-- прорізи в стінах
	Openings = {
		rect(4, 12), rect(11, 13), rect(8, 21), rect(11, 18), -- палати 11, 12
		rect(14, 12), rect(20, 13), rect(20, 18), rect(14, 19), -- кухня, генераторна
		rect(6, 7), rect(10, 5, 2, 1), rect(17, 7), rect(14, 4), -- склад, дитяча
		rect(4, 24), rect(21, 24), rect(7, 29, 2, 1), rect(17, 29, 2, 1), -- пральня, каплиця
		-- другий поверх
		rect(3, 10 + UP), rect(11, 13 + UP), rect(6, 12 + UP), rect(4, 15 + UP, 1, 2), rect(9, 15 + UP, 1, 2),
		rect(4, 21 + UP), rect(9, 21 + UP), rect(11, 18 + UP),
		rect(14, 13 + UP), rect(20, 10 + UP), rect(14, 18 + UP), rect(16, 21 + UP), rect(20, 21 + UP), rect(18, 19 + UP),
		rect(5, 7 + UP), rect(12, 7 + UP), rect(19, 7 + UP), rect(9, 4 + UP), rect(15, 4 + UP),
		-- операційний блок і палата 13
		rect(28, 7), rect(35, 7), rect(42, 7), rect(32, 4), rect(39, 4),
		rect(30, 10), rect(32, 14), rect(38, 10), rect(36, 14),
		rect(30, 20), rect(33, 25), rect(38, 20), rect(40, 25),
		rect(29, 28), rect(36, 28), rect(43, 28), rect(33, 30),
	} :: { Rect },

	-- замкнені двері: спочатку це стіна
	Doors = {
		{ id = "Red", x = 23, y = 8, w = 1, h = 2 },
		{ id = "Blue", x = 34, y = 17, w = 2, h = 1 },
		{ id = "Bolt", x = 24, y = 26, w = 1, h = 1 },
		{ id = "Exit", x = 12, y = 33, w = 2, h = 1 },
	} :: { Door },

	-- сходи: клітинка внизу і клітинка нагорі
	Stairs = { x = 9, y = 24, up = 24 + UP },
	Porch = rect(12, 34, 2, 1),
	Start = rect(12, 30, 2, 2),
	MonsterStart = { x = 6, y = 4 }, -- склад у дальньому кутку
}

return MapData
