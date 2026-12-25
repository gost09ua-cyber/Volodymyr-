--!nonstrict
-- Замкнене подвір'я лікарні. Стань на червоний майданчик біля входу, щоб зібрати команду 1–6.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Net = require(ReplicatedStorage.Shared.Net)
local Story = require(ReplicatedStorage.Shared.Story)
local Props = require(script.Parent.Props)

local Lobby = {}
local pads = {}
local part = Props.part
local M, C = Enum.Material, Color3.fromRGB
local O = MapData.LOBBY
local PAD = 15

local function tree(folder, pos)
	local h = math.random(18, 30)
	local yaw = CFrame.new(pos) * CFrame.Angles(0, math.random() * 6, 0)
	part(folder, "Trunk", Vector3.new(1.6, h, 1.6), yaw * CFrame.new(0, h / 2, 0) * CFrame.Angles(0.05, 0, 0.04), C(34, 28, 24), M.Wood)
	for i = 1, 5 do
		local len = math.random(5, 10)
		local cf = yaw * CFrame.new(0, h * (0.4 + i * 0.11), 0) * CFrame.Angles(0, i * 2.1, 0) * CFrame.Angles(0, 0, 0.6)
		part(folder, "Branch", Vector3.new(len, 0.5, 0.5), cf * CFrame.new(len / 2, 0, 0), C(30, 25, 22), M.Wood, { CanCollide = false })
	end
end

-- вікно в стіні; cf дивиться у двір (-Z)
local function window(folder, cf, color)
	local win = part(folder, "Window", Vector3.new(6, 7, 0.3), cf, color or C(10, 12, 16), if color then M.Neon else M.Glass)
	part(folder, "Bar", Vector3.new(0.4, 7, 0.5), cf, C(24, 24, 24), M.Metal)
	part(folder, "Bar", Vector3.new(6, 0.4, 0.5), cf, C(24, 24, 24), M.Metal)
	return win
end

-- все, що є у дворі, крім фасаду й майданчиків. Двір закритий з усіх боків, краю світу не видно
local function yard(folder, at)
	local BRICK, STONE, IRON = C(58, 54, 50), C(92, 92, 90), C(26, 26, 28)
	-- бічні крила лікарні
	for _, side in { -1, 1 } do
		part(folder, "Wing", Vector3.new(8, 34, 150), at(side * 76, 17, 4), BRICK, M.Brick)
		part(folder, "WingRoof", Vector3.new(12, 3, 154), at(side * 76, 35, 4), C(30, 28, 28), M.Slate)
		part(folder, "WingBase", Vector3.new(1, 3, 150), at(side * 71.8, 1.5, 4), C(40, 38, 36), M.Concrete)
		for k = 0, 6 do
			for floor = 0, 1 do
				local lit = (side == 1 and k == 2 and floor == 1) or (side == -1 and k == 5 and floor == 0)
				local cf = at(side * 71.9, 10 + floor * 13, -50 + k * 18) * CFrame.Angles(0, side * math.pi / 2, 0)
				local win = window(folder, cf, if lit then C(170, 120, 50) else nil)
				if lit then
					Props.light(win, C(255, 180, 90), 24, 1.2)
					part(folder, "Silhouette", Vector3.new(1.2, 4.4, 0.2), cf * CFrame.new(0.8, -1, -0.25), C(0, 0, 0), M.SmoothPlastic)
					part(folder, "SilhouetteHead", Vector3.new(1.2, 1.4, 0.2), cf * CFrame.new(0.8, 1.9, -0.25), C(0, 0, 0), M.SmoothPlastic)
				end
			end
		end
	end
	-- задня стіна з ворітьми, що зачинилися за спиною
	for _, side in { -1, 1 } do
		part(folder, "BackWall", Vector3.new(62, 26, 5), at(side * 45, 13, 78), BRICK, M.Brick)
		part(folder, "BackTop", Vector3.new(64, 2, 7), at(side * 45, 27, 78), C(30, 28, 28), M.Slate)
		part(folder, "Pillar", Vector3.new(5, 32, 7), at(side * 15.5, 16, 78), STONE, M.Slate)
		local lamp = part(folder, "PillarLamp", Vector3.new(2, 2.4, 2), at(side * 15.5, 33.2, 78), C(255, 190, 110), M.Neon)
		Props.light(lamp, C(255, 170, 90), 34, 1.4)
	end
	part(folder, "Arch", Vector3.new(36, 6, 6), at(0, 29, 78), STONE, M.Slate)
	local arch = part(folder, "ArchSign", Vector3.new(26, 4, 0.4), at(0, 29, 74.8), C(16, 14, 14), M.Metal)
	Props.text(arch, Enum.NormalId.Front, "ТИХА ГАВАНЬ", C(190, 180, 150))
	part(folder, "GateBack", Vector3.new(26, 26, 1), at(0, 13, 80), C(8, 8, 9), M.Metal)
	for k = -6, 6 do
		part(folder, "GateBar", Vector3.new(0.5, 26, 0.5), at(k * 2, 13, 77.5), IRON, M.CorrodedMetal)
	end
	for _, y in { 4, 13, 22 } do
		part(folder, "GateRail", Vector3.new(26, 0.8, 0.8), at(0, y, 77.3), IRON, M.CorrodedMetal)
	end
	for _, turn in { -0.5, 0.5 } do
		part(folder, "Chain", Vector3.new(14, 0.7, 0.5), at(0, 9, 76.8) * CFrame.Angles(0, 0, turn), C(110, 90, 60), M.CorrodedMetal)
	end
	part(folder, "Padlock", Vector3.new(2, 2.4, 0.8), at(0, 9, 76.4), C(150, 130, 60), M.Metal)

	-- фонтан посеред двору: з чаші дивиться чорна медсестра
	part(folder, "Plaza", Vector3.new(0.24, 44, 44), at(0, 0.03, 16) * CFrame.Angles(0, 0, math.pi / 2), C(56, 54, 50), M.Cobblestone, { Shape = Enum.PartType.Cylinder })
	part(folder, "Basin", Vector3.new(2.4, 17, 17), at(0, 1.2, 16) * CFrame.Angles(0, 0, math.pi / 2), STONE, M.Slate, { Shape = Enum.PartType.Cylinder })
	part(folder, "Blood", Vector3.new(0.2, 15, 15), at(0, 2.4, 16) * CFrame.Angles(0, 0, math.pi / 2), C(70, 6, 6), M.Glass, { Shape = Enum.PartType.Cylinder, Reflectance = 0.15 })
	part(folder, "Pedestal", Vector3.new(4, 5, 4), at(0, 4, 16), STONE, M.Slate)
	local dark = C(24, 24, 26)
	part(folder, "StatueSkirt", Vector3.new(2.6, 4.4, 2), at(0, 8.7, 16), dark, M.Slate)
	part(folder, "StatueBody", Vector3.new(2.2, 3, 1.4), at(0, 12.2, 16), dark, M.Slate)
	local head = part(folder, "StatueHead", Vector3.new(1.8, 1.8, 1.8), at(0.2, 14.7, 16.3) * CFrame.Angles(0, 0, 0.3), dark, M.Slate, { Shape = Enum.PartType.Ball })
	part(folder, "StatueCap", Vector3.new(1.7, 0.6, 1), at(0.4, 15.6, 16.2) * CFrame.Angles(0, 0, 0.3), dark, M.Slate)
	for _, side in { -1, 1 } do
		part(folder, "StatueArm", Vector3.new(0.6, 0.6, 4), at(side * 1.2, 12.4, 18) * CFrame.Angles(0.15, 0, 0), dark, M.Slate)
		part(folder, "StatueEye", Vector3.new(0.3, 0.3, 0.2), at(0.2 + side * 0.38, 14.8, 17.2), C(255, 30, 20), M.Neon)
	end
	Props.light(head, C(255, 40, 30), 22, 1.6)

	-- ліворуч: дванадцять могил палати 13 і одна порожня
	for i = 1, 13 do
		local pos = at(-62 + (i - 1) % 5 * 7, 0, 12 + (i - 1) // 5 * 14)
		if i <= 12 then
			local stone = part(folder, "Grave", Vector3.new(3.4, 4.6, 0.8), pos * CFrame.new(0, 2.1, 0) * CFrame.Angles(math.random(-8, 8) / 100, 0, math.random(-10, 10) / 100), C(78, 80, 78), M.Slate)
			Props.text(stone, Enum.NormalId.Back, Story.Patients[i], C(20, 20, 20))
			part(folder, "Mound", Vector3.new(3.4, 0.7, 6), pos * CFrame.new(0, 0.2, 3.8), C(40, 32, 24), M.Ground)
		else
			local stone = part(folder, "Grave", Vector3.new(3.4, 4.6, 0.8), pos * CFrame.new(0, 2.1, 0), C(110, 112, 108), M.Slate)
			Props.text(stone, Enum.NormalId.Back, "13", C(150, 16, 12))
			part(folder, "Pit", Vector3.new(3.6, 0.1, 6.4), pos * CFrame.new(0, 0.06, 3.8), C(0, 0, 0), M.SmoothPlastic)
			local candle = part(folder, "Candle", Vector3.new(0.4, 0.8, 0.4), pos * CFrame.new(1.4, 0.4, 1), C(255, 170, 80), M.Neon)
			Props.light(candle, C(255, 140, 60), 18, 1.6)
		end
	end
	-- праворуч: дитячий майданчик, на гойдалці хтось сидить
	for _, x in { 36, 56 } do
		for _, tilt in { -0.25, 0.25 } do
			part(folder, "SwingLeg", Vector3.new(0.6, 13, 0.6), at(x, 6.2, 30) * CFrame.Angles(tilt, 0, 0), C(110, 40, 34), M.CorrodedMetal)
		end
	end
	part(folder, "SwingTop", Vector3.new(21, 0.7, 0.7), at(46, 12.4, 30), C(110, 40, 34), M.CorrodedMetal)
	for k, x in { 41, 51 } do
		for _, side in { -1.4, 1.4 } do
			part(folder, "Rope", Vector3.new(0.15, 9.6, 0.15), at(x + side, 7.4, 30), IRON, M.Metal, { CanCollide = false })
		end
		part(folder, "Seat", Vector3.new(3.4, 0.3, 1.4), at(x, 2.6, 30), C(60, 44, 32), M.Wood)
		if k == 2 then
			part(folder, "DollBody", Vector3.new(1.2, 1.8, 0.8), at(x, 3.7, 30), C(120, 40, 44), M.Fabric)
			local face = part(folder, "DollHead", Vector3.new(1.4, 1.4, 1.4), at(x, 5.3, 30), C(206, 190, 174), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
			for _, side in { -0.3, 0.3 } do
				part(folder, "DollEye", Vector3.new(0.3, 0.3, 0.2), at(x + side, 5.4, 29.4), C(0, 0, 0), M.SmoothPlastic)
				part(folder, "DollEye", Vector3.new(0.3, 0.3, 0.2), at(x + side, 5.4, 30.6), C(0, 0, 0), M.SmoothPlastic)
			end
			Props.light(face, C(150, 180, 255), 16, 0.9)
		end
	end
	part(folder, "Slide", Vector3.new(3, 0.4, 13), at(60, 4, 50) * CFrame.Angles(0.55, 0, 0), C(80, 90, 96), M.Metal)
	part(folder, "SlideTower", Vector3.new(3.4, 7.4, 3), at(60, 3.7, 43), C(90, 44, 36), M.CorrodedMetal)
	-- покинута швидка
	local car = at(38, 0, -4) * CFrame.Angles(0, 0.5, 0)
	part(folder, "Van", Vector3.new(7, 6.4, 11), car * CFrame.new(0, 4.6, 1.5), C(150, 150, 142), M.Metal)
	part(folder, "Cab", Vector3.new(7, 4, 5), car * CFrame.new(0, 3.4, -6.4), C(150, 150, 142), M.Metal)
	part(folder, "Glass", Vector3.new(6.4, 1.8, 0.3), car * CFrame.new(0, 6.2, -4.2), C(14, 18, 22), M.Glass)
	part(folder, "Stripe", Vector3.new(7.1, 0.9, 11.1), car * CFrame.new(0, 4.4, 1.5), C(130, 20, 18), M.SmoothPlastic)
	for _, x in { -3.2, 3.2 } do
		for _, z in { -6, 4.5 } do
			part(folder, "Tyre", Vector3.new(1, 2.8, 2.8), car * CFrame.new(x, 1.4, z), C(16, 16, 16), M.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
		end
	end
	local siren = part(folder, "Siren", Vector3.new(4, 0.7, 1), car * CFrame.new(0, 8.2, -2.6), C(255, 30, 24), M.Neon)
	Props.light(siren, C(255, 30, 24), 26, 1.8)
	-- лавки обабіч доріжки
	for _, p in { { -13, 34, 1 }, { 13, 34, -1 }, { -13, -8, 1 }, { 13, -8, -1 } } do
		local b = at(p[1], 0, p[2]) * CFrame.Angles(0, p[3] * math.pi / 2, 0)
		part(folder, "BenchSeat", Vector3.new(6, 0.4, 1.8), b * CFrame.new(0, 1.7, 0), C(58, 42, 30), M.WoodPlanks)
		part(folder, "BenchBack", Vector3.new(6, 1.8, 0.3), b * CFrame.new(0, 3, 0.9), C(58, 42, 30), M.WoodPlanks)
		part(folder, "BenchLeg", Vector3.new(5, 1.6, 0.5), b * CFrame.new(0, 0.8, 0), IRON, M.Metal)
	end
end

function Lobby.build()
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	local function at(x, y, z)
		return CFrame.new(O + Vector3.new(x, y, z))
	end
	part(folder, "Ground", Vector3.new(220, 2, 180), at(0, -1, 0), C(34, 38, 30), M.Grass)
	part(folder, "Path", Vector3.new(16, 0.2, 116), at(0, 0.02, 18), C(50, 48, 44), M.Cobblestone)
	-- невидима межа
	for _, w in { { 0, 75, 160, 1 }, { 0, -62, 160, 1 }, { 71, 0, 1, 180 }, { -71, 0, 1, 180 } } do
		part(folder, "Border", Vector3.new(w[3], 60, w[4]), at(w[1], 30, w[2]), C(0, 0, 0), M.SmoothPlastic, { Transparency = 1 })
	end
	-- фасад лікарні
	part(folder, "Facade", Vector3.new(150, 46, 8), at(0, 23, -68), C(58, 54, 50), M.Brick)
	part(folder, "Roof", Vector3.new(156, 3, 14), at(0, 47, -68), C(30, 28, 28), M.Slate)
	for fx = -4, 4 do
		for fy = 0, 2 do
			if not (fx == 0 and fy == 0) then
				local lit = (fx == 3 and fy == 2)
				local win = part(folder, "Window", Vector3.new(7, 8, 0.4), at(fx * 16, 9 + fy * 13, -63.9), if lit then C(150, 20, 14) else C(10, 12, 16), if lit then M.Neon else M.Glass)
				part(folder, "Bar", Vector3.new(0.4, 8, 0.6), at(fx * 16, 9 + fy * 13, -63.7), C(24, 24, 24), M.Metal)
				part(folder, "Bar", Vector3.new(7, 0.4, 0.6), at(fx * 16, 9 + fy * 13, -63.7), C(24, 24, 24), M.Metal)
				if lit then
					Props.light(win, C(255, 30, 20), 30, 2)
					-- силует у вікні
					part(folder, "Silhouette", Vector3.new(1.3, 5, 0.3), at(fx * 16 + 1.5, 7.6 + fy * 13, -63.6), C(0, 0, 0), M.SmoothPlastic)
					part(folder, "SilhouetteHead", Vector3.new(1.3, 1.6, 0.3), at(fx * 16 + 1.5, 10.8 + fy * 13, -63.6), C(0, 0, 0), M.SmoothPlastic)
				end
			end
		end
	end
	part(folder, "MainDoor", Vector3.new(12, 14, 0.6), at(0, 7, -63.8), C(40, 30, 26), M.WoodPlanks)
	local sign = part(folder, "Sign", Vector3.new(46, 9, 0.6), at(0, 41, -63.4), C(16, 14, 14), M.Metal)
	Props.text(sign, Enum.NormalId.Back, Config.Title, C(210, 30, 24))
	Props.light(sign, C(255, 40, 30), 40, 1.6)

	yard(folder, at)
	-- голі дерева вздовж стін, щоб не заступали ні могил, ні майданчика
	for _, p in { { -64, -46 }, { 64, -46 }, { -56, -14 }, { 62, -22 }, { -30, 62 }, { 30, 62 }, { -66, 64 }, { 66, 66 }, { -26, -2 }, { -48, 60 }, { 48, 64 }, { 24, 14 } } do
		tree(folder, O + Vector3.new(p[1] + math.random(-2, 2), 0, p[2] + math.random(-2, 2)))
	end
	-- ліхтарі
	for _, p in { { -14, 40 }, { 14, 40 }, { -14, 5 }, { 14, 5 }, { -52, -22 }, { 52, -22 } } do
		part(folder, "Post", Vector3.new(0.6, 14, 0.6), at(p[1], 7, p[2]), C(26, 26, 28), M.Metal)
		local bulb = part(folder, "Bulb", Vector3.new(1.6, 1.4, 1.6), at(p[1], 14.4, p[2]), C(255, 190, 110), M.Neon)
		Props.light(bulb, C(255, 170, 90), 38, 1.5)
	end

	local spawnAt = Instance.new("SpawnLocation")
	spawnAt.Name = "LobbySpawn"
	spawnAt.Anchored = true
	spawnAt.Size = Vector3.new(14, 0.4, 14)
	spawnAt.CFrame = at(0, 0.2, 52)
	spawnAt.Transparency = 1
	spawnAt.CanCollide = false
	spawnAt.Neutral = true
	spawnAt.Duration = 0
	spawnAt.Parent = folder

	for i = 1, Config.PadCount do
		local x = (i - (Config.PadCount + 1) / 2) * 24
		local pos = O + Vector3.new(x, 0.15, -38)
		local floor = part(folder, "Pad", Vector3.new(PAD, 0.3, PAD), CFrame.new(pos), C(120, 24, 20), M.Neon, { Transparency = 0.45 })
		Props.light(floor, C(255, 50, 40), 16, 1)
		for _, sx in { -PAD / 2, PAD / 2 } do
			part(folder, "GatePost", Vector3.new(1, 13, 1), CFrame.new(pos + Vector3.new(sx, 6.5, -PAD / 2)), C(28, 28, 30), M.CorrodedMetal)
		end
		local board = part(folder, "Board", Vector3.new(PAD + 1, 4.4, 0.6), CFrame.new(pos + Vector3.new(0, 12, -PAD / 2)), C(16, 16, 18), M.Metal)
		local label = Props.text(board, Enum.NormalId.Back, "", C(230, 220, 200))
		pads[i] = { pos = pos, label = label, members = {}, countdown = nil, floor = floor, busy = false, diff = Config.DefaultDifficulty }
	end
	folder.Parent = workspace
	return folder
end

local function inPad(pad, pos)
	return math.abs(pos.X - pad.pos.X) < PAD / 2 and math.abs(pos.Z - pad.pos.Z) < PAD / 2 and pos.Y < pad.pos.Y + 12
end

-- launch(players, difficulty) -> success, message
function Lobby.start(launch)
	Net.onServer("SetDifficulty", 3, 4, function(player, level)
		if type(level) ~= "number" or not Config.Difficulty[level] then
			return
		end
		for _, pad in pads do
			if table.find(pad.members, player) and not pad.busy then
				pad.diff = level
			end
		end
	end)
	Net.onServer("StartNow", 1, 2, function(player)
		for _, pad in pads do
			if table.find(pad.members, player) and pad.countdown and pad.countdown > Config.StartNowCountdown then
				pad.countdown = Config.StartNowCountdown
			end
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		local claimed = {}
		for i, pad in pads do
			if not pad.busy then
				local members = {}
				for _, player in Players:GetPlayers() do
					local char = player.Character
					local root = char and char:FindFirstChild("HumanoidRootPart")
					if root and not claimed[player] and not player:GetAttribute("InMatch") and inPad(pad, root.Position) and #members < Config.MaxParty then
						table.insert(members, player)
						claimed[player] = true
						player:SetAttribute("Pad", i)
						player:SetAttribute("PadDiff", pad.diff)
					end
				end
				pad.members = members
				if #members == 0 then
					pad.countdown = nil
					pad.diff = Config.DefaultDifficulty
				else
					pad.countdown = (pad.countdown or Config.PadCountdown) - step
					if #members >= Config.MaxParty then
						pad.countdown = math.min(pad.countdown, 5)
					end
				end
				if pad.countdown and pad.countdown <= 0 then
					pad.busy = true
					pad.label.Text = "ВХОДИМО..."
					local party = table.clone(members)
					task.spawn(function()
						local ok, err = launch(party, pad.diff)
						if not ok then
							for _, p in party do
								Net.send(p, "Msg", err or "Не вдалося почати гру, спробуй ще раз", "bad")
							end
						end
						pad.countdown = nil
						task.wait(4)
						pad.busy = false
					end)
				else
					local text = `{#members}/{Config.MaxParty} ГРАВЦІВ`
					if pad.countdown then
						text ..= `\n{Config.Difficulty[pad.diff].Name} · СТАРТ: {math.ceil(pad.countdown)}`
					end
					if pad.label.Text ~= text then
						pad.label.Text = text
					end
				end
			end
		end
		for _, player in Players:GetPlayers() do
			if not claimed[player] and player:GetAttribute("Pad") then
				player:SetAttribute("Pad", nil)
			end
		end
	end)
end

return Lobby
