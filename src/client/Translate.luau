--!nonstrict
-- Стежить за всіма написами (екран, стіни, кнопки E) і показує їх мовою гравця. Також кнопка «Мова» в лобі.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lang = require(ReplicatedStorage.Shared.Lang)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)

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

local function picker()
	local parent = Hud.lobbyFrame()
	local make = Fx.make
	local grid
	local button = Hud.button({ Name = "Language", Text = "", Size = UDim2.fromScale(0.11, if Hud.phone then 0.1 else 0.05), Position = UDim2.fromScale(0.875, if Hud.phone then 0.21 else 0.15) }, parent, function()
		grid.Visible = not grid.Visible
	end)
	local function label()
		for _, l in Lang.list do
			if l[1] == Lang.current then
				button.Text = l[2]
			end
		end
	end
	label()
	grid = make("ScrollingFrame", { Name = "Languages", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.66), BackgroundColor3 = Color3.fromRGB(10, 9, 9), BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 20, CanvasSize = UDim2.fromScale(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8 }, parent)
	make("UIGridLayout", { CellSize = UDim2.new(0.235, 0, 0, 40), CellPadding = UDim2.new(0.012, 0, 0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	make("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0.01, 0) }, grid)
	for i, l in Lang.list do
		Hud.button({ Name = l[1], Text = l[2], LayoutOrder = i, ZIndex = 21 }, grid, function()
			Translate.set(l[1])
			label()
			grid.Visible = false
			-- матч іде на іншому сервері: Roblox перенесе вибір туди
			pcall(function()
				TeleportService:SetTeleportSetting("Language", l[1])
			end)
		end)
	end
end

function Translate.init()
	local ok, saved = pcall(function()
		return TeleportService:GetTeleportSetting("Language")
	end)
	Lang.set(if ok and type(saved) == "string" then saved else Lang.detect())
	for _, root in { player:WaitForChild("PlayerGui"), workspace } do
		root.DescendantAdded:Connect(check)
		for _, d in root:GetDescendants() do
			check(d)
		end
	end
	picker()
end

return Translate
