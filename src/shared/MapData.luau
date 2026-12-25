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

local MapData = {
	W = 46,
	H = 34,
	CELL = 6,
	WALL_H = 13,
	ORIGIN = Vector3.new(0, 0, 0),
	LOBBY = Vector3.new(130, 0, -420),
	LIMBO = Vector3.new(130, -200, 100),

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

	Porch = rect(12, 34, 2, 1),
	Start = rect(12, 30, 2, 2),
	MonsterStart = { x = 6, y = 4 }, -- склад у дальньому кутку
}

return MapData
