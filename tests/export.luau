--!nocheck
-- Вивантажує деталі карти й істоти в JSON (для попереднього перегляду поза Studio)
local fs, net, process = require("@lune/fs"), require("@lune/net"), require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("./mock")
math.randomseed(tonumber(process.args[2]) or 5)
Mock.studio = true
Mock.setup()
local server, client = Mock.context(true), Mock.context(false)
client.client = true
Mock.task.spawn(function() server.load(Mock.serverTree) end)
Mock.service("Players").LocalPlayer = Mock.addPlayer("A")
local ws = Mock.service("Workspace")
local folder = Mock.new("Folder")
local map = server.require(Mock.serverTree:FindFirstChild("MapBuilder")).build(folder)
folder.Parent = ws
local Creature = client.require(Mock.clientTree:FindFirstChild("Creature"))
local c = Creature.new("nurse", ws)
c.jaw = 1
c:pose(Mock.CFrame.new(20, 0, 48) * Mock.CFrame.Angles(0, -math.pi / 2, 0) , 0.1, 1.2, "chase")
local c2 = Creature.new("nurse", ws)
c2:pose(Mock.CFrame.new(69, 0, 170), 0.1, 0.6, "walk")
local out, gui = {}, {}
for _, p in ws:GetDescendants() do
	if p:IsA("BasePart") and (p.Transparency or 0) < 1 then
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		local l = p:FindFirstChildOfClass("PointLight")
		local cf, col = p.CFrame, p.Color
		local s = p:FindFirstChildOfClass("SurfaceGui")
		table.insert(out, {
			n = p.Name, s = { p.Size.X, p.Size.Y, p.Size.Z }, c = { cf:GetComponents() },
			col = if col then { col.R, col.G, col.B } else { 0.6, 0.6, 0.6 },
			m = tostring(p.Material), sh = if mesh then "Sphere" elseif p.Shape then tostring(p.Shape) else "Block",
			l = if l then { l.Range, l.Brightness, l.Color.R, l.Color.G, l.Color.B } else nil, on = p:GetAttribute("On"),
		})
	end
end
fs.writeFile(process.args[1], serde.encode("json", out))
print(#out, "деталей; шаф", #map.closets, "ламп", #map.lamps)
