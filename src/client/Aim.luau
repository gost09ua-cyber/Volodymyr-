--!nonstrict
-- Наведення: з усіх кнопок поруч (шухляди, речі, шафи, вентилі, двері) активна лише та, на яку гравець дивиться.
-- Сховався — працює лише кнопка «Вийти» своєї схованки.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Fx = require(script.Parent.CameraFx)
local Hud = require(script.Parent.Hud)

local Aim = {}
local player = Players.LocalPlayer

local function pick()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	local hidden = player:GetAttribute("Hidden") == true
	local best, bestScore = nil, -math.huge
	local wide, wideScore = nil, 0.15 -- у великі речі влучати не треба: досить стояти до них обличчям
	local near = {}
	-- на телефоні цілитись важче, тому дрібні речі ловляться з ширшого кута
	local small = if Hud.phone then 0.55 else 0.72
	for _, p in CollectionService:GetTagged("Aim") do
		local prompt = p:FindFirstChildOfClass("ProximityPrompt")
		if prompt and root then
			local to = p.Position - cam.CFrame.Position
			if not p:GetAttribute("Off") and (p.Position - root.Position).Magnitude < prompt.MaxActivationDistance + 3 then
				near[prompt] = p
				if hidden then
					if p:GetAttribute("Occupant") == player.UserId then
						best = prompt
					end
				else
					local dot = to.Unit:Dot(cam.CFrame.LookVector)
					local score = dot - to.Magnitude * 0.004 - (if p:GetAttribute("Opened") then 0.004 else 0) -- річ у шухляді важливіша за кнопку «Закрити»
					if score > small and score > bestScore then
						best, bestScore = prompt, score
					elseif not p:GetAttribute("Small") and score > wideScore then
						wide, wideScore = prompt, score
					end
				end
				if Hud.phone and p:GetAttribute("Small") and prompt.HoldDuration > 0 then
					prompt.HoldDuration = 0 -- на телефоні шухляда відчиняється одним дотиком
				end
			elseif prompt.Enabled then
				prompt.Enabled = false
			end
		end
	end
	best = best or wide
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
		-- у ліжка кнопка невидима, тому світиться все ліжко; великі речі (двері, сходи) не підсвічуємо, а ручку фургона так
		if target and not target:GetAttribute("Small") and not target:GetAttribute("Hideout") and not target:GetAttribute("Glow") then
			target = nil
		end
		glow.Adornee = if target and target.Transparency == 1 then target.Parent else target
		glow.Enabled = target ~= nil
	end)
end

return Aim
