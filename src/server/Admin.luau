--!nonstrict
-- АДМІН у лобі: нагорода за втечу з лікарні. Діє, доки гравець у лобі, і лише на нього самого.
-- Кнопки на екрані й команди в чаті роблять те саме. Політ рухає клієнт (client/Admin), решту вирішує сервер.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)

local Admin = {}
local C = Color3.fromRGB
local POWERS = { "Fly", "Speed", "Jump", "God", "Giant", "Ghost", "Noclip", "Glow" }
local SPEED, JUMP = 60, 120

local function parts(player)
	local char = player.Character
	return char, char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
end

local function crown(player)
	local char = player.Character
	local head = char and char:WaitForChild("Head", 10)
	if not head or not player:GetAttribute("Admin") or head:FindFirstChild("AdminTag") then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "AdminTag"
	tag.Size = UDim2.fromScale(5, 1.1)
	tag.StudsOffset = Vector3.new(0, 3.7, 0)
	tag.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Oswald
	label.TextScaled = true
	label.TextColor3 = C(255, 205, 70)
	label.TextStrokeTransparency = 0
	label.Text = "👑 ADMIN"
	label.Parent = tag
	tag.Parent = head
end

-- number: число з команди (/speed 100). Немає — звичайне значення сили
local apply = {
	Speed = function(player, on, number)
		local _, hum = parts(player)
		hum.WalkSpeed = if on then math.clamp(number or SPEED, 0, 300) else 16
	end,
	Jump = function(player, on, number)
		local _, hum = parts(player)
		hum.UseJumpPower = true
		hum.JumpPower = if on then math.clamp(number or JUMP, 0, 400) else 50
	end,
	God = function(player, on)
		local char, hum = parts(player)
		hum.MaxHealth = if on then math.huge else 100
		hum.Health = hum.MaxHealth
		local shield = char:FindFirstChild("AdminShield")
		if shield then
			shield:Destroy()
		end
		if on then
			shield = Instance.new("ForceField")
			shield.Name = "AdminShield"
			shield.Parent = char
		end
	end,
	Giant = function(player, on, number)
		local char, hum = parts(player)
		-- Roblox разом із розміром множить швидкість і стрибок: повертаємо, як було
		local speed, jump = hum.WalkSpeed, hum.JumpPower
		char:ScaleTo(if on then math.clamp(number or 3, 0.3, 6) else 1)
		hum.WalkSpeed, hum.JumpPower = speed, jump
	end,
	Ghost = function(player, on)
		local char = parts(player)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				if on and d:GetAttribute("Seen") == nil then
					d:SetAttribute("Seen", d.Transparency)
					d.Transparency = 1
				elseif not on and d:GetAttribute("Seen") ~= nil then
					d.Transparency = d:GetAttribute("Seen")
					d:SetAttribute("Seen", nil)
				end
			end
		end
	end,
	Glow = function(player, on)
		local _, _, root = parts(player)
		for _, name in { "AdminLight", "AdminSparkles" } do
			local old = root:FindFirstChild(name)
			if old then
				old:Destroy()
			end
		end
		if on then
			local light = Instance.new("PointLight")
			light.Name = "AdminLight"
			light.Color, light.Range, light.Brightness = C(255, 205, 90), 40, 3
			light.Parent = root
			local sparkles = Instance.new("Sparkles")
			sparkles.Name = "AdminSparkles"
			sparkles.SparkleColor = C(255, 190, 60)
			sparkles.Parent = root
		end
	end,
	-- політ і проходження крізь стіни робить клієнт, йому досить атрибута
	Fly = function() end,
	Noclip = function() end,
}

function Admin.set(player, power, on, number)
	local _, hum, root = parts(player)
	if not player:GetAttribute("Admin") or player:GetAttribute("InMatch") or not apply[power] or not hum or not root then
		return
	end
	apply[power](player, on, number)
	player:SetAttribute("Admin" .. power, on or nil)
end

function Admin.reset(player)
	for _, power in POWERS do
		if player:GetAttribute("Admin" .. power) then
			Admin.set(player, power, false)
		end
	end
end

function Admin.grant(player)
	if player:GetAttribute("Admin") then
		return
	end
	player:SetAttribute("Admin", true)
	local function spawned()
		-- нове тіло — без старих сил
		for _, power in POWERS do
			player:SetAttribute("Admin" .. power, nil)
		end
		crown(player)
	end
	player.CharacterAdded:Connect(spawned)
	player.CharacterAppearanceLoaded:Connect(function()
		crown(player) -- разом із виглядом Roblox міняє й голову
	end)
	if player.Character then
		task.spawn(spawned)
	end
	Net.send(player, "Msg", "Ти виграв! Тепер ти адмін. Команди для чату: /cmds", "good")
end

-- у матч сили не беремо
function Admin.revoke(player)
	Admin.reset(player)
	player:SetAttribute("Admin", nil)
	local char = player.Character
	local tag = char and char:FindFirstChild("AdminTag", true)
	if tag then
		tag:Destroy()
	end
end

-- ===== команди чату =====
local COMMANDS = {
	fly = { "Fly", true }, unfly = { "Fly", false },
	speed = { "Speed", true }, unspeed = { "Speed", false },
	jump = { "Jump", true }, unjump = { "Jump", false },
	god = { "God", true }, ungod = { "God", false },
	big = { "Giant", true }, small = { "Giant", true, 0.4 }, size = { "Giant", true }, normal = { "Giant", false },
	invisible = { "Ghost", true }, visible = { "Ghost", false },
	noclip = { "Noclip", true }, clip = { "Noclip", false },
	glow = { "Glow", true }, unglow = { "Glow", false },
}
Admin.LIST = "/fly  /speed 100  /jump 200  /god  /size 3  /small  /invisible  /noclip  /glow  /tp name  /reset"

local function find(name)
	name = string.lower(name or "")
	if name == "" then
		return nil
	end
	for _, p in Players:GetPlayers() do
		if string.sub(string.lower(p.Name), 1, #name) == name or string.sub(string.lower(p.DisplayName), 1, #name) == name then
			return p
		end
	end
	return nil
end

function Admin.command(player, str)
	if not player:GetAttribute("Admin") or player:GetAttribute("InMatch") then
		return
	end
	local words = string.split(str, " ")
	local name = string.lower(string.sub(words[1], 2))
	local number = tonumber(words[2])
	if number ~= number then
		number = nil -- «nan» зламав би швидкість
	end
	local cmd = COMMANDS[name]
	if cmd then
		Admin.set(player, cmd[1], cmd[2], cmd[3] or number)
	elseif name == "cmds" then
		Net.send(player, "Msg", Admin.LIST, "info", 14)
	elseif name == "reset" then
		Admin.reset(player)
	elseif name == "tp" then
		local other = find(words[2])
		local _, _, root = parts(player)
		local goal = nil
		if other then
			_, _, goal = parts(other)
		end
		if root and goal and other ~= player and not other:GetAttribute("InMatch") then
			player.Character:PivotTo(goal.CFrame * CFrame.new(0, 0, 5))
		end
	end
end

function Admin.start()
	Net.onServer("Admin", 6, 10, function(player, power)
		if power == "Reset" then
			Admin.reset(player)
		elseif type(power) == "string" and apply[power] then
			Admin.set(player, power, not player:GetAttribute("Admin" .. power))
		end
	end)
	local names = { "cmds", "reset", "tp" }
	for name in COMMANDS do
		table.insert(names, name)
	end
	for _, name in names do
		local c = Instance.new("TextChatCommand")
		c.Name = "Admin_" .. name
		c.PrimaryAlias = "/" .. name
		c.Triggered:Connect(function(source, str)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then
				Admin.command(player, str)
			end
		end)
		c.Parent = TextChatService
	end
end

return Admin
