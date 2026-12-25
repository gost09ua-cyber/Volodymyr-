--!nonstrict
-- Стежить за всіма написами (екран, стіни, кнопки E) і показує їх мовою гравця.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lang = require(ReplicatedStorage.Shared.Lang)

local Translate = {}
local player = Players.LocalPlayer
local bound = setmetatable({}, { __mode = "k" })

local function bind(inst, props)
	if bound[inst] then
		return
	end
	local all = {}
	bound[inst] = all
	for _, prop in props do
		local source, shown = nil, nil
		local function apply()
			local value = inst[prop]
			if value ~= shown then
				source = value -- гра написала щось нове українською
			end
			shown = Lang.t(source)
			if value ~= shown then
				inst[prop] = shown
			end
		end
		inst:GetPropertyChangedSignal(prop):Connect(function()
			if inst[prop] ~= shown then
				apply()
			end
		end)
		apply()
		table.insert(all, apply)
	end
end

local function check(inst)
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		inst.AutoLocalize = false -- щоб Roblox не перекладав удруге
		bind(inst, { "Text" })
	elseif inst:IsA("ProximityPrompt") then
		inst.AutoLocalize = false
		bind(inst, { "ActionText", "ObjectText" })
	end
end

function Translate.set(code)
	Lang.set(code)
	for _, all in bound do
		for _, apply in all do
			apply()
		end
	end
end

-- Мову вибирають у меню Roblox: Settings → Game Language. Гра слухає його й перемикається одразу.
local function follow()
	local ok, translator = pcall(function()
		return LocalizationService:GetTranslatorForPlayerAsync(player)
	end)
	if not ok or not translator then
		return
	end
	-- у Studio гра ще не опублікована й меню мов недоступне: лишаємо мову комп'ютера
	if not RunService:IsStudio() then
		Translate.set(Lang.find(translator.LocaleId) or "en")
	end
	translator:GetPropertyChangedSignal("LocaleId"):Connect(function()
		Translate.set(Lang.find(translator.LocaleId) or "en")
	end)
end

function Translate.init()
	Lang.set(Lang.detect())
	for _, root in { player:WaitForChild("PlayerGui"), workspace } do
		root.DescendantAdded:Connect(check)
		for _, d in root:GetDescendants() do
			check(d)
		end
	end
	task.spawn(follow)
end

return Translate
