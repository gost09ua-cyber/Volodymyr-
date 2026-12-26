--!nocheck
-- Невеликий емулятор рушія Roblox із віртуальним часом: дозволяє ганяти сервер і клієнт без Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local rbx = require("@lune/roblox")

local Mock = { now = 0, errors = {}, warnings = {} }

-- у Lune 0.10 CFrame.lookAt помиляється для напрямку +Z, тому рахуємо самі
Mock.CFrame = setmetatable({
	lookAt = function(at, target, upward)
		local back = (at - target).Unit
		local right = (upward or rbx.Vector3.yAxis):Cross(back)
		right = if right.Magnitude < 1e-4 then rbx.Vector3.xAxis else right.Unit
		local up = back:Cross(right)
		return rbx.CFrame.new(at.X, at.Y, at.Z, right.X, up.X, back.X, right.Y, up.Y, back.Y, right.Z, up.Z, back.Z)
	end,
}, { __index = rbx.CFrame })

-- ===== планувальник =====
local queue = {}
local function report(err, co)
	table.insert(Mock.errors, tostring(err) .. "\n" .. (co and debug.traceback(co) or ""))
end
local function resume(co, ...)
	if coroutine.status(co) == "dead" then
		return
	end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		report(err, co)
	end
end
local task = {}
function task.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	resume(co, ...)
	return co
end
function task.delay(t, f, ...)
	local args = table.pack(...)
	local co = coroutine.create(f)
	table.insert(queue, { at = Mock.now + (t or 0), co = co, args = args })
	return co
end
function task.defer(f, ...)
	return task.delay(0, f, ...)
end
function task.wait(t)
	local start = Mock.now
	table.insert(queue, { at = Mock.now + math.max(t or 0, 0.001), co = coroutine.running(), args = table.pack() })
	coroutine.yield()
	return Mock.now - start
end
Mock.task = task

-- ===== сигнали =====
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ list = {}, waiting = {} }, Signal)
end
function Signal:Connect(fn)
	local c = { fn = fn, Connected = true }
	function c.Disconnect()
		c.Connected = false
		local i = table.find(self.list, c)
		if i then
			table.remove(self.list, i)
		end
	end
	table.insert(self.list, c)
	return c
end
function Signal:Wait()
	table.insert(self.waiting, coroutine.running())
	return coroutine.yield()
end
function Signal:Fire(...)
	local w = self.waiting
	self.waiting = {}
	for _, co in w do
		resume(co, ...)
	end
	for _, c in table.clone(self.list) do
		if c.Connected then
			task.spawn(c.fn, ...)
		end
	end
end

-- ===== Instance =====
local SIGNALS = {}
for _, n in { "Triggered", "Died", "CharacterAdded", "PlayerAdded", "PlayerRemoving", "Heartbeat", "RenderStepped", "OnServerEvent", "OnClientEvent", "InputBegan", "InputEnded", "Activated", "AttributeChanged", "PromptGamePassPurchaseFinished", "DescendantAdded", "ChildAdded", "CharacterAppearanceLoaded" } do
	SIGNALS[n] = true
end
local DEFAULTS = {
	Part = { Size = rbx.Vector3.new(4, 1, 2), CFrame = rbx.CFrame.new(), Anchored = false, Transparency = 0, AssemblyLinearVelocity = rbx.Vector3.zero },
	Humanoid = { WalkSpeed = 16, CameraOffset = rbx.Vector3.zero, Health = 100 },
	Camera = { CFrame = rbx.CFrame.new(), CameraType = rbx.Enum.CameraType.Custom },
	ProximityPrompt = { Enabled = true, ActionText = "Interact", ObjectText = "" },
	TextLabel = { Text = "Label" },
	TextButton = { Text = "Button" },
	Sound = { Volume = 0.5, PlaybackSpeed = 1 },
	ScreenGui = { AbsoluteSize = rbx.Vector2.new(1280, 720) },
	GuiService = { TopbarInset = { Min = rbx.Vector2.new(164, 0), Max = rbx.Vector2.new(1280, 58) } }, -- вільне місце праворуч від значків Roblox
}
local SUBCLASS = { Part = { BasePart = true, PVInstance = true }, Model = { PVInstance = true }, SpawnLocation = { Part = true, BasePart = true } }

local methods = {}
local meta = {}
local tags = {}
Mock.instanceCount = 0

local function new(class)
	local self = setmetatable({}, meta)
	rawset(self, "_p", { ClassName = class, Name = class })
	rawset(self, "_kids", {})
	rawset(self, "_attr", {})
	rawset(self, "_sig", {})
	rawset(self, "_dead", false)
	Mock.instanceCount += 1
	return self
end
local function kidsSignal(self, name)
	local s = self._sig[name]
	if not s then
		s = newSignal()
		self._sig[name] = s
	end
	return s
end
meta.__index = function(self, key)
	if methods[key] then
		return methods[key]
	end
	local p = rawget(self, "_p")
	if key == "Position" and p.CFrame then
		return p.CFrame.Position
	end
	if p[key] ~= nil then
		return p[key]
	end
	if SIGNALS[key] then
		return kidsSignal(self, key)
	end
	local class = if p.ClassName == "SpawnLocation" then "Part" else p.ClassName
	local d = DEFAULTS[class]
	if d and d[key] ~= nil then
		return d[key]
	end
	if class == "Part" and key == "Position" then
		return rbx.Vector3.zero
	end
	for _, k in rawget(self, "_kids") do
		if k._p.Name == key then
			return k
		end
	end
	return nil
end
meta.__newindex = function(self, key, value)
	local p = rawget(self, "_p")
	if key == "Parent" then
		assert(not (rawget(self, "_dead") and value), "Parent знищеного об'єкта заблоковано: " .. p.Name)
		local old = p.Parent
		if old then
			local i = table.find(old._kids, self)
			if i then
				table.remove(old._kids, i)
			end
		end
		p.Parent = value
		if value then
			table.insert(value._kids, self)
			local up = value
			while up do
				local sig = rawget(up, "_sig").DescendantAdded
				if sig then
					sig:Fire(self)
					for _, d in self:GetDescendants() do
						sig:Fire(d)
					end
				end
				up = up.Parent
			end
		end
		return
	end
	if key == "Size" and p.ClassName == "Part" then
		assert(value.X >= 0.01 and value.Y >= 0.01 and value.Z >= 0.01 and value.X < 2048, "дивний розмір " .. tostring(value))
	end
	if key == "CFrame" then
		local v = value.Position
		assert(v.X == v.X and v.Y == v.Y and v.Z == v.Z, "NaN у CFrame " .. p.Name)
	end
	local changed = p[key] ~= value
	p[key] = value
	local sig = rawget(self, "_sig")["prop:" .. key]
	if sig and changed then
		sig:Fire()
	end
end
meta.__tostring = function(self)
	return self._p.Name
end

function methods:GetChildren()
	return table.clone(self._kids)
end
function methods:GetDescendants()
	local out = {}
	local function walk(i)
		for _, k in i._kids do
			table.insert(out, k)
			walk(k)
		end
	end
	walk(self)
	return out
end
function methods:FindFirstChild(name, deep) -- deep: і в дітях дітей, як у Roblox
	for _, k in self._kids do
		if k._p.Name == name then
			return k
		end
		local inner = deep and k:FindFirstChild(name, true)
		if inner then
			return inner
		end
	end
	return nil
end
function methods:WaitForChild(name)
	local c = self:FindFirstChild(name)
	while not c do
		task.wait(0.05)
		c = self:FindFirstChild(name)
	end
	return c
end
function methods:GetPropertyChangedSignal(prop)
	return kidsSignal(self, "prop:" .. prop)
end
function methods:IsA(class)
	local c = self._p.ClassName
	return c == class or (SUBCLASS[c] ~= nil and SUBCLASS[c][class] == true)
end
function methods:FindFirstChildOfClass(class)
	for _, k in self._kids do
		if k._p.ClassName == class then
			return k
		end
	end
	return nil
end
function methods:Destroy()
	if self._dead then
		return
	end
	for _, k in table.clone(self._kids) do
		k:Destroy()
	end
	self.Parent = nil
	for _, list in tags do
		list[self] = nil
	end
	rawset(self, "_dead", true)
end
function methods:SetAttribute(k, v)
	if self._attr[k] == v then
		return
	end
	self._attr[k] = v
	kidsSignal(self, "attr:" .. k):Fire()
	kidsSignal(self, "AttributeChanged"):Fire(k)
end
function methods:GetAttribute(k)
	return self._attr[k]
end
function methods:GetAttributeChangedSignal(k)
	return kidsSignal(self, "attr:" .. k)
end
function methods:PivotTo(cf)
	local root = self:FindFirstChild("HumanoidRootPart") or self._p.PrimaryPart
	root.CFrame = cf
end
function methods:GetPivot()
	local root = self:FindFirstChild("HumanoidRootPart") or self._p.PrimaryPart
	return if root then root.CFrame else self.CFrame
end
function methods:Play()
	if Mock.onPlay then
		Mock.onPlay(self)
	end
end
-- підлога є всюди нижче за 5 студів
Mock.floor = "Concrete"
function methods:Raycast(from, dir)
	return if from.Y < 8 and from.Y + dir.Y < 0 then { Material = rbx.Enum.Material[Mock.floor], Position = rbx.Vector3.new(from.X, 0, from.Z) } else nil
end
function methods:SetTeleportData(d)
	self._p.Data = d
end
function methods:GetJoinData()
	return { TeleportData = Mock.teleportData, SourcePlaceId = Mock.sourcePlace }
end
function methods:ScaleTo(n)
	local hum = self:FindFirstChildOfClass("Humanoid")
	local k = n / (self._p.Scale or 1)
	hum.WalkSpeed, hum.JumpPower = (hum.WalkSpeed or 16) * k, (hum.JumpPower or 50) * k -- так робить і Roblox
	self._p.Scale = n
end
function methods:LoadCharacter()
	Mock.spawnCharacter(self)
end
function methods:FireClient(player, ...)
	Mock.clientLog(player, self._p.Name, ...)
	if player == Mock.localPlayer then
		self.OnClientEvent:Fire(...)
	end
end
function methods:FireServer(...)
	self.OnServerEvent:Fire(Mock.localPlayer, ...)
end
function methods:BulkMoveTo(parts, cfs)
	assert(#parts == #cfs, "BulkMoveTo: різна довжина")
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end
Mock.new = new
function Mock.clientLog() end

-- ===== сервіси =====
local services = {}
local function service(name)
	if not services[name] then
		services[name] = new(name)
		services[name].Name = name
	end
	return services[name]
end
Mock.service = service
local ws = service("Workspace")
ws.CurrentCamera = new("Camera")
ws.CurrentCamera.Parent = ws
ws.CurrentCamera.ViewportSize = rbx.Vector2.new(1280, 720)
rawset(ws.CurrentCamera, "WorldToViewportPoint", function(_, p)
	return rbx.Vector3.new(p.X, 300, 10), true
end)

local playersSvc = service("Players")
local list = {}
rawset(playersSvc, "GetPlayers", function()
	return table.clone(list)
end)
rawset(service("CollectionService"), "AddTag", function(_, inst, tag)
	tags[tag] = tags[tag] or {}
	tags[tag][inst] = true
end)
rawset(service("CollectionService"), "RemoveTag", function(_, inst, tag)
	if tags[tag] then
		tags[tag][inst] = nil
	end
end)
rawset(service("CollectionService"), "GetTagged", function(_, tag)
	local out = {}
	for inst in tags[tag] or {} do
		table.insert(out, inst)
	end
	return out
end)
rawset(service("TweenService"), "Create", function(_, inst, info, goal)
	return { Play = function()
		task.delay(info.t or 0, function()
			if not inst._dead then
				for k, v in goal do
					inst[k] = v
				end
			end
		end)
	end }
end)
rawset(service("Debris"), "AddItem", function(_, inst, t)
	task.delay(t, function()
		inst:Destroy()
	end)
end)
local tp = service("TeleportService")
Mock.teleports = {}
rawset(tp, "TeleportAsync", function(_, place, players, options)
	table.insert(Mock.teleports, { place = place, players = players, options = options })
	if Mock.failTeleport then
		error("тестова помилка телепорту")
	end
end)
rawset(service("MarketplaceService"), "UserOwnsGamePassAsync", function()
	return false
end)

-- сховище: у пам'яті, спільне для всіх «серверів» тесту
Mock.stores = {}
Mock.closers = {}
local function storage(name)
	Mock.stores[name] = Mock.stores[name] or {}
	local data = Mock.stores[name]
	local s = {}
	local function check()
		if Mock.failStore then
			error("тестова помилка сховища")
		end
	end
	function s.GetAsync(_, k)
		check()
		return data[k]
	end
	function s.UpdateAsync(_, k, fn)
		check()
		local v = fn(data[k])
		data[k] = v
		return v
	end
	function s.GetSortedAsync(_, up, size)
		check()
		local list = {}
		for k, v in data do
			table.insert(list, { key = k, value = v })
		end
		table.sort(list, function(a, b)
			return a.value > b.value
		end)
		return { GetCurrentPage = function()
			return table.move(list, 1, math.min(size, #list), 1, {})
		end }
	end
	return s
end
for _, method in { "GetDataStore", "GetOrderedDataStore" } do
	rawset(service("DataStoreService"), method, function(_, name)
		return storage(name)
	end)
end
rawset(playersSvc, "GetPlayerByUserId", function()
	return nil
end)
rawset(playersSvc, "GetNameFromUserIdAsync", function(_, id)
	return "User" .. id
end)

local renderSteps = {}
function Mock.spawnCharacter(player)
	if player.Character then
		player.Character:Destroy()
	end
	local char = new("Model")
	char.Name = player.Name
	for _, n in { "HumanoidRootPart", "Head" } do
		local p = new("Part")
		p.Name = n
		p.CFrame = rbx.CFrame.new(130, 3, -368)
		p.Parent = char
	end
	new("Humanoid").Parent = char
	char.Parent = ws
	player.Character = char
	player.CharacterAdded:Fire(char)
	if Mock.lateSpawn then
		-- як на справжньому сервері: Roblox сам ставить персонажа на спавн уже ПІСЛЯ CharacterAdded
		task.delay(0.5, function()
			if player.Character == char then
				char.HumanoidRootPart.CFrame = rbx.CFrame.new(130, 3, -368)
			end
		end)
	end
end
function Mock.addPlayer(name)
	local p = new("Player")
	p.Name = name
	p.DisplayName = name
	p.UserId = #list + 1
	local gui = new("PlayerGui")
	gui.Name = "PlayerGui"
	gui.Parent = p
	p.Parent = playersSvc
	table.insert(list, p)
	playersSvc.PlayerAdded:Fire(p)
	Mock.spawnCharacter(p)
	return p
end
function Mock.removePlayer(p)
	table.remove(list, table.find(list, p))
	playersSvc.PlayerRemoving:Fire(p)
	if p.Character then
		p.Character:Destroy()
	end
	p.Parent = nil
end

-- ===== завантаження скриптів =====
local function buildTree(dir, name, parent, class)
	local m = new(class)
	m.Name = name
	m.Parent = parent
	for _, f in fs.readDir(dir) do
		if string.match(f, "%.luau$") and not string.match(f, "^init") then
			local c = new("ModuleScript")
			c.Name = string.gsub(f, "%.luau$", "")
			rawget(c, "_p").File = dir .. "/" .. f
			rawget(c, "_p").Code = fs.readFile(dir .. "/" .. f)
			c.Parent = m
		elseif string.match(f, "^init") then
			rawget(m, "_p").File = dir .. "/" .. f
			rawget(m, "_p").Code = fs.readFile(dir .. "/" .. f)
		end
	end
	return m
end

function Mock.context(isServer)
	local ctx = { cache = {} }
	local run = new("RunService")
	rawset(run, "IsServer", function()
		return isServer
	end)
	rawset(run, "IsStudio", function()
		return Mock.studio
	end)
	rawset(run, "BindToRenderStep", function(_, name, _, fn)
		renderSteps[name] = fn
	end)
	ctx.run = run
	local game = setmetatable({
		PrivateServerId = Mock.privateId or "",
		PrivateServerOwnerId = 0,
		PlaceId = 42,
		IsLoaded = function()
			return true
		end,
		BindToClose = function(_, fn)
			table.insert(Mock.closers, fn)
		end,
		GetService = function(_, name)
			return if name == "RunService" then run else service(name)
		end,
	}, {})
	local env = {
		game = game,
		workspace = ws,
		task = task,
		Instance = { new = function(class)
			return new(class)
		end },
		RaycastParams = { new = function()
			return {}
		end },
		TweenInfo = { new = function(t, _, _, _, _, delay)
			return { t = (t or 1) + (delay or 0) }
		end },
		Vector3 = rbx.Vector3, Vector2 = rbx.Vector2, CFrame = Mock.CFrame, Color3 = rbx.Color3,
		UDim = rbx.UDim, UDim2 = rbx.UDim2, Enum = rbx.Enum, NumberSequence = rbx.NumberSequence, NumberSequenceKeypoint = rbx.NumberSequenceKeypoint, NumberRange = rbx.NumberRange, ColorSequence = rbx.ColorSequence,
		os = setmetatable({ clock = function()
			return Mock.now
		end }, { __index = os }),
		warn = function(...)
			local s = ""
			for _, v in { ... } do
				s ..= tostring(v) .. " "
			end
			table.insert(Mock.warnings, s)
		end,
	}
	function ctx.require(m)
		if ctx.cache[m] == nil then
			ctx.cache[m] = ctx.load(m)
		end
		return ctx.cache[m]
	end
	env.require = ctx.require
	function ctx.load(m)
		local file = rawget(m, "_p").File
		local e = table.clone(env)
		e.script = m
		return luau.load(rawget(m, "_p").Code, { debugName = file, environment = e, injectGlobals = true, codegenEnabled = true })()
	end
	return ctx
end

function Mock.setup()
	buildTree("src/shared", "Shared", service("ReplicatedStorage"), "Folder")
	buildTree("src/lang", "Languages", service("ReplicatedStorage"), "Folder")
	Mock.serverTree = buildTree("src/server", "Server", service("ServerScriptService"), "Script")
	Mock.clientTree = buildTree("src/client", "Client", service("StarterPlayer"), "LocalScript")
end

-- крок віртуального часу
function Mock.tick(dt, contexts)
	Mock.now += dt
	local due = {}
	for i = #queue, 1, -1 do
		if queue[i].at <= Mock.now then
			table.insert(due, table.remove(queue, i))
		end
	end
	table.sort(due, function(a, b)
		return a.at < b.at
	end)
	for _, q in due do
		resume(q.co, table.unpack(q.args, 1, q.args.n))
	end
	for _, c in contexts do
		c.run.Heartbeat:Fire(dt)
		if c.client then
			c.run.RenderStepped:Fire(dt)
			for _, fn in renderSteps do
				fn(dt)
			end
		end
	end
end

return Mock
