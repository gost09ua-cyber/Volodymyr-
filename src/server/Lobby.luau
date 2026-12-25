--!nonstrict
-- Нічна галявина перед лікарнею. Стань на світле коло біля воріт, щоб зібрати команду 1–6.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Net = require(ReplicatedStorage.Shared.Net)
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

function Lobby.build()
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	local function at(x, y, z)
		return CFrame.new(O + Vector3.new(x, y, z))
	end
	part(folder, "Ground", Vector3.new(220, 2, 180), at(0, -1, 0), C(34, 38, 30), M.Grass)
	part(folder, "Path", Vector3.new(16, 0.2, 90), at(0, 0.02, 10), C(50, 48, 44), M.Cobblestone)
	-- невидима межа
	for _, w in { { 0, 90, 220, 1 }, { 0, -62, 220, 1 }, { 100, 0, 1, 180 }, { -100, 0, 1, 180 } } do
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

	-- дерева по краях
	for i = 1, 26 do
		local side = if i % 2 == 0 then 1 else -1
		tree(folder, O + Vector3.new(side * math.random(58, 95), 0, math.random(-45, 85)))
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
