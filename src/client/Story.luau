--!nonstrict
-- Історія на екрані: вступ, сторінки щоденників, голоси, фінал — і підказки, коли гравець розгубився.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Text = require(Shared.Story)
local Net = require(Shared.Net)
local Lang = require(Shared.Lang)
local Fx = require(script.Parent.CameraFx)
local Sfx = require(script.Parent.Sfx)
local Hud = require(script.Parent.Hud)
local World = require(script.Parent.World)
local Map = require(script.Parent.Map)
local Controls = require(script.Parent.Controls)

local Story = { telling = false }
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local black, line, skipText, page, radio, hint
local skip, pageToken, radioToken, hintToken = false, 0, 0, 0

local function label(props, parent)
	local base = { BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextWrapped = true, TextColor3 = C(226, 218, 198), BorderSizePixel = 0 }
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", base, parent)
end

-- друкує текст по літерах; дотик, клік або пробіл показують його одразу
local function tell(lines, hold)
	Story.telling = true
	black.Visible = true
	for _, str in lines do
		skip = false
		str = Lang.t(str)
		line.Text = str
		line.MaxVisibleGraphemes = 0
		local total = utf8.len(str) or #str
		local shown = 0
		while shown < total and not skip do
			shown += 1
			line.MaxVisibleGraphemes = shown
			if shown % 3 == 0 then
				Sfx.play("Click", 0.12, 1.7, 1)
			end
			task.wait(0.035)
		end
		line.MaxVisibleGraphemes = -1
		skip = false
		local t = 0
		while t < hold and not skip do
			t += task.wait(0.05)
		end
	end
	Story.telling = false
end

function Story.intro()
	black.BackgroundTransparency = 0
	tell(Text.Intro, 2.4)
	line.Text = ""
	black.Visible = false
end

function Story.ending(won)
	task.wait(4.5) -- спершу хай прочитають підсумок
	if not player:GetAttribute("InMatch") then
		return
	end
	black.BackgroundTransparency = 0
	local lines = {}
	local source: any = if won then Text.Won else Text.Lost
	for _, s in source do
		table.insert(lines, (string.gsub(Lang.t(s), "{name}", function()
			return player.DisplayName
		end)))
	end
	if won then
		task.delay(13, function()
			if black.Visible then
				Sfx.play("Boom", 0.8, 0.5)
				Sfx.play("Growl2", 0.6, 0.5)
			end
		end)
	end
	tell(lines, 2.2)
	-- і повертаємось до підсумку: там кнопки «ще раз», «у лобі», «вийти»
	black.Visible = false
	if player:GetAttribute("InMatch") then
		Hud.endButtons()
	end
end

function Story.page(title, body, footer)
	pageToken += 1
	local mine = pageToken
	page.Title.Text = title
	page.Body.Text = body
	page.Footer.Text = footer or ""
	page.Visible = true
	page.Position = UDim2.fromScale(-0.35, 0.4)
	TweenService:Create(page, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.02, 0.4) }):Play()
	Sfx.play("Paper", 0.7)
	task.delay(16, function()
		if mine == pageToken then
			page.Visible = false
		end
	end)
end

function Story.radio(who, what)
	radioToken += 1
	local mine = radioToken
	task.wait(1.2)
	if mine ~= radioToken then
		return
	end
	Sfx.play("Whisper2", 0.6, 0.8, 5)
	radio.Text = `{who}:  «{what}»`
	radio.TextTransparency = 0
	radio.TextStrokeTransparency = 0.3
	task.wait(5)
	if mine == radioToken then
		TweenService:Create(radio, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end
end

-- ===== підказки =====
local told = {}
local lampHint = false -- зараз на екрані підказка «увімкни...»
function Story.hint(str, once, about)
	if once then
		if told[once] then
			return false
		end
		told[once] = true
	end
	hintToken += 1
	local mine = hintToken
	hint.Text = "ПІДКАЗКА: " .. str
	if Hud.phone then -- довга підказка на телефоні займає ширшу смугу, інакше літери задрібні
		local long = utf8.len(str) > 34
		hint.Size, hint.Position = UDim2.fromScale(if long then 0.6 else 0.38, if long then 0.075 else 0.05), UDim2.fromScale(if long then 0.2 else 0.31, 0.765)
	end
	lampHint = about == "lamp"
	hint.Visible = true
	task.delay(7, function()
		if mine == hintToken then
			hint.Visible = false
		end
	end)
	return true
end

local function watchHints()
	local keyboard = not Hud.phone
	local since, count, nextAt, himAt = os.clock(), -1, 0, 0
	local wasPlaying = false
	while true do
		task.wait(0.5)
		local now = os.clock()
		local playing = Controls.playing() and not Story.telling
		if playing and not wasPlaying then
			since, nextAt = now, now + 4
		end
		wasPlaying = playing
		if workspace:GetAttribute("Arrive") then
			nextAt = now + 5 -- від фургона до дверей ведуть дорога, свічка й значок
			continue
		end
		if playing and World.visit > 0 then
			-- Тринадцятий: одразу кажемо, що робити
			local hidden = player:GetAttribute("Hidden")
			if now > himAt and (hidden or not player:GetAttribute("Film")) then
				himAt = now + 8
				local what = "Він поруч! Увімкни камеру й знімай його, поки не зникне"
				Story.hint(if hidden then "Від нього не сховаєшся. Вийди й знімай його" elseif keyboard then "[F] " .. what else what, nil, "lamp")
			end
			nextAt = math.max(nextAt, now + 6)
			continue
		end
		if playing and now > nextAt then
			local said = false
			local lit = player:GetAttribute("Light") or player:GetAttribute("Film")
			local camera = player:GetAttribute("Hand") == "camera"
			if workspace:GetAttribute("Calm") then
				-- ефір: учимо лише знімати
				if not lit then
					Story.hint(if keyboard then "[F] Увімкни камеру" else "Увімкни камеру", nil, "lamp")
				else
					Story.hint("Підійди ближче й тримай камеру рівно", "shot")
				end
				nextAt = now + 14
				continue
			end
			local near = World.monsterDist
			if World.state == "chase" and near < 80 then
				said = Story.hint("Вона женеться! Ховайся в шафу: там вона тебе не дістане", "chase")
			elseif World.state == "alert" and near < 60 then
				said = Story.hint("Вона придивляється. Погаси світло й зайди за стіну", "alert")
			elseif near < 55 then
				said = Story.hint("Вона близько. Присядь і вимкни ліхтарик", "near")
			elseif not lit then
				local what = if camera then "Увімкни камеру" else "Увімкни ліхтарик"
				said = Story.hint(if keyboard then "[F] " .. what else what, "light", "lamp")
			end
			if not said and not workspace:GetAttribute("MapFound") then
				said = Story.hint("Знайди мапу: вона світиться блакитним", "findmap")
			end
			if not said and workspace:GetAttribute("MapFound") then
				said = Story.hint(if keyboard then "[M] Мапа показує, куди йти. Її можна збільшити" else "Мапа показує, куди йти. Її можна збільшити", "map")
			end
			if not said then
				said = Story.hint(if keyboard then "[E] Речі сховані в меблях. Підійди й тримай кнопку" else "Речі сховані в меблях. Підійди й тримай кнопку", "search")
			end
			if not said and (player:GetAttribute("Battery") or 100) < 30 then
				said = Story.hint("Батарейка сідає. Шукай зелені батарейки", "battery")
			end
			if not said and now - since > 20 then
				said = Story.hint("Біг чутно здалеку. Ходи пішки", "noise")
			end
			-- давно нічого не знаходиш: підказуємо наступний крок
			if Map.steps ~= count then
				count, since = Map.steps, now
			elseif not said and now - since > 70 and Map.goals[1] then
				local g = Map.goals[1]
				said = Story.hint(Map.describe(g))
				since = now - 15
			end
			if said then
				nextAt = now + 9
			end
		end
	end
end

function Story.init()
	local gui = make("ScreenGui", { Name = "Story", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 30 }, player:WaitForChild("PlayerGui"))
	black = make("TextButton", { Name = "Black", Text = "", AutoButtonColor = false, Modal = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(0, 0, 0), BorderSizePixel = 0, Visible = false }, gui)
	line = label({ Name = "Line", Text = "", Size = UDim2.fromScale(0.7, 0.2), Position = UDim2.fromScale(0.15, 0.38), ZIndex = 2 }, black)
	make("UITextSizeConstraint", { MaxTextSize = 44 }, line)
	skipText = label({ Name = "Skip", Text = "SPACE — далі", TextColor3 = C(110, 104, 96), Size = UDim2.fromScale(0.3, 0.03), Position = UDim2.fromScale(0.35, 0.92), ZIndex = 2 }, black)
	if Hud.phone then
		skipText.Text = "далі"
	end
	UserInputService.InputBegan:Connect(function(input)
		local t, k = input.UserInputType, input.KeyCode
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonA then
			skip = true
		elseif k == Enum.KeyCode.Q then
			page.Visible = false
		end
	end)

	local parent = Hud.matchFrame()
	page = make("TextButton", { Name = "Page", Text = "", AutoButtonColor = false, Visible = false, Size = UDim2.fromScale(0.29, 0.4), Position = UDim2.fromScale(0.02, 0.4), BackgroundColor3 = C(206, 194, 160), BorderSizePixel = 0, Rotation = -1.5, ZIndex = 5 }, parent)
	make("UISizeConstraint", { MaxSize = Vector2.new(430, 390) }, page)
	local ink = C(40, 26, 20)
	label({ Name = "Title", TextColor3 = C(120, 16, 12), TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.9, 0.13), Position = UDim2.fromScale(0.05, 0.04), ZIndex = 6 }, page)
	local body = label({ Name = "Body", TextColor3 = ink, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.fromScale(0.9, 0.58), Position = UDim2.fromScale(0.05, 0.19), ZIndex = 6 }, page)
	make("UITextSizeConstraint", { MaxTextSize = 32 }, body)
	label({ Name = "Footer", TextColor3 = C(140, 12, 10), Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.78), ZIndex = 6 }, page)
	label({ Name = "Close", Text = if not Hud.phone then "Q — сховати" else "сховати", TextColor3 = C(110, 96, 76), Size = UDim2.fromScale(0.9, 0.06), Position = UDim2.fromScale(0.05, 0.92), ZIndex = 6 }, page)
	page.Activated:Connect(function()
		page.Visible = false
	end)
	radio = label({ Name = "Radio", Text = "", TextColor3 = C(190, 205, 215), TextStrokeTransparency = 1, TextTransparency = 1, Size = if Hud.phone then UDim2.fromScale(0.36, 0.11) else UDim2.fromScale(0.56, 0.05), Position = if Hud.phone then UDim2.fromScale(0.32, 0.585) else UDim2.fromScale(0.22, 0.62), ZIndex = 4 }, parent)
	hint = label({ Name = "Hint", Text = "", Visible = false, TextColor3 = C(255, 222, 150), BackgroundTransparency = 0.35, BackgroundColor3 = C(12, 10, 8), Size = UDim2.fromScale(0.38, 0.05), Position = UDim2.fromScale(0.325, 0.77), ZIndex = 4 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.25, 0) }, hint)
	make("UIPadding", { PaddingLeft = UDim.new(0.02, 0), PaddingRight = UDim.new(0.02, 0), PaddingTop = UDim.new(0.1, 0), PaddingBottom = UDim.new(0.1, 0) }, hint)

	-- увімкнув камеру чи ліхтарик: підказка про це більше не потрібна
	for _, name in { "Film", "Light" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if player:GetAttribute(name) and lampHint then
				hint.Visible = false
			end
		end)
	end
	Net.onClient("Page", Story.page)
	Net.onClient("Radio", Story.radio)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		page.Visible, hint.Visible = false, false
		radio.TextTransparency, radio.TextStrokeTransparency = 1, 1
		if not player:GetAttribute("InMatch") then
			skip = true
			black.Visible = false
		end
	end)
	task.spawn(watchHints)
end

return Story
