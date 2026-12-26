--!nonstrict
-- РЮКЗАК (значок 🎒, на комп'ютері клавіша B): що тримати в руках — ліхтарик чи стару відеокамеру, і що команда вже знайшла.
-- Камера бачить у темряві зеленим «нічним» зображенням і не світить, але батарейку їсть швидше.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local Controls = require(script.Parent.Controls)

local Bag = {}
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local GEAR = { { "light", "🔦", "Ліхтарик", "Light" }, { "camera", "📹", "Стара камера", "Film" } }
local FOUND = { { "fuses", "⚡", "Запобіжник" }, { "red", "🗝", "Червоний ключ" }, { "blue", "🗝", "Синій ключ" }, { "exit", "🔑", "Головний ключ" }, { "tags", "🏷", "Бирки" } }

-- видошукач: рамка, REC, час запису, смуги старої плівки
local function viewfinder()
	local film = make("Frame", { Name = "Film", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, Hud.matchFrame())
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			local px, py = 0.27 + x * 0.46, 0.18 + y * 0.56
			make("Frame", { Name = "Corner", AnchorPoint = Vector2.new(x, y), Position = UDim2.fromScale(px, py), Size = UDim2.new(0.05, 0, 0, 2), BackgroundColor3 = C(220, 255, 220), BorderSizePixel = 0 }, film)
			make("Frame", { Name = "Corner", AnchorPoint = Vector2.new(x, y), Position = UDim2.fromScale(px, py), Size = UDim2.new(0, 2, 0.08, 0), BackgroundColor3 = C(220, 255, 220), BorderSizePixel = 0 }, film)
		end
	end
	local rec = Hud.text({ Name = "Rec", Text = "● REC", TextColor3 = C(255, 50, 40), Size = UDim2.fromScale(0.09, 0.05), Position = UDim2.fromScale(0.43, 0.175) }, film)
	local clock = Hud.text({ Name = "Clock", Text = "", TextColor3 = C(220, 255, 220), Size = UDim2.fromScale(0.09, 0.05), Position = UDim2.fromScale(0.52, 0.175) }, film)
	-- скільки вже знято для сюжету
	local bar = make("Frame", { Name = "Bar", Size = UDim2.fromScale(0.3, 0.014), Position = UDim2.fromScale(0.35, 0.7), BackgroundColor3 = C(20, 24, 20), BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false }, film)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C(255, 60, 48), BorderSizePixel = 0 }, bar)
	local lines = {}
	for i = 1, 7 do
		lines[i] = make("Frame", { Name = "Line", Size = UDim2.new(1, 0, 0, i % 3 + 1), BackgroundColor3 = C(210, 255, 215), BackgroundTransparency = 0.9, BorderSizePixel = 0 }, film)
	end
	local shot = 0
	RunService.Heartbeat:Connect(function(dt)
		film.Visible = Controls.playing() and player:GetAttribute("Film") == true
		if not film.Visible then
			return
		end
		shot += dt
		rec.TextTransparency = if shot % 1 < 0.6 then 0 else 1
		local done = player:GetAttribute("Shot")
		bar.Visible = done ~= nil
		if done then
			fill.Size = UDim2.fromScale(fill.Size.X.Scale + (done - fill.Size.X.Scale) * math.min(1, dt * 8), 1)
		else
			fill.Size = UDim2.fromScale(0, 1)
		end
		clock.Text = string.format("%02d:%02d", shot // 60 % 60, shot % 60)
		for i, l in lines do
			l.Position = UDim2.fromScale(0, if i == 1 then shot * 0.16 % 1 else math.random())
			l.BackgroundTransparency = if i == 1 then 0.86 else 0.9 + math.random() * 0.09
		end
	end)
end

function Bag.init()
	viewfinder()
	local panel = Hud.panel("Bag", "РЮКЗАК", if Hud.phone then 0.72 else 0.46)
	local gear = {}
	for i, g in GEAR do
		local r = make("Frame", { Name = g[1], Size = UDim2.fromScale(0.92, 0.21), Position = UDim2.fromScale(0.04, 0.18 + (i - 1) * 0.24), BackgroundColor3 = C(36, 32, 30), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, panel)
		make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, r)
		Hud.text({ Name = "Icon", Text = g[2], Size = UDim2.fromScale(0.12, 0.7), Position = UDim2.fromScale(0.02, 0.15) }, r)
		Hud.text({ Name = "Title", Text = g[3], Size = UDim2.fromScale(0.26, 0.5), Position = UDim2.fromScale(0.15, 0.25), TextXAlignment = Enum.TextXAlignment.Left }, r)
		local take = Hud.button({ Name = "Take", Size = UDim2.fromScale(0.27, 0.76), Position = UDim2.fromScale(0.42, 0.12) }, r, function()
			Net.fire("Hand", if player:GetAttribute("Hand") == g[1] then "none" else g[1])
		end)
		local power = Hud.button({ Name = "Power", Size = UDim2.fromScale(0.27, 0.76), Position = UDim2.fromScale(0.71, 0.12) }, r, function()
			if player:GetAttribute("Hand") ~= g[1] then
				Net.fire("Hand", g[1])
			end
			Controls.light()
		end)
		gear[i] = { take = take, power = power, stroke = make("UIStroke", { Color = C(255, 205, 70), Thickness = 2, Enabled = false }, r) }
	end
	Hud.text({ Name = "Hint", Text = "Камера бачить у темряві й не світить, але швидше садить батарейку", TextColor3 = C(170, 164, 150), Size = UDim2.fromScale(0.92, 0.075), Position = UDim2.fromScale(0.04, 0.655) }, panel)
	local found = {}
	for i, f in FOUND do
		local box = make("Frame", { Name = f[1], Size = UDim2.fromScale(0.172, 0.21), Position = UDim2.fromScale(0.04 + (i - 1) * 0.187, 0.755), BackgroundColor3 = C(36, 32, 30), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, panel)
		make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, box)
		Hud.text({ Name = "Icon", Text = f[2], Size = UDim2.fromScale(0.9, 0.5), Position = UDim2.fromScale(0.05, 0.06), TextColor3 = if f[1] == "red" then C(255, 80, 70) elseif f[1] == "blue" then C(90, 150, 255) else C(255, 215, 120) }, box)
		Hud.text({ Name = "Title", Text = f[3], Size = UDim2.fromScale(0.94, 0.3), Position = UDim2.fromScale(0.03, 0.62) }, box)
		found[f[1]] = { box = box, count = Hud.text({ Name = "Count", Text = "", Size = UDim2.fromScale(0.34, 0.36), Position = UDim2.fromScale(0.64, 0.04) }, box) }
	end
	local function setFound(items)
		for name, f in found do
			local n = items and items[name] or 0
			f.box.BackgroundTransparency = if n > 0 then 0.1 else 0.75
			for _, c in f.box:GetChildren() do
				if c:IsA("TextLabel") then
					c.TextTransparency = if n > 0 then 0 else 0.75
				end
			end
			f.count.Text = if n > 1 then tostring(n) else ""
		end
	end
	setFound(nil)

	local function refresh()
		local hand = player:GetAttribute("Hand")
		for i, g in GEAR do
			local mine = hand == g[1]
			gear[i].take.Text = if mine then "У РЮКЗАК" else "ДІСТАТИ"
			gear[i].power.Text = if player:GetAttribute(g[4]) then "ВИМКНУТИ" else "УВІМКНУТИ"
			gear[i].stroke.Enabled = mine
		end
	end
	for _, name in { "Hand", "Light", "Film" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
	Net.onClient("State", function(state)
		setFound(state.items)
	end)
	Hud.tool("Bag", "🎒", 2, true)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.B and Controls.playing() then
			Hud.openPanel("Bag")
		end
	end)
	player:GetAttributeChangedSignal("Alive"):Connect(function()
		Hud.openPanel(nil)
	end)
end

return Bag
