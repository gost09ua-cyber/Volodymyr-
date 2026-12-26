--!nonstrict
-- Адмін у лобі: панель сил, політ і проходження крізь стіни. Право на це дає сервер (атрибут Admin).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Hud = require(script.Parent.Hud)
local Fx = require(script.Parent.CameraFx)

local Admin = {}
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local FLY_SPEED = 70
local BUTTONS = {
	{ "Fly", "ПОЛІТ" }, { "Speed", "ШВИДКІСТЬ" }, { "Jump", "СТРИБОК" }, { "God", "БЕЗСМЕРТЯ" }, { "Giant", "ВЕЛЕТЕНЬ" },
	{ "Ghost", "НЕВИДИМКА" }, { "Noclip", "КРІЗЬ СТІНИ" }, { "Glow", "СЯЙВО" }, { "Reset", "СКИНУТИ" },
}

local up, down = false, false
local mover, turner, joint, flying
local ghosted = {} -- частини тіла, які ми зробили прохідними
local function stopFlying()
	for _, x in { mover or false, turner or false, joint or false } do
		if x then
			x:Destroy()
		end
	end
	mover, turner, joint = nil, nil, nil
	if flying and flying.Parent then
		flying.PlatformStand = false
	end
	flying = nil
end
local function startFlying(hum, root)
	stopFlying()
	flying = hum
	joint = make("Attachment", { Name = "FlyJoint" }, root)
	mover = make("LinearVelocity", { Name = "FlyMover", Attachment0 = joint, MaxForce = math.huge, RelativeTo = Enum.ActuatorRelativeTo.World, VectorVelocity = Vector3.zero }, root)
	turner = make("AlignOrientation", { Name = "FlyTurner", Attachment0 = joint, Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = math.huge, Responsiveness = 25 }, root)
	hum.PlatformStand = true
end

-- куди тисне гравець: джойстик, WASD чи геймпад — усе разом
local controls
local function moveVector()
	if not controls then
		local module = player.PlayerScripts:FindFirstChild("PlayerModule")
		controls = module and (require :: any)(module):GetControls()
	end
	return if controls then controls:GetMoveVector() else Vector3.zero
end

local function step()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local can = player:GetAttribute("Admin") and not player:GetAttribute("InMatch") and hum and root and hum.Health > 0
	-- крізь стіни без польоту впав би крізь землю, тому обидва разом
	local noclip = can and player:GetAttribute("AdminNoclip")
	local fly = can and (player:GetAttribute("AdminFly") or noclip)
	if noclip then
		for _, p in char:GetDescendants() do
			if p:IsA("BasePart") and p.CanCollide then
				p.CanCollide = false
				ghosted[p] = true
			end
		end
	elseif next(ghosted) then
		for p in ghosted do
			p.CanCollide = true
		end
		table.clear(ghosted)
	end
	if not fly then
		if flying then
			stopFlying()
		end
		return
	end
	if flying ~= hum then
		startFlying(hum, root)
	end
	local cam = workspace.CurrentCamera.CFrame
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local keyUp = not typing and UserInputService:IsKeyDown(Enum.KeyCode.Space)
	local keyDown = not typing and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
	local lift = (if up or keyUp then 1 else 0) - (if down or keyDown then 1 else 0)
	local speed = if player:GetAttribute("AdminSpeed") then FLY_SPEED * 2 else FLY_SPEED
	mover.VectorVelocity = (cam:VectorToWorldSpace(moveVector()) + Vector3.new(0, lift, 0)) * speed
	local look = cam.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude > 0.05 then
		turner.CFrame = CFrame.lookAt(Vector3.zero, look)
	end
end

function Admin.init()
	local lobby = Hud.lobbyFrame()
	local panel = make("Frame", { Name = "Admin", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.985, 0.42), Size = if Hud.phone then UDim2.fromScale(0.25, 0.5) else UDim2.fromScale(0.17, 0.42), BackgroundColor3 = C(12, 10, 10), BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false }, lobby)
	make("UICorner", { CornerRadius = UDim.new(0.04, 0) }, panel)
	make("UIStroke", { Color = C(255, 205, 70), Thickness = 1.5 }, panel)
	make("TextLabel", { Name = "Title", Text = "👑 ADMIN", BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(255, 205, 70), Size = UDim2.fromScale(0.9, 0.13), Position = UDim2.fromScale(0.05, 0.02) }, panel)
	local list = {}
	for i, b in BUTTONS do
		local last = i == #BUTTONS
		list[b[1]] = Hud.button({ Name = b[1], Text = b[2], Size = UDim2.fromScale(if last then 0.92 else 0.45, 0.145), Position = UDim2.fromScale(if i % 2 == 1 then 0.04 else 0.51, 0.17 + (i - 1) // 2 * 0.163) }, panel, function()
			Net.fire("Admin", b[1])
		end)
	end
	-- на телефоні немає пробілу й Ctrl: окремі кнопки «вгору» і «вниз»
	local lifts = make("Frame", { Name = "Lift", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, lobby)
	for i, sign in { "▲", "▼" } do
		local b = Hud.button({ Name = if i == 1 then "Up" else "Down", Text = sign, AnchorPoint = Vector2.new(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeYY, Size = UDim2.fromScale(0.15, 0.15), Position = UDim2.fromScale(0.68, 0.58 + (i - 1) * 0.18) }, lifts)
		local function hold(on)
			return function(input)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					if i == 1 then
						up = on
					else
						down = on
					end
				end
			end
		end
		b.InputBegan:Connect(hold(true))
		b.InputEnded:Connect(hold(false))
	end

	local function refresh()
		panel.Visible = player:GetAttribute("Admin") == true
		for name, b in list do
			local on = player:GetAttribute("Admin" .. name) == true
			b.BackgroundColor3 = if on then C(255, 205, 70) else C(26, 22, 22)
			b.TextColor3 = if on then C(40, 24, 6) else C(226, 218, 198)
		end
		lifts.Visible = Hud.phone and panel.Visible and (player:GetAttribute("AdminFly") == true or player:GetAttribute("AdminNoclip") == true)
		if not lifts.Visible then
			up, down = false, false
		end
	end
	player.AttributeChanged:Connect(refresh)
	refresh()
	RunService.Heartbeat:Connect(step)
end

return Admin
