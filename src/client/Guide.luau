--!nonstrict
-- «Куди зараз»: рядок угорі екрана й картинка просто в лікарні, яка веде до наступного завдання.
-- На «Кошмарі» сервер цілей не дає, тому тут нічого не видно.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local MapData = require(ReplicatedStorage.Shared.MapData)
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)
local Map = require(script.Parent.Map)

local Guide = {}
local player = Players.LocalPlayer
local make = Fx.make
local C = Color3.fromRGB
local CELL, ROWS = MapData.CELL, MapData.FLOOR_ROWS
local STUCK = 45 -- схована річ: до її кімнати позначка веде, лише коли команда так довго нічого не знаходить

local function floorOf(z)
	return if z / CELL > ROWS then 2 else 1
end

-- головна мета: точне місце або кімната зі схованою річчю. Сейф без коду нікуди не веде
local function current()
	local g = Map.goals[1]
	return if g and (g.main or g.kind ~= "safe") then g else nil
end

function Guide.init()
	local parent = Hud.matchFrame()
	local banner = make("Frame", { Name = "Now", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.085), Size = UDim2.fromScale(if Hud.phone then 0.27 else 0.26, if Hud.phone then 0.085 else 0.05), BackgroundColor3 = C(12, 10, 8), BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false }, parent)
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, banner)
	make("TextLabel", { Name = "Label", Text = "", BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(255, 222, 150), Size = UDim2.fromScale(0.8, 0.76), Position = UDim2.fromScale(0.16, 0.12) }, banner)
	local marker = make("Frame", { Name = "Marker", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.1, 0.1), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Visible = false }, parent)
	make("TextLabel", { Name = "Far", Text = "", BackgroundTransparency = 1, Font = Enum.Font.Oswald, TextScaled = true, TextColor3 = C(255, 255, 255), TextStrokeTransparency = 0.2, Size = UDim2.fromScale(2, 0.34), Position = UDim2.fromScale(-0.5, 0.86) }, marker)

	-- гра чи ніч щойно почалась: час «застрягли» рахуємо заново
	local fresh = 0
	local function restart()
		fresh = os.clock()
	end
	player:GetAttributeChangedSignal("InMatch"):Connect(restart)
	workspace:GetAttributeChangedSignal("Calm"):Connect(restart)

	local shown, icon, bannerIcon = nil, nil, nil
	RunService.Heartbeat:Connect(function()
		local g = if player:GetAttribute("InMatch") then current() else nil
		banner.Visible = g ~= nil
		if not g then
			marker.Visible = false
			return
		end
		local str = Map.describe(g)
		if banner:GetAttribute("Goal") ~= str then
			banner:SetAttribute("Goal", str)
			banner.Label.Text = str
			if bannerIcon then
				bannerIcon:Destroy()
			end
			bannerIcon = Map.badge(g.kind, banner, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.08, 0.5) })
		end

		local cam = workspace.CurrentCamera
		local pos = cam.CFrame.Position
		local here, kind = floorOf(pos.Z), g.kind
		local goal = Vector3.new(g.x, 5, g.z)
		local other = floorOf(g.z) ~= here
		if other then
			-- мета на іншому поверсі: спершу до сходів
			local s = MapData.Stairs
			goal = Vector3.new((s.x - 0.5) * CELL, 5, ((if here == 1 then s.y else s.up) - 0.5) * CELL)
			kind = if here == 1 then "up" else "down"
		end
		local far = (Vector3.new(goal.X, pos.Y, goal.Z) - pos).Magnitude
		local helps = g.main or os.clock() - Map.since > STUCK
		local diff = Config.Difficulty[workspace:GetAttribute("Difficulty") or Config.DefaultDifficulty]
		if diff.Stuck and not workspace:GetAttribute("Calm") then
			helps = os.clock() - math.max(Map.since, fresh) > diff.Stuck -- «СТРАШНО»: спершу шукаєте самі
		end
		marker.Visible = helps and not player:GetAttribute("Hidden") and player:GetAttribute("Alive") == true and far > (if g.main or other then 12 else 16)
		if not marker.Visible then
			return
		end
		if shown ~= kind then
			shown = kind
			if icon then
				icon:Destroy()
			end
			icon = Map.badge(kind, marker, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.5, 0.42) })
		end
		marker.Far.Text = `{math.floor(far / 3)} m`
		local at = cam:WorldToViewportPoint(goal)
		local size = cam.ViewportSize
		local x, y = at.X / size.X, at.Y / size.Y
		if at.Z < 0 then
			x, y = if x > 0.5 then 0 else 1, 0.62 -- позаду: біля краю, куди ближче повернутись
		end
		-- на телефоні нижче лежать кнопки «БІГ», «ПРИСІСТИ» і «СВІТЛО»: значок завжди над ними
		marker.Position = UDim2.fromScale(math.clamp(x, 0.06, 0.94), math.clamp(y, 0.24, if Hud.phone then 0.44 else 0.66))
	end)
end

return Guide
