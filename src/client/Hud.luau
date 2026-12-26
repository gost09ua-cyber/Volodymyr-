--!nonstrict
-- Інтерфейс: завдання, життя, батарейка, повідомлення, сейф, кнопки для телефона, лобі, фінал.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lang = require(ReplicatedStorage.Shared.Lang)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Story = require(ReplicatedStorage.Shared.Story)
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)

local Hud = {}
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local PAPER, RED, DIM = C(226, 218, 198), C(200, 36, 28), C(140, 134, 122)
local FONT, BOLD = Enum.Font.Oswald, Enum.Font.Oswald

local gui, objectives, message, lives, batteryFill, staminaFill, center, matchFrame, lobbyFrame, startButton, safeFrame, ending, spectate, touchFrame
local msgToken = 0
-- телефон: дрібний екран, тому кнопки й текст більші
local PHONE = UserInputService.PreferredInput == Enum.PreferredInput.Touch
Hud.phone = PHONE

local function text(props, parent)
	local base = { BackgroundTransparency = 1, Font = FONT, TextColor3 = PAPER, TextScaled = true, TextStrokeTransparency = 0.5, BorderSizePixel = 0 }
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", base, parent)
end

local function button(props, parent, onClick)
	local base = { BackgroundColor3 = C(26, 22, 22), BackgroundTransparency = 0.15, Font = BOLD, TextColor3 = PAPER, TextScaled = true, BorderSizePixel = 0, AutoButtonColor = true }
	for k, v in props do
		base[k] = v
	end
	local b = make("TextButton", base, parent)
	make("UICorner", { CornerRadius = UDim.new(0.14, 0) }, b)
	make("UIStroke", { Color = C(90, 30, 26), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	make("UIPadding", { PaddingTop = UDim.new(0.12, 0), PaddingBottom = UDim.new(0.12, 0), PaddingLeft = UDim.new(0.06, 0), PaddingRight = UDim.new(0.06, 0) }, b)
	if onClick then
		b.Activated:Connect(function()
			Sfx.play("Button", 0.4)
			onClick()
		end)
	end
	return b
end

local function bar(parent, y, color, name)
	local back = make("Frame", { Name = name, Size = UDim2.fromScale(1, 0.2), Position = UDim2.fromScale(0, y), BackgroundColor3 = C(16, 14, 14), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, back)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, fill)
	text({ Text = name, Size = UDim2.fromScale(0.9, 1), Position = UDim2.fromScale(0.05, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, back)
	return fill
end

local function buildMatch()
	matchFrame = make("Frame", { Name = "Match", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	objectives = make("Frame", { Name = "Objectives", Size = if PHONE then UDim2.fromScale(0.34, 0.42) else UDim2.fromScale(0.3, 0.3), Position = UDim2.fromScale(0.02, 0.09), BackgroundTransparency = 1 }, matchFrame)
	make("UISizeConstraint", { MaxSize = Vector2.new(440, 260) }, objectives)
	-- угорі ліворуч лежать значки самого Roblox: на телефоні вони закривали перше завдання
	local function below()
		objectives.Position = UDim2.new(0.02, 0, 0, math.max(0.09 * gui.AbsoluteSize.Y, GuiService.TopbarInset.Max.Y + 4))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(below)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(below)
	below()
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0.02, 0) }, objectives)

	local status = make("Frame", { Name = "Status", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromScale(0.24, 0.13), Position = UDim2.fromScale(0.5, 0.975), BackgroundTransparency = 1 }, matchFrame)
	make("UISizeConstraint", { MaxSize = Vector2.new(330, 110) }, status)
	lives = text({ Name = "Lives", Size = UDim2.fromScale(1, 0.42), TextColor3 = RED }, status)
	batteryFill = bar(status, 0.48, C(150, 140, 70), "БАТАРЕЙКА")
	staminaFill = bar(status, 0.74, C(70, 110, 130), "СИЛИ")

	if not PHONE then
		text({ Name = "Keys", Text = "F — ліхтарик   SHIFT — біг   CTRL — присісти   E — взяти   M — мапа   B — рюкзак   N — налаштування", Size = UDim2.fromScale(0.46, 0.03), Position = UDim2.fromScale(0.53, 0.955), TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right }, matchFrame)
	end
	spectate = text({ Name = "Spectate", Size = UDim2.fromScale(0.5, 0.05), Position = UDim2.fromScale(0.25, 0.8), Visible = false }, matchFrame)
end

Hud.button = button
Hud.text = text
-- вікно посеред екрана: налаштування, рюкзак. Відкрите завжди одне
local panels, tools = {}, nil
function Hud.panel(name, title, height)
	local p = make("Frame", { Name = name, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(height * 1.45, height), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = C(16, 13, 13), BackgroundTransparency = 0.06, BorderSizePixel = 0, ZIndex = 7 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.04, 0) }, p)
	make("UIStroke", { Color = C(90, 30, 26), Thickness = 2 }, p)
	text({ Name = "Title", Text = title, Size = UDim2.fromScale(0.7, 0.11), Position = UDim2.fromScale(0.05, 0.03), TextXAlignment = Enum.TextXAlignment.Left }, p)
	-- Modal звільняє курсор у режимі від першої особи
	button({ Name = "Close", Text = "X", Modal = true, Size = UDim2.fromScale(0.1, 0.125), Position = UDim2.fromScale(0.88, 0.025), BackgroundColor3 = C(110, 24, 20) }, p, function()
		p.Visible = false
	end)
	panels[name] = p
	return p
end
-- відкрити вікно; те саме ще раз — закрити; nil — закрити все
function Hud.openPanel(name)
	for n, p in panels do
		p.Visible = n == name and not p.Visible
	end
end
-- квадратний значок праворуч угорі
function Hud.tool(name, icon, place, matchOnly)
	return button({ Name = name, Text = icon, LayoutOrder = place, Size = UDim2.fromScale(1, 1), SizeConstraint = Enum.SizeConstraint.RelativeYY, Visible = not matchOnly }, tools, function()
		Hud.openPanel(name)
	end)
end
function Hud.lobbyFrame()
	return lobbyFrame
end
function Hud.matchFrame()
	return matchFrame
end

-- actions: { light, sprint(on), crouch }
function Hud.touchButtons(actions)
	touchFrame = make("Frame", { Name = "Touch", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = PHONE }, matchFrame)
	-- великий палець лівої руки: рух, біг і присідання; права рука: погляд і ліхтарик
	local function round(name, label, x, y, w, fn)
		return button({ Name = name, Text = label, Size = UDim2.fromScale(w, 0.15), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = UDim2.fromScale(x, y), AnchorPoint = Vector2.new(0.5, 0.5) }, touchFrame, fn)
	end
	local run = round("Run", "БІГ", 0.08, 0.6, 0.2, actions.sprintToggle)
	local crouch = round("Crouch", "ПРИСІСТИ", 0.22, 0.6, 0.24, actions.crouchToggle)
	local lamp = round("Light", "СВІТЛО", 0.92, 0.6, 0.18, actions.light)
	local called = false -- поруч Тринадцятий, а камеру ще не ввімкнено
	-- увімкнена кнопка світла, щоб було видно, що ти біжиш чи присів
	local function show()
		local mode = player:GetAttribute("Mode")
		lamp.Text = if called or player:GetAttribute("Hand") == "camera" then "КАМЕРА" else "СВІТЛО"
		for b, on in { [run] = mode == "sprint", [crouch] = mode == "crouch", [lamp] = player:GetAttribute("Film") == true } do
			b.BackgroundColor3 = if on then C(226, 214, 186) else C(26, 22, 22)
			b.TextColor3 = if on then C(110, 10, 8) else PAPER
		end
	end
	for _, name in { "Mode", "Hand", "Film" } do
		player:GetAttributeChangedSignal(name):Connect(show)
	end
	show()
	-- кнопка світла стає камерою й блимає, доки її не натиснуть
	function Hud.callCamera(on)
		if called ~= on then
			called = on
			show()
		end
		if on then
			lamp.BackgroundColor3 = C(26, 22, 22):Lerp(C(176, 26, 16), 0.5 + 0.5 * math.sin(os.clock() * 8))
		end
	end
end

-- кнопки телефона: кожна з того боку, який вибрав гравець
function Hud.placeTouch(right)
	local left, other = { 0.08, 0.22, 0.35 }, { 0.92, 0.79, 0.66 }
	local l, r = 0, 0
	for _, name in { "Run", "Crouch", "Light" } do
		if not right[name] then
			l += 1
			touchFrame[name].Position = UDim2.fromScale(left[l], 0.6)
		end
	end
	for _, name in { "Light", "Crouch", "Run" } do
		if right[name] then
			r += 1
			touchFrame[name].Position = UDim2.fromScale(other[r], 0.6)
		end
	end
end

local lobbyHint, diffFrame, diffInfo, hostInfo, help
local diffButtons = {}
local function buildLobby()
	lobbyFrame = make("Frame", { Name = "Lobby", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	lobbyHint = text({ Text = "Зайди в лікарню й стань у ліфт. Команда: 1–6 гравців · " .. Story.Part, Size = UDim2.fromScale(0.5, 0.042), Position = UDim2.fromScale(0.25, 0.1) }, lobbyFrame)
	local mine = text({ Name = "Mine", Text = "", Size = UDim2.fromScale(0.36, 0.036), Position = UDim2.fromScale(0.32, 0.146), TextColor3 = C(255, 205, 70) }, lobbyFrame)
	local function refresh()
		mine.Text = `Твій статус: {Config.Statuses[player:GetAttribute("Status") or 1]} · Твої бали: {player:GetAttribute("Points") or 0}`
	end
	player:GetAttributeChangedSignal("Status"):Connect(refresh)
	player:GetAttributeChangedSignal("Points"):Connect(refresh)
	refresh()
	-- поради видно в залі біля ліфтів: у дворі вони заступали б лікарню
	help = make("Frame", { Size = UDim2.fromScale(0.27, 0.36), Position = UDim2.fromScale(0.02, 0.32), BackgroundColor3 = C(12, 10, 10), BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false }, lobbyFrame)
	make("UICorner", { CornerRadius = UDim.new(0.04, 0) }, help)
	make("UISizeConstraint", { MaxSize = Vector2.new(420, 330) }, help)
	text({
		Text = "ЯК ВИЖИТИ\n• Обшукуй меблі: там запобіжники, ключі й записки з кодом\n• Вона спершу придивляється: погаси світло і зникни\n• Біг чутно, а світло видно здалеку\n• Шафа рятує: зачекай, доки вона піде\n• Манекени рухаються, коли ти відвернувся\n• Увага: гучні звуки, спалахи та скрімери",
		Size = UDim2.fromScale(0.9, 0.9), Position = UDim2.fromScale(0.05, 0.05), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
	}, help)
	startButton = button({ Text = "ПОЧАТИ ЗАРАЗ", Size = UDim2.fromScale(0.24, 0.09), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.9), BackgroundColor3 = C(120, 20, 16), Visible = false }, lobbyFrame, function()
		Net.fire("StartNow")
	end)
	-- складність для всієї команди в ліфті вибирає той, хто зайшов першим
	diffFrame = make("Frame", { Name = "Difficulty", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromScale(0.46, 0.075), Position = UDim2.fromScale(0.5, 0.79), BackgroundTransparency = 1, Visible = false }, lobbyFrame)
	for i, d in Config.Difficulty do
		diffButtons[i] = button({ Name = "Level" .. i, Text = d.Name, Size = UDim2.fromScale(0.32, 1), Position = UDim2.fromScale((i - 1) * 0.34, 0) }, diffFrame, function()
			Net.fire("SetDifficulty", i)
		end)
	end
	diffInfo = text({ Name = "Info", Size = UDim2.fromScale(1.3, 0.5), Position = UDim2.fromScale(-0.15, -0.62) }, diffFrame)
	hostInfo = text({ Name = "Host", Size = UDim2.fromScale(1.3, 0.5), Position = UDim2.fromScale(-0.15, -1.2), TextColor3 = C(255, 205, 70) }, diffFrame)
	if Config.GoldLightPassId ~= 0 then
		local gold = button({ Text = "Золотий ліхтарик (за бажанням)", Size = UDim2.fromScale(0.18, 0.05), Position = UDim2.fromScale(0.8, 0.9), TextColor3 = C(255, 196, 70) }, lobbyFrame, function()
			MarketplaceService:PromptGamePassPurchase(player, Config.GoldLightPassId)
		end)
		local function refresh()
			gold.Visible = not player:GetAttribute("GoldLight")
		end
		player:GetAttributeChangedSignal("GoldLight"):Connect(refresh)
		refresh()
	end
end

local function buildSafe()
	safeFrame = make("Frame", { Name = "Safe", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = C(28, 30, 32), BorderSizePixel = 0, ZIndex = 10 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.04, 0) }, safeFrame)
	local known = text({ Name = "Known", Size = UDim2.fromScale(1.3, 0.08), Position = UDim2.fromScale(-0.15, -0.1), TextColor3 = C(255, 222, 150) }, safeFrame)
	local entry = ""
	local display = text({ Text = "_ _ _ _", Size = UDim2.fromScale(0.7, 0.16), Position = UDim2.fromScale(0.05, 0.04), TextColor3 = C(110, 230, 140) }, safeFrame)
	local function show()
		local s = ""
		for i = 1, 4 do
			s ..= (if i <= #entry then string.sub(entry, i, i) else "_") .. (if i < 4 then " " else "")
		end
		display.Text = s
	end
	local function close()
		safeFrame.Visible = false
		entry = ""
		show()
	end
	local function press(d)
		if #entry >= 4 then
			return
		end
		entry ..= d
		show()
		if #entry == 4 then
			local code = entry
			task.delay(0.35, function()
				if safeFrame.Visible then
					Net.fire("TryCode", code)
					close()
				end
			end)
		end
	end
	-- Modal звільняє курсор у режимі від першої особи
	local x = button({ Text = "X", Size = UDim2.fromScale(0.16, 0.14), Position = UDim2.fromScale(0.8, 0.04), Modal = true, BackgroundColor3 = C(110, 24, 20) }, safeFrame, close)
	x.Name = "Close"
	for i, d in { "1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0" } do
		local col, row = (i - 1) % 3, (i - 1) // 3
		button({ Text = d, Size = UDim2.fromScale(0.27, 0.165), Position = UDim2.fromScale(0.05 + col * 0.315, 0.23 + row * 0.187) }, safeFrame, function()
			if d == "C" then
				entry = ""
				show()
			else
				press(d)
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(input)
		if not safeFrame.Visible or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local v = input.KeyCode.Value
		if v >= 48 and v <= 57 then
			press(tostring(v - 48))
		elseif v >= 256 and v <= 265 then
			press(tostring(v - 256)) -- цифровий блок
		elseif input.KeyCode == Enum.KeyCode.Backspace then
			entry = string.sub(entry, 1, -2)
			show()
		elseif input.KeyCode == Enum.KeyCode.Q then
			close()
		end
	end)
	Net.onClient("OpenSafe", function(digits)
		known.Text = if string.find(digits, "_", 1, true) then `Код: {digits}   Решта цифр у записках` else `Код: {digits}`
		entry = ""
		show()
		safeFrame.Visible = true
	end)
	Hud.closeSafe = close
end

-- сховати весь інтерфейс на час скрімера
function Hud.hide(hidden)
	if gui then
		gui.Enabled = not hidden
	end
end

local COLORS = { good = C(150, 220, 150), bad = C(235, 60, 48), info = PAPER, note = C(236, 200, 120) }
function Hud.msg(str, kind, duration)
	msgToken += 1
	local mine = msgToken
	message.Text = str
	message.TextColor3 = COLORS[kind or "info"] or PAPER
	message.TextTransparency = 0
	message.TextStrokeTransparency = 0.4
	task.delay(duration or 4, function()
		if mine == msgToken then
			TweenService:Create(message, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function Hud.bigText(str, color, duration)
	center.Text = str
	center.TextColor3 = color or RED
	center.TextTransparency = 0
	center.TextStrokeTransparency = 0.3
	TweenService:Create(center, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, duration or 1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

function Hud.setObjectives(list)
	for _, c in objectives:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	for i, o in list do
		text({
			Text = (if o.done then "[X] " else "[  ] ") .. o.text,
			Size = UDim2.fromScale(1, 0.12),
			LayoutOrder = i,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if o.done then C(110, 150, 104) else PAPER,
			TextTransparency = if o.done then 0.35 else 0,
		}, objectives)
	end
end

function Hud.setSpectate(name)
	spectate.Visible = name ~= nil
	if name then
		spectate.Text = `Спостерігаєш за: {name}`
	end
end

local endFrame, endAgain, endTimer
local endAt = 0
function Hud.showEnding(won, names, seconds, limit)
	endAt = os.clock() + (limit or 60)
	endFrame.Visible, endTimer.Visible = false, false
	ending.Visible = true
	ending.BackgroundTransparency = 1
	TweenService:Create(ending, TweenInfo.new(1.5), { BackgroundTransparency = 0.12 }):Play()
	ending.Title.Text = if won then "ВИ ВТЕКЛИ" else "ВОНА ЗАБРАЛА ВСІХ"
	ending.Title.TextColor3 = if won then C(190, 215, 240) else RED
	local time = string.format("%d:%02d", seconds // 60, seconds % 60)
	ending.Info.Text = if won then `Вижили: {table.concat(names, ", ")}\nЧас: {time}` else `Час: {time}\nСпробуйте ще раз...`
	local new = player:GetAttribute("NewStatus")
	if new then
		ending.Info.Text ..= `\nНовий статус: {Config.Statuses[new]}`
	end
end

-- вибір після фіналу
function Hud.endButtons()
	endAgain.Text = "ГРАТИ ЩЕ РАЗ"
	endFrame.Visible = true
	endTimer.Visible = true
	task.spawn(function()
		while endFrame.Visible and ending.Visible do
			endTimer.Text = `Повернення в лобі: {math.max(0, math.ceil(endAt - os.clock()))} с`
			task.wait(0.5)
		end
	end)
end
local function buildEndButtons()
	endFrame = make("Frame", { Name = "Buttons", Size = UDim2.fromScale(0.72, 0.12), Position = UDim2.fromScale(0.14, 0.68), BackgroundTransparency = 1, Visible = false }, ending)
	local function choice(i, name, str, color, fn)
		-- Modal звільняє курсор у режимі від першої особи
		return button({ Name = name, Text = str, Modal = true, BackgroundColor3 = color, Size = UDim2.fromScale(0.31, 1), Position = UDim2.fromScale((i - 1) * 0.345, 0) }, endFrame, fn)
	end
	endAgain = choice(1, "Again", "ГРАТИ ЩЕ РАЗ", C(120, 20, 16), function()
		Net.fire("EndChoice", "again")
	end)
	choice(2, "Lobby", "У ЛОБІ", C(26, 22, 22), function()
		Net.fire("EndChoice", "lobby")
	end)
	choice(3, "Leave", "ВИЙТИ З ГРИ", C(26, 22, 22), function()
		player:Kick(Lang.t("Дякуємо за гру!"))
	end)
	endTimer = text({ Name = "Timer", Text = "", TextColor3 = DIM, Size = UDim2.fromScale(0.6, 0.05), Position = UDim2.fromScale(0.2, 0.83) }, ending)
	Net.onClient("Votes", function(yes, all)
		endAgain.Text = `ГРАТИ ЩЕ РАЗ   {yes}/{all}`
	end)
end

local mapOpen = false
local function refreshPlayer()
	local inMatch = player:GetAttribute("InMatch") == true
	matchFrame.Visible = inMatch
	lobbyFrame.Visible = not inMatch
	if not inMatch then
		ending.Visible = false
		endFrame.Visible = false
		Hud.closeSafe()
	end
	local n = player:GetAttribute("Lives") or 0
	lives.Text = if n > 0 then string.rep("♥ ", n) else "ЗАГИНУВ"
	batteryFill.Size = UDim2.fromScale(math.clamp((player:GetAttribute("Battery") or 0) / 100, 0, 1), 1)
	staminaFill.Size = UDim2.fromScale(math.clamp((player:GetAttribute("Stamina") or 0) / 100, 0, 1), 1)
	local onPad = player:GetAttribute("Pad") ~= nil
	local host = player:GetAttribute("PadHost")
	local mine = host == player.UserId
	local first = host and Players:GetPlayerByUserId(host)
	startButton.Visible = onPad and mine
	diffFrame.Visible = onPad
	hostInfo.Text = if mine then "Складність вибираєш ти" elseif first then `Складність вибирає перший у ліфті · {first.DisplayName}` else "Складність вибирає перший у ліфті"
	local level = player:GetAttribute("PadDiff") or Config.DefaultDifficulty
	diffInfo.Text = Config.Difficulty[level].Info
	for i, b in diffButtons do
		b.BackgroundColor3 = if i == level then C(226, 214, 186) else C(26, 22, 22)
		b.TextColor3 = if i == level then C(110, 10, 8) else PAPER
		b.Active, b.AutoButtonColor = mine, mine
		b.BackgroundTransparency, b.TextTransparency = if mine or i == level then 0.1 else 0.6, if mine or i == level then 0 else 0.55
	end
	-- значки ⚙ і 🎒: у лобі в самому кутку, у лікарні — ліворуч від мапи
	tools.Visible = not mapOpen
	tools.Position = UDim2.fromScale(if not inMatch then 0.985 elseif PHONE then 0.79 else 0.72, if inMatch then 0.015 else 0.09)
	for _, b in tools:GetChildren() do
		if b.Name == "Bag" then
			b.Visible = inMatch and player:GetAttribute("Alive") == true
		end
	end
	lobbyHint.Visible = not onPad and not player:GetAttribute("Ride")
	if touchFrame then
		touchFrame.Visible = PHONE and not mapOpen and player:GetAttribute("Alive") == true
	end
end

function Hud.showHelp(on)
	help.Visible = on
end

-- велика мапа: ховаємо завдання й кнопки, щоб не налазили одне на одне
function Hud.setMapOpen(open)
	mapOpen = open
	objectives.Visible = not open
	refreshPlayer()
end

function Hud.init()
	gui = make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	buildMatch()
	buildLobby()
	buildSafe()
	tools = make("Frame", { Name = "Tools", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromScale(0.3, if PHONE then 0.115 else 0.06), BackgroundTransparency = 1 }, gui)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0.03, 0) }, tools)
	message = text({ Name = "Message", Text = "", Size = UDim2.fromScale(0.6, 0.045), Position = UDim2.fromScale(0.2, 0.7) }, gui)
	center = text({ Name = "Center", Text = "", Size = UDim2.fromScale(0.8, 0.2), Position = UDim2.fromScale(0.1, 0.36), TextTransparency = 1, TextStrokeTransparency = 1 }, gui)
	ending = make("Frame", { Name = "Ending", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, Visible = false, ZIndex = 8 }, gui)
	-- чорне тло ширше за екран: на телефоні закриває й смуги біля вирізу
	make("Frame", { Name = "Back", Size = UDim2.fromScale(1.6, 1.6), Position = UDim2.fromScale(-0.3, -0.3), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, ZIndex = 0 }, ending)
	text({ Name = "Title", Size = UDim2.fromScale(0.8, 0.2), Position = UDim2.fromScale(0.1, 0.27) }, ending)
	text({ Name = "Info", Size = UDim2.fromScale(0.6, 0.13), Position = UDim2.fromScale(0.2, 0.5) }, ending)
	buildEndButtons()

	player.AttributeChanged:Connect(refreshPlayer)
	refreshPlayer()

	Net.onClient("Msg", Hud.msg)
	Net.onClient("State", function(state)
		Hud.setObjectives(state.objectives)
	end)
end

return Hud
