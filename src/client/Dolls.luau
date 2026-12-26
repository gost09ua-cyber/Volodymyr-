--!nonstrict
-- Звичайні манекени в кімнатах не ходять, але варто відвернутися — і їхні голови вже повернуті до тебе.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Controls = require(script.Parent.Controls)

local Dolls = {}

function Dolls.init()
	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait += dt
		if wait < 0.6 or not Controls.playing() then
			return
		end
		wait = 0
		local cam = workspace.CurrentCamera.CFrame
		for _, head in CollectionService:GetTagged("DollHead") do
			local neck = head.PrimaryPart
			if neck then
				local to = cam.Position - neck.Position
				local far = to.Magnitude
				-- лише поруч і лише поки гравець дивиться в інший бік
				if far > 4 and far < 40 and cam.LookVector:Dot(to.Unit) > 0.2 then
					local flat = Vector3.new(to.X, math.clamp(to.Y, -3, 3), to.Z)
					head:PivotTo(CFrame.lookAt(neck.Position, neck.Position + flat) * CFrame.Angles(0, 0, 0.3))
				end
			end
		end
	end)
end

return Dolls
