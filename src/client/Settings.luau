--!nonstrict
-- Налаштування (значок ⚙ у лобі й у грі, на комп'ютері клавіша N): гучність, музика, крики
-- і з якого боку екрана стоять кнопки телефона. Вибір переїжджає разом із гравцем на сервер матчу.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local UserInputService = game:GetService("UserInputService")
local Sfx = require(script.Parent.Sfx)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)

local Settings = { sound = 10, music = 10, right = { Run = false, Crouch = false, Light = true } }
local player = Players.LocalPlayer
local make = Fx.make
local TOUCH = { { "Run", "БІГ" }, { "Crouch", "ПРИСІСТИ" }, { "Light", "СВІТЛО" } }
local panel

local function apply()
	Sfx.group("Sound").Volume = Settings.sound / 10
	Sfx.group("Music").Volume = Settings.music / 10
	Hud.placeTouch(Settings.right)
	pcall(function()
		TeleportService:SetTeleportSetting("Settings", { sound = Settings.sound, music = Settings.music, right = Settings.right })
		TeleportService:SetTeleportSetting("QuietScreams", Sfx.soft)
	end)
end

local function load()
	pcall(function()
		Sfx.soft = TeleportService:GetTeleportSetting("QuietScreams") == true
		local saved = TeleportService:GetTeleportSetting("Settings")
		if type(saved) == "table" then
			Settings.sound = math.clamp(tonumber(saved.sound) or 10, 0, 10)
			Settings.music = math.clamp(tonumber(saved.music) or 10, 0, 10)
			for name in Settings.right do
				if type(saved.right) == "table" and type(saved.right[name]) == "boolean" then
					Settings.right[name] = saved.right[name]
				end
			end
		end
	end)
end

function Settings.init()
	load()
	local rows = if Hud.phone then 6 else 3
	panel = Hud.panel("Settings", "НАЛАШТУВАННЯ", if Hud.phone then 0.8 else 0.42)
	local h = 0.8 / rows
	local function row(i, title)
		local r = make("Frame", { Name = "Row" .. i, Size = UDim2.fromScale(0.92, h * 0.84), Position = UDim2.fromScale(0.04, 0.18 + (i - 1) * h), BackgroundTransparency = 1 }, panel)
		if title then
			Hud.text({ Name = "Title", Text = title, Size = UDim2.fromScale(0.44, 0.66), Position = UDim2.fromScale(0, 0.17), TextXAlignment = Enum.TextXAlignment.Left }, r)
		end
		return r
	end
	for i, s in { { "sound", "Гучність" }, { "music", "Музика" } } do
		local r = row(i, s[2])
		local value = Hud.text({ Name = "Value", Size = UDim2.fromScale(0.2, 0.7), Position = UDim2.fromScale(0.63, 0.15) }, r)
		local function show()
			value.Text = `{Settings[s[1]] * 10}%`
		end
		for k, sign in { "−", "+" } do
			Hud.button({ Name = if k == 1 then "Less" else "More", Text = sign, Size = UDim2.fromScale(0.14, 1), Position = UDim2.fromScale(if k == 1 then 0.47 else 0.86, 0) }, r, function()
				Settings[s[1]] = math.clamp(Settings[s[1]] + (if k == 1 then -1 else 1), 0, 10)
				show()
				apply()
			end)
		end
		show()
	end
	local screams
	local function label()
		screams.Text = if Sfx.soft then "КРИКИ: ТИХІ" else "КРИКИ: ГУЧНІ"
	end
	screams = Hud.button({ Name = "Screams", Size = UDim2.fromScale(1, 1) }, row(3), function()
		Sfx.soft = not Sfx.soft
		label()
		apply()
	end)
	label()
	if Hud.phone then
		for i, t in TOUCH do
			local b
			local function side()
				b.Text = if Settings.right[t[1]] then "ПРАВОРУЧ" else "ЛІВОРУЧ"
			end
			b = Hud.button({ Name = t[1], Size = UDim2.fromScale(0.53, 1), Position = UDim2.fromScale(0.47, 0) }, row(3 + i, t[2]), function()
				Settings.right[t[1]] = not Settings.right[t[1]]
				side()
				apply()
			end)
			side()
		end
	end
	Hud.tool("Settings", "⚙", 1, false)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.N then
			Hud.openPanel("Settings")
		end
	end)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		Hud.openPanel(nil)
	end)
	apply()
end

return Settings
