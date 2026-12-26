--!nonstrict
-- ЗБЕРЕЖЕННЯ НАЗАВЖДИ: скільки разів і на якій складності гравець утік, бали, налаштування.
-- Звідси ж статус над головою (Новачок → Легенда палати 13) і таблиця найкращих гравців у дворі.
-- Кожна перемога ДОДАЄТЬСЯ до запису через UpdateAsync, тому два сервери одразу нічого не зіпсують,
-- а якщо запис не прочитався, ми його не перезаписуємо.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Stats = {}
local C = Color3.fromRGB
-- у Studio окрема таблиця, щоб перевірки не псували справжню
local SUFFIX = if RunService:IsStudio() then "_Studio" else ""
local VERSION = 1
local COLORS = { C(190, 190, 184), C(120, 210, 130), C(110, 180, 255), C(255, 80, 60) }
local profiles = {} -- гравець -> { wins, owed, settings, dirty, busy }
local store, ranking
local pending, offline = 0, false

-- ===== запити до сховища: з повторами =====
local function try(fn)
	if offline then
		return false
	end
	pending += 1
	local done, result
	for attempt = 1, 4 do
		done, result = pcall(fn)
		if done then
			break
		end
		if RunService:IsStudio() then
			offline = true -- у Studio не ввімкнено доступ до сховища: граємо без збереження
			print("[Збереження] у Studio вимкнено:", result)
			break
		end
		warn(`[Збереження] спроба {attempt}: {result}`)
		if attempt < 4 then
			task.wait(2 ^ attempt)
		end
	end
	pending -= 1
	return done, result
end
local function open()
	if store then
		return true
	end
	return (try(function()
		ranking = DataStoreService:GetOrderedDataStore("Points" .. SUFFIX)
		store = DataStoreService:GetDataStore("Players" .. SUFFIX)
	end))
end
local function key(player)
	return "u" .. player.UserId
end

-- запис із сховища -> чиста таблиця: нічого зайвого й нічого зламаного
local function clean(data)
	data = if type(data) == "table" then data else {}
	local wins = {}
	for i = 1, #Config.Difficulty do
		wins[i] = if type(data.wins) == "table" then math.max(0, tonumber(data.wins[i]) or 0) else 0
	end
	return { version = VERSION, wins = wins, settings = if type(data.settings) == "table" then data.settings else nil }
end
local function update(player, change)
	if not open() then
		return nil
	end
	local done, result = try(function()
		return store:UpdateAsync(key(player), function(old)
			local data = clean(old)
			change(data)
			return data, { player.UserId }
		end)
	end)
	return if done then clean(result) else nil
end

-- ===== статус і бали =====
function Stats.points(wins)
	local n = 0
	for i, d in Config.Difficulty do
		n += wins[i] * d.Points
	end
	return n
end
-- найважча складність, з якої втік: 1 = ще жодної
function Stats.status(wins)
	local s = 1
	for i in Config.Difficulty do
		s = if wins[i] > 0 then i + 1 else s
	end
	return s
end

local function tag(player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not head or not hum then
		return
	end
	local old = head:FindFirstChild("StatusTag")
	if old then
		old:Destroy()
	end
	-- у лікарні написів над головами немає: темрява має лишатися темрявою
	local lobby = not player:GetAttribute("InMatch")
	hum.DisplayDistanceType = if lobby then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	if not lobby then
		return
	end
	local status = player:GetAttribute("Status") or 1
	local gui = Instance.new("BillboardGui")
	gui.Name = "StatusTag"
	gui.Size = UDim2.fromScale(6, 1.7)
	gui.StudsOffset = Vector3.new(0, 2.1, 0)
	gui.MaxDistance = 90
	for i, line in { { "Status", Config.Statuses[status], COLORS[status] }, { "Who", player.DisplayName, C(236, 230, 214) } } do
		local label = Instance.new("TextLabel")
		label.Name = line[1]
		label.Size = UDim2.fromScale(1, if i == 1 then 0.56 else 0.42)
		label.Position = UDim2.fromScale(0, if i == 1 then 0 else 0.58)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Oswald
		label.TextScaled = true
		label.TextStrokeTransparency = 0.2
		label.TextColor3 = line[3]
		label.Text = line[2]
		label.Parent = gui
	end
	gui.Parent = head
end

local function show(player, profile)
	player:SetAttribute("Points", Stats.points(profile.wins))
	player:SetAttribute("Status", Stats.status(profile.wins))
	tag(player)
end

-- дописуємо в сховище все, чого там ще немає. Не вийшло — лишається в боргу до наступного разу
local function flush(player, p)
	while p.busy do
		task.wait(0.1)
	end
	local owed, settings = table.clone(p.owed), if p.dirty then p.settings else nil
	local wins = false
	for _, n in owed do
		wins = wins or n > 0
	end
	if not wins and not settings then
		return
	end
	p.busy = true
	local saved = update(player, function(data)
		for i, n in owed do
			data.wins[i] += n
		end
		data.settings = settings or data.settings
	end)
	if saved then
		for i, n in owed do
			p.owed[i] -= n
		end
		if p.settings == settings then
			p.dirty = false
		end
	end
	p.busy = false
	if not saved or not wins then
		return
	end
	local points = Stats.points(saved.wins)
	if profiles[player] == p and points >= Stats.points(p.wins) then
		p.wins = saved.wins
		show(player, p)
	end
	try(function()
		return ranking:UpdateAsync(tostring(player.UserId), function(old)
			return math.max(tonumber(old) or 0, points)
		end)
	end)
end

-- гравець утік із лікарні
function Stats.win(player, level)
	local p = profiles[player]
	if not p then
		return
	end
	local before = Stats.status(p.wins)
	p.wins[level] += 1
	p.owed[level] += 1
	show(player, p)
	local now = player:GetAttribute("Status")
	player:SetAttribute("NewStatus", if now > before then now else nil)
	task.spawn(flush, player, p)
end

-- ===== налаштування: клієнт надсилає, ми перевіряємо кожне поле =====
local function level(v)
	return if type(v) == "number" and v == v then math.clamp(math.floor(v), 0, 10) else 10
end
local function checked(s)
	if type(s) ~= "table" then
		return nil
	end
	local right = if type(s.right) == "table" then s.right else {}
	return {
		sound = level(s.sound),
		music = level(s.music),
		soft = s.soft == true,
		right = { Run = right.Run == true, Crouch = right.Crouch == true, Light = right.Light ~= false },
	}
end

local function join(player)
	if profiles[player] then
		return
	end
	local p = { wins = clean(nil).wins, owed = clean(nil).wins, settings = nil, dirty = false, busy = false }
	profiles[player] = p
	show(player, p)
	local function body(char)
		-- довантажуючи вигляд, Roblox підмінює голову на нову: вішаємо напис і на неї
		char.ChildAdded:Connect(function(child)
			if child.Name == "Head" then
				task.defer(tag, player)
			end
		end)
		char:WaitForChild("Head", 10)
		char:WaitForChild("Humanoid", 10)
		tag(player)
	end
	player.CharacterAdded:Connect(body)
	player.CharacterAppearanceLoaded:Connect(function()
		tag(player)
	end)
	if player.Character then
		task.spawn(body, player.Character)
	end
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		tag(player)
	end)
	if not open() then
		return
	end
	local done, data = try(function()
		return store:GetAsync(key(player))
	end)
	if not done or profiles[player] ~= p then
		return
	end
	data = clean(data)
	for i, n in p.owed do
		data.wins[i] += n -- устиг утекти, поки запис читався
	end
	if Stats.points(data.wins) >= Stats.points(p.wins) then
		p.wins = data.wins
		show(player, p)
	end
	local settings = checked(data.settings)
	if settings and not p.dirty then
		p.settings = settings
		Net.send(player, "Saved", settings)
	end
end

local function leave(player)
	local p = profiles[player]
	profiles[player] = nil
	if p then
		flush(player, p)
	end
end

-- ===== таблиця найкращих =====
local names = {}
local function nameOf(id)
	if not names[id] then
		local here = Players:GetPlayerByUserId(id)
		local ok, name = pcall(function()
			return if here then here.Name else Players:GetNameFromUserIdAsync(id)
		end)
		if not ok then
			return "???"
		end
		names[id] = name
	end
	return names[id]
end
-- 10 найкращих: { id, name, points }
function Stats.top()
	if not open() then
		return nil
	end
	local done, page = try(function()
		return ranking:GetSortedAsync(false, 10, 1):GetCurrentPage()
	end)
	if not done then
		return nil
	end
	local list = {}
	for _, row in page do
		local id = tonumber(row.key) or 0
		table.insert(list, { id = id, name = nameOf(id), points = row.value })
	end
	return list
end

function Stats.start()
	Net.onServer("SaveSettings", 2, 8, function(player, settings)
		local p, good = profiles[player], checked(settings)
		if p and good then
			p.settings, p.dirty = good, true
		end
	end)
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
	Players.PlayerRemoving:Connect(leave)
	-- сервер вимикається: дописуємо все
	game:BindToClose(function()
		for player in profiles do
			task.spawn(leave, player)
		end
		local stop = os.clock() + (if RunService:IsStudio() then 3 else 25)
		while pending > 0 and os.clock() < stop do
			task.wait(0.1)
		end
	end)
end

return Stats
