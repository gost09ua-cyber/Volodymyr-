--!nonstrict
-- Тремтіння камери, чорний екран, спалахи, червоні краї.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Sfx = require(script.Parent.Sfx)

local Fx = { danger = 0 }
local trauma = 0

function Fx.shake(amount)
	trauma = math.min(1, trauma + amount * (if Sfx.soft then 0.35 else 1))
end

function Fx.make(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do
		i[k] = v
	end
	i.Parent = parent
	return i
end
local make = Fx.make

local gui, black, edges
function Fx.init()
	gui = make("ScreenGui", { Name = "Fx", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 20 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	black = make("Frame", { Name = "Black", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 }, gui)
	-- червоні/темні краї малюємо ПІД інтерфейсом, щоб не затемнювали текст
	local under = make("ScreenGui", { Name = "FxEdges", IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ResetOnSpawn = false, DisplayOrder = 5 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	edges = {}
	for _, e in {
		{ UDim2.fromScale(1, 0.35), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.35), UDim2.fromScale(0, 0.65), 270 },
		{ UDim2.fromScale(0.3, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.3, 1), UDim2.fromScale(0.7, 0), 180 },
	} do
		local f = make("Frame", { Size = e[1], Position = e[2], BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, under)
		make("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new(0, 1) }, f)
		table.insert(edges, f)
	end
	RunService:BindToRenderStep("CameraShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
		trauma = math.max(0, trauma - dt * 0.9)
		if trauma > 0 then
			-- лише зсув і крен: вони не збивають приціл стандартної камери
			local s, t = trauma * trauma, os.clock() * 24
			local cam = workspace.CurrentCamera
			cam.CFrame *= CFrame.new(math.noise(t, 1) * s * 0.9, math.noise(t, 2) * s * 0.9, 0) * CFrame.Angles(0, 0, math.noise(t, 3) * s * 0.14)
		end
		local pulse = Fx.danger * (0.75 + 0.25 * math.sin(os.clock() * 7))
		for _, f in edges do
			f.BackgroundColor3 = Color3.new(0.45 * pulse, 0, 0)
			f.BackgroundTransparency = 0.4 - pulse * 0.3
		end
	end)
end

function Fx.fade(target, duration)
	TweenService:Create(black, TweenInfo.new(duration, Enum.EasingStyle.Linear), { BackgroundTransparency = target }):Play()
end
function Fx.setBlack(transparency)
	black.BackgroundTransparency = transparency
end

return Fx
