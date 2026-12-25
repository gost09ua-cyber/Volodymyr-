--!nonstrict
-- Наведення: з усіх шухляд, дверцят і речей поруч активна лише та, на яку гравець дивиться. Вона підсвічується.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Fx = require(script.Parent.CameraFx)

local Aim = {}
local player = Players.LocalPlayer

local function pick()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	local hidden = player:GetAttribute("Hidden") == true
	local best, bestScore = nil, if hidden then -math.huge else 0.72
	local near = {}
	for _, p in CollectionService:GetTagged("Aim") do
		local prompt = p:FindFirstChildOfClass("ProximityPrompt")
		if prompt and root then
			local to = p.Position - cam.CFrame.Position
			if (p.Position - root.Position).Magnitude < 11 then
				near[prompt] = p
				local score
				if hidden then
					-- під ліжком працює лише кнопка «Вийти» цього ж ліжка
					score = if p:GetAttribute("Hideout") then -(p.Position - root.Position).Magnitude else nil
				else
					score = to.Unit:Dot(cam.CFrame.LookVector) - to.Magnitude * 0.004 - (if p:GetAttribute("Opened") then 0.004 else 0) -- річ у шухляді важливіша за кнопку «Закрити»
				end
				if score and score > bestScore then
					best, bestScore = prompt, score
				end
			elseif prompt.Enabled then
				prompt.Enabled = false
			end
		end
	end
	for prompt in near do
		if prompt.Enabled ~= (prompt == best) then
			prompt.Enabled = prompt == best
		end
	end
	return if best and not hidden then near[best] else nil
end

function Aim.init()
	local glow = Fx.make("Highlight", { Name = "AimGlow", Enabled = false, FillColor = Color3.fromRGB(255, 226, 160), FillTransparency = 0.86, OutlineColor = Color3.fromRGB(255, 226, 160), OutlineTransparency = 0.35, DepthMode = Enum.HighlightDepthMode.Occluded }, player:WaitForChild("PlayerGui"))
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait += dt
		if wait < 0.08 then
			return
		end
		wait = 0
		if not player:GetAttribute("InMatch") then
			glow.Enabled = false
			return
		end
		local target = pick()
		-- у ліжка кнопка невидима, тому світиться все ліжко
		glow.Adornee = if target and target.Transparency == 1 then target.Parent else target
		glow.Enabled = target ~= nil
	end)
end

return Aim
