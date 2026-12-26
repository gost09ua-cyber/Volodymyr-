--!strict
-- Сітка карти: хто де стоїть, хто кого бачить, і пошук шляху (A*).
local MapData = require(script.Parent.MapData)

local W, H, CELL = MapData.W, MapData.H, MapData.CELL
local ORIGIN = MapData.ORIGIN

local Nav = {}
Nav.__index = Nav

export type Nav = typeof(setmetatable(
	{} :: {
		solid: { boolean }, -- стіна
		soft: { boolean }, -- меблі (монстр їх обходить, якщо може)
		opening: { boolean },
		links: { [number]: number }, -- сходи: клітинка на одному поверсі -> клітинка на іншому
	},
	Nav
))

local function index(cx: number, cy: number): number
	return (cy - 1) * W + cx
end
Nav.index = index

function Nav.new(): Nav
	local solid, soft, opening = table.create(W * H, true), table.create(W * H, false), table.create(W * H, false)
	local function carve(r: MapData.Rect, isOpening: boolean?)
		for y = r.y, r.y + r.h - 1 do
			for x = r.x, r.x + r.w - 1 do
				solid[index(x, y)] = false
				if isOpening then
					opening[index(x, y)] = true
				end
			end
		end
	end
	for _, r in MapData.Rooms do
		carve(r :: any)
	end
	for _, r in MapData.Corridors do
		carve(r :: any)
	end
	for _, r in MapData.Openings do
		carve(r, true)
	end
	carve(MapData.Porch)
	local s = MapData.Stairs
	local low, high = index(s.x, s.y), index(s.x, s.up)
	return setmetatable({ solid = solid, soft = soft, opening = opening, links = { [low] = high, [high] = low } }, Nav)
end

function Nav.setDoor(self: Nav, door: MapData.Door, isOpen: boolean)
	for y = door.y, door.y + door.h - 1 do
		for x = door.x, door.x + door.w - 1 do
			self.solid[index(x, y)] = not isOpen
			self.opening[index(x, y)] = true
		end
	end
end

function Nav.isSolid(self: Nav, cx: number, cy: number): boolean
	if cx < 1 or cy < 1 or cx > W or cy > H then
		return true
	end
	return self.solid[index(cx, cy)]
end

function Nav.toCell(pos: Vector3): (number, number)
	return math.floor((pos.X - ORIGIN.X) / CELL) + 1, math.floor((pos.Z - ORIGIN.Z) / CELL) + 1
end

function Nav.toWorld(cx: number, cy: number): Vector3
	return ORIGIN + Vector3.new((cx - 0.5) * CELL, 0, (cy - 0.5) * CELL)
end

function Nav.floorAt(cy: number): number
	return if cy > MapData.FLOOR_ROWS then 2 else 1
end

function Nav.isOpenAt(self: Nav, pos: Vector3): boolean
	local cx, cy = Nav.toCell(pos)
	return not self:isSolid(cx, cy)
end

-- чи є пряма видимість між точками (рахуються лише стіни)
function Nav.los(self: Nav, a: Vector3, b: Vector3): boolean
	local dx, dz = b.X - a.X, b.Z - a.Z
	local dist = math.sqrt(dx * dx + dz * dz)
	local steps = math.max(1, math.ceil(dist / 1.5))
	for i = 0, steps do
		local t = i / steps
		local cx = math.floor((a.X + dx * t - ORIGIN.X) / CELL) + 1
		local cz = math.floor((a.Z + dz * t - ORIGIN.Z) / CELL) + 1
		if self:isSolid(cx, cz) then
			return false
		end
	end
	return true
end

-- чи пройде тіло радіуса r по прямій
function Nav.clear(self: Nav, a: Vector3, b: Vector3, r: number): boolean
	local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if d.Magnitude < 0.01 then
		return true
	end
	local side = Vector3.new(-d.Z, 0, d.X).Unit * r
	return self:los(a + side, b + side) and self:los(a - side, b - side)
end

function Nav.nearestOpen(self: Nav, cx: number, cy: number): (number?, number?)
	if not self:isSolid(cx, cy) then
		return cx, cy
	end
	for r = 1, 3 do
		for y = cy - r, cy + r do
			for x = cx - r, cx + r do
				if not self:isSolid(x, y) then
					return x, y
				end
			end
		end
	end
	return nil, nil
end

local DX, DY = { 1, -1, 0, 0 }, { 0, 0, 1, -1 }

-- Повертає список точок у світі або nil, якщо шляху немає
function Nav.path(self: Nav, from: Vector3, to: Vector3): { Vector3 }?
	local sx, sy = self:nearestOpen(Nav.toCell(from))
	local gx, gy = self:nearestOpen(Nav.toCell(to))
	if not sx or not sy or not gx or not gy then
		return nil
	end
	local start, goal = index(sx, sy), index(gx, gy)
	local g: { [number]: number } = { [start] = 0 }
	local came: { [number]: number } = {}
	local closed: { [number]: boolean } = {}
	-- двійкова купа
	local heapN: { number }, heapF: { number }, n = { start }, { 0 }, 1
	while n > 0 do
		local cur = heapN[1]
		heapN[1], heapF[1] = heapN[n], heapF[n]
		heapN[n], heapF[n] = nil :: any, nil :: any
		n -= 1
		local i = 1
		while true do
			local l, small = i * 2, i
			if l <= n and heapF[l] < heapF[small] then
				small = l
			end
			if l + 1 <= n and heapF[l + 1] < heapF[small] then
				small = l + 1
			end
			if small == i then
				break
			end
			heapN[i], heapN[small] = heapN[small], heapN[i]
			heapF[i], heapF[small] = heapF[small], heapF[i]
			i = small
		end
		if cur == goal then
			local out: { Vector3 } = {}
			local c: number? = cur
			while c do
				table.insert(out, 1, Nav.toWorld((c - 1) % W + 1, (c - 1) // W + 1))
				c = came[c]
			end
			return out
		end
		if not closed[cur] then
			closed[cur] = true
			local cx, cy = (cur - 1) % W + 1, (cur - 1) // W + 1
			for k = 1, 5 do
				local x, y
				if k == 5 then
					local link = self.links[cur]
					if not link then
						break
					end
					x, y = (link - 1) % W + 1, (link - 1) // W + 1
				else
					x, y = cx + DX[k], cy + DY[k]
				end
				if not self:isSolid(x, y) then
					local nb = index(x, y)
					local cost = g[cur] + (if self.soft[nb] then 4 else 1)
					if not g[nb] or cost < g[nb] then
						g[nb] = cost
						came[nb] = cur
						n += 1
						heapN[n], heapF[n] = nb, cost + (if Nav.floorAt(y) == Nav.floorAt(gy) then math.abs(x - gx) + math.abs(y - gy) else 0)
						local j = n
						while j > 1 and heapF[j] < heapF[j // 2] do
							local p = j // 2
							heapN[j], heapN[p] = heapN[p], heapN[j]
							heapF[j], heapF[p] = heapF[p], heapF[j]
							j = p
						end
					end
				end
			end
		end
	end
	return nil
end

function Nav.roomAt(cx: number, cy: number): MapData.Room?
	for _, r in MapData.Rooms do
		if cx >= r.x and cx < r.x + r.w and cy >= r.y and cy < r.y + r.h then
			return r
		end
	end
	for _, r in MapData.Corridors do
		if cx >= r.x and cx < r.x + r.w and cy >= r.y and cy < r.y + r.h then
			return r
		end
	end
	return nil
end

-- випадкова вільна клітинка на відстані [minD, maxD] (у клітинках) від точки
function Nav.randomNear(self: Nav, pos: Vector3, minD: number, maxD: number): Vector3?
	local cx, cy = Nav.toCell(pos)
	for _ = 1, 40 do
		local a, d = math.random() * math.pi * 2, minD + math.random() * (maxD - minD)
		local x, y = math.floor(cx + math.cos(a) * d + 0.5), math.floor(cy + math.sin(a) * d + 0.5)
		if not self:isSolid(x, y) and (y < 33 or y > MapData.FLOOR_ROWS) and not self.soft[index(x, y)] then
			return Nav.toWorld(x, y)
		end
	end
	return nil
end

return Nav
