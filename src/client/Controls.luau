--!nonstrict
-- Керування: ліхтарик, біг, присідання, камера від першої особи, спостереження після смерті.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Sfx = require(script.Parent.Sfx)
local Steps = require(script.Parent.Steps)
local Hud = require(script.Parent.Hud)
local Fx = require(script.Parent.CameraFx)

local Controls = {
	flicker = 0, -- 0..1: ліхтарик блимає поруч із нею
	deadUntil = 0,
	hunted = false, -- поруч Тринадцятий: кнопка світла одразу дістає камеру
}
local player = Players.LocalPlayer
local crouched, sprinting = false, false
local beamPart, beam, fill
local spectateIndex = 1
local wasFirstPerson = false

local function playing()
	return player:GetAttribute("InMatch") == true and player:GetAttribute("Alive") == true
end
Controls.playing = playing

local function sendMode()
	Net.fire("SetMode", if crouched then "crouch" elseif sprinting then "sprint" else "walk")
end

local lamp = nil -- камеру дістали лише заради Тринадцятого; true — ліхтарик перед тим світив
function Controls.light()
	if playing() and not player:GetAttribute("Hidden") then
		Sfx.play("Click", 0.5, nil, 3)
		if Controls.hunted and player:GetAttribute("Hand") ~= "camera" then
			lamp = player:GetAttribute("Light") == true
			Net.fire("Hand", "camera")
		end
		Net.fire("ToggleLight")
	end
end
-- він пішов: у руки сам вертається ліхтарик
function Controls.lampBack()
	if lamp == nil then
		return
	end
	local lit = lamp
	lamp = nil
	task.delay(1.6, function()
		if playing() and not Controls.hunted and player:GetAttribute("Hand") == "camera" then
			Net.fire("Hand", "light")
			if lit then
				Net.fire("ToggleLight")
			end
		end
	end)
end
local function setSprint(on)
	if not playing() then
		return
	end
	sprinting = on
	if on then
		crouched = false
	end
	sendMode()
end
local function toggleCrouch()
	if not playing() then
		return
	end
	crouched = not crouched
	if crouched then
		sprinting = false
	end
	sendMode()
end

local function spectateTargets()
	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("InMatch") and p:GetAttribute("Alive") then
			table.insert(list, p)
		end
	end
	return list
end

local function updateCameraMode()
	local alive = playing()
	player.CameraMode = if alive then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic
	if alive or not player:GetAttribute("InMatch") then
		Hud.setSpectate(nil)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			workspace.CurrentCamera.CameraSubject = hum
		end
	end
	if not alive then
		crouched, sprinting = false, false
	end
	-- у лікарні не стрибають: на телефоні прибираємо зайву кнопку
	local touch = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("TouchGui")
	local jump = touch and touch:FindFirstChild("JumpButton", true)
	if jump then
		jump.ImageTransparency = if player:GetAttribute("InMatch") then 1 else 0
		jump.Active = not player:GetAttribute("InMatch")
	end
	if wasFirstPerson and not alive then
		-- камера сама не від'їжджає після виду від першої особи: відсуваємо її
		player.CameraMinZoomDistance = 11
		task.delay(0.5, function()
			player.CameraMinZoomDistance = 0.5
		end)
	end
	wasFirstPerson = alive
end

local function updateSpectate()
	if not player:GetAttribute("InMatch") or playing() then
		return
	end
	local list = spectateTargets()
	if #list == 0 then
		Hud.setSpectate(nil)
		return
	end
	local target = list[(spectateIndex - 1) % #list + 1]
	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		workspace.CurrentCamera.CameraSubject = hum
		Hud.setSpectate(target.DisplayName)
	end
end

function Controls.init()
	beamPart = Fx.make("Part", { Name = "Flashlight", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, workspace)
	beam = Fx.make("SpotLight", { Angle = 60, Range = 60, Brightness = 4.2, Shadows = true, Face = Enum.NormalId.Front, Enabled = false }, beamPart)
	fill = Fx.make("SpotLight", { Angle = 100, Range = 22, Brightness = 0.5, Shadows = false, Face = Enum.NormalId.Front, Enabled = false }, beamPart)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonY then
			Controls.light()
		elseif k == Enum.KeyCode.LeftShift or k == Enum.KeyCode.RightShift then
			setSprint(true)
		elseif k == Enum.KeyCode.ButtonL3 then
			setSprint(not sprinting)
		elseif k == Enum.KeyCode.LeftControl or k == Enum.KeyCode.RightControl or k == Enum.KeyCode.ButtonB then
			toggleCrouch()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			spectateIndex += 1
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if (input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift) and sprinting then
			setSprint(false)
		end
	end)
	Hud.touchButtons({
		light = Controls.light,
		sprintToggle = function()
			setSprint(not sprinting)
		end,
		crouchToggle = toggleCrouch,
	})

	for _, name in { "InMatch", "Alive" } do
		player:GetAttributeChangedSignal(name):Connect(updateCameraMode)
	end
	player:GetAttributeChangedSignal("Mode"):Connect(function()
		if player:GetAttribute("Mode") == "walk" then
			sprinting = false -- сили скінчились
		end
	end)
	player.CharacterAdded:Connect(function()
		crouched, sprinting = false, false
		if playing() then
			task.wait(0.3)
			sendMode()
		end
		updateCameraMode()
	end)
	player:GetAttributeChangedSignal("Hidden"):Connect(function()
		-- виходимо обличчям у кімнату, а не в стінку
		local view = player:GetAttribute("ClosetView")
		if not player:GetAttribute("Hidden") and view and playing() then
			local cam = workspace.CurrentCamera
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + view.LookVector)
		end
	end)
	updateCameraMode()

	-- У ШАФІ: камера не крутиться, а одразу дивиться крізь щілини на вихід
	RunService:BindToRenderStep("ClosetView", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = workspace.CurrentCamera
		-- напрямок дає сервер: сам персонаж у виді від першої особи крутиться за камерою
		local view = player:GetAttribute("ClosetView")
		if view and playing() and player:GetAttribute("Hidden") and cam.CameraType ~= Enum.CameraType.Scriptable then
			local breath = math.sin(os.clock() * 1.6) * 0.025
			cam.CFrame = view * CFrame.new(0.35, 2.25 + breath, -0.1)
		end
	end)

	local slow = 0
	RunService:BindToRenderStep("Flashlight", Enum.RenderPriority.Camera.Value + 6, function(dt)
		local cam = workspace.CurrentCamera
		local char = player.Character
		local on = playing() and player:GetAttribute("Light") == true and cam.CameraType ~= Enum.CameraType.Scriptable
		if on and Controls.flicker > 0 and math.noise(os.clock() * 14, 5) < Controls.flicker * 0.9 - 0.45 then
			on = false
		end
		if os.clock() < Controls.deadUntil then
			on = false -- скрімер «вбив» ліхтарик на кілька секунд
		end
		beam.Enabled, fill.Enabled = on, on
		if on then
			local color = if player:GetAttribute("GoldLight") then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(236, 238, 222)
			beam.Color, fill.Color = color, color
			beam.Brightness = if (player:GetAttribute("Battery") or 100) < 15 then 1.8 else 4.2
			local goal = cam.CFrame * CFrame.new(0.5, -0.4, -0.4)
			-- промінь трохи відстає від погляду, наче його тримає рука
			local alpha = 1 - math.exp(-14 * dt)
			beamPart.CFrame = CFrame.new(goal.Position) * beamPart.CFrame.Rotation:Lerp(goal.Rotation, alpha)
		end
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root and playing() then
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local bob = (Steps.mine - 0.25) * math.pi * 2 -- найнижче — саме тоді, коли стопа торкається підлоги
			local y = math.sin(bob) * math.min(speed, 18) * 0.008
			local down = if crouched then -1.7 else 0
			local cur = hum.CameraOffset
			hum.CameraOffset = cur:Lerp(Vector3.new(math.cos(bob / 2) * math.min(speed, 18) * 0.006, y + down, 0), 1 - math.exp(-10 * dt))
			-- власне світло на голові нам не потрібне: є промінь камери
			local torch = char:FindFirstChild("Head") and char.Head:FindFirstChild("Torch")
			if torch and torch.Brightness ~= 0 then
				torch.Brightness = 0
			end
		end
		slow += dt
		if slow > 0.4 then
			slow = 0
			updateSpectate()
		end
	end)
end

return Controls
